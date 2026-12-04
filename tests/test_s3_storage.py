import io
import json
import uuid

import pytest
from botocore.exceptions import ClientError
from sqlmodel import Session

from app.auth.models import User
from app.core.security import create_access_token
from app.core.config import settings
from app.core.database import get_session
from app.jobs.models import AsyncJob
from app.main import _cors_origins, app
from app.receipts import service as receipt_service
from app.receipts.models import Receipt
from app.receipts.storage import S3FileStorage


class FakeS3Client:
    def __init__(self, objects: dict[str, bytes] | None = None, fail_put: bool = False):
        self.objects = dict(objects or {})
        self.fail_put = fail_put

    def put_object(self, Bucket: str, Key: str, Body: bytes, ContentType: str):
        if self.fail_put:
            raise ClientError({"Error": {"Code": "AccessDenied", "Message": "denied"}}, "PutObject")
        self.objects[Key] = Body

    def get_object(self, Bucket: str, Key: str):
        if Key not in self.objects:
            raise ClientError({"Error": {"Code": "NoSuchKey", "Message": "missing"}}, "GetObject")
        return {"Body": io.BytesIO(self.objects[Key])}

    def delete_object(self, Bucket: str, Key: str):
        self.objects.pop(Key, None)


def _make_s3_storage(objects: dict[str, bytes] | None = None, fail_put: bool = False) -> S3FileStorage:
    storage = S3FileStorage.__new__(S3FileStorage)
    storage.bucket = "vat-ai-test-bucket"
    storage.client = FakeS3Client(objects=objects, fail_put=fail_put)
    return storage


def test_s3_storage_translates_missing_and_error_to_oserror():
    storage = _make_s3_storage()
    with pytest.raises(FileNotFoundError):
        storage.read("receipts/missing.png")

    failing = _make_s3_storage(fail_put=True)
    with pytest.raises(OSError):
        failing.save(uuid.uuid4(), b"abc", "image/png", "png")


def test_s3_download_pdf_streams_bytes_and_handles_missing_as_404(client, monkeypatch):
    storage = _make_s3_storage({"receipts/sample.pdf": b"%PDF-1.4 sample"})
    monkeypatch.setattr(receipt_service, "storage", storage)

    session_gen = app.dependency_overrides[get_session]()
    session: Session = next(session_gen)
    user = User(email="s3@example.com", password_hash="hash", name="tester")
    session.add(user)
    session.commit()
    session.refresh(user)

    ok_job = AsyncJob(
        user_id=user.id,
        job_type="vat_return",
        status="COMPLETED",
        payload_json="{}",
        result_json=json.dumps({"file_key": "receipts/sample.pdf"}),
    )
    missing_job = AsyncJob(
        user_id=user.id,
        job_type="vat_return",
        status="COMPLETED",
        payload_json="{}",
        result_json=json.dumps({"file_key": "receipts/gone.pdf"}),
    )
    missing_receipt = Receipt(user_id=user.id, image_url="receipts/gone.png", status="done")
    session.add(ok_job)
    session.add(missing_job)
    session.add(missing_receipt)
    session.commit()
    session.refresh(ok_job)
    session.refresh(missing_job)
    session.refresh(missing_receipt)

    headers = {"Authorization": f"Bearer {create_access_token(user.id, user.email)}"}

    pdf_res = client.get(f"/v2/pdf-jobs/{ok_job.id}/download", headers=headers, follow_redirects=False)
    assert pdf_res.status_code == 200
    assert pdf_res.headers["content-type"] == "application/pdf"
    assert pdf_res.headers["cache-control"] == "private, no-store"
    assert pdf_res.content == b"%PDF-1.4 sample"

    missing_pdf_res = client.get(f"/v2/pdf-jobs/{missing_job.id}/download", headers=headers)
    assert missing_pdf_res.status_code == 404

    missing_img_res = client.get(f"/v2/receipts/{missing_receipt.id}/image", headers=headers)
    assert missing_img_res.status_code == 404


def test_cors_origins_supports_comma_separated_list_and_frontend_url(monkeypatch):
    monkeypatch.setattr(settings, "LOCAL_FRONTEND_ORIGIN", "https://vat-ai.duckdns.org/, https://vat-ai.vercel.app")
    monkeypatch.setattr(settings, "FRONTEND_URL", "https://vat-ai.duckdns.org")
    assert _cors_origins() == [
        "http://localhost:5173",
        "https://vat-ai.duckdns.org",
        "https://vat-ai.vercel.app",
    ]
