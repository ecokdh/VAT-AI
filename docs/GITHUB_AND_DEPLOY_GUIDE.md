# VAT-AI GitHub 저장소 및 배포 참고 설명서

- 과목: 아주대학교 인공지능융합학과 AI융합캡스톤디자인2
- 팀명: 부가티 4K (김세영 팀장, 김재황, 김동호, 강준혁)
- 지도교수: 김승운 교수님
- 작성일: 2026년 12월 19일
- 기준 저장소: `https://github.com/ecokdh/VAT-AI` (`main` 브랜치, 커밋 `e7f60a6`, 2026년 12월 7일)
- 공식 배포 주소: `https://vat-ai.duckdns.org`

---

## 1. 접속 및 체험 안내

### 1.1 저장소와 서비스 주소

VAT-AI 소스 코드와 운영 중인 웹 서비스는 `ecokdh/VAT-AI` 저장소(`main` 브랜치, 커밋 `e7f60a6`)와 `https://vat-ai.duckdns.org`에 공개되어 있다. 로컬 백엔드를 띄우면 `http://localhost:8000/docs`에서 Swagger API 명세가 자동으로 열린다.

11월 통합 검증 보고서와 소프트콘 포스터에는 초기 시험 배포 주소인 `https://vat-ai.vercel.app`(Render 백엔드)이 적혀 있다. 12월 4일 이후 서비스 전체를 AWS EC2, RDS PostgreSQL 16, S3, Nginx 독립 인프라로 이관했으며, 현재 공식 접속 주소는 `https://vat-ai.duckdns.org`다.

### 1.2 체험용 가상 계정과 추천 흐름

사전 적재된 가상 사업자 계정 두 개로 회원가입 없이 전체 기능을 바로 열어볼 수 있다. 두 계정은 업종과 직원 수, 홈택스 매출 규모를 달리 구성한 2026년 제1기 확정 신고 시나리오 데이터를 포함한다.

| 구분 | 상호 및 업종 | 사업자 조건 | 이메일 (아이디) | 비밀번호 | 적재 데이터 |
|---|---|---|---|---|---|
| 계정 01 | 카페 느린오후 (음식점업) | 개인 일반과세자, 직원 2명 | `sales-preview@example.com` | `LocalSalesPreview2026!` | 1기 매출 9,000만 원 확정, 공제와 불공제 매입 정리 완료 |
| 계정 02 | 모퉁이 리빙상회 (도소매업) | 개인 일반과세자, 직원 1명 | `corner-living@example.com` | `CornerLiving2026!` | 1기 매출 8,400만 원과 홈택스 5종, 매입 97건, 확인 필요 1건 |

모바일 기기나 PC 브라우저에서 아래 경로를 차례로 열면 로그인부터 신고서 예시 발급까지 흐름을 확인할 수 있다. 계정 01은 확정 신고서 결과를 바로 보기에 적합하며, 계정 02는 구매 목적 보완과 재분석 과정을 거치기에 적합하다.

| 단계 | 화면 경로 | 확인 내용 |
|---|---|---|
| 1단계 | `/login` | 체험용 가상 계정 로그인과 모바일 폭 화면 정렬 상태 |
| 2단계 | `/dashboard` | 반기 예상 매출세액, 공제 매입세액, 예상 납부세액 요약 |
| 3단계 | `/storage/purchase` | 매입 거래별 공제, 불공제, 확인 필요 분류와 근거 조문 |
| 4단계 | 거래 상세 (계정 02) | 롯데하이마트 무선 청소기 구매 목적 입력 후 재분석 반영 |
| 5단계 | `/storage/sales` | 홈택스 매출 엑셀 업로드 내역과 과세표준 집계 결과 |
| 6단계 | `/reports` | 별지 제21호서식 1쪽 예시 PDF 생성, 워터마크, 금액 대조 |

VAT-AI는 세무대리 서비스나 법적 세무 자문 도구가 아닌 캡스톤 프로토타입이다. 매입세액 공제 판정은 법령 조문을 검색해 제시한 참고 정보이며, 생성된 별지 제21호서식 PDF는 정중앙에 워터마크가 들어간 1쪽 작성 예시로서 실제 홈택스 신고서로 제출할 수 없다. 회원가입 약관 1단계에서도 이 안내에 대한 필수 동의를 받는다.

---

## 2. 저장소 구조와 주요 코드

### 2.1 기능 모듈별 바로가기

모든 주요 기능은 `ecokdh/VAT-AI` 저장소 `main` 브랜치 아래 아홉 개 영역으로 나뉘어 있다. 각 링크는 해당 폴더나 진입 파일로 곧바로 연결된다.

| 기능 영역 | GitHub 경로 | 역할 |
|---|---|---|
| 앱 진입점 | [`app/main.py`](https://github.com/ecokdh/VAT-AI/blob/main/app/main.py) | 9개 도메인 라우터 10개 등록, CORS 설정, `/health` 응답 |
| 인증과 사업자 | [`app/auth/`](https://github.com/ecokdh/VAT-AI/tree/main/app/auth) | JWT 인증, bcrypt 해싱, 약관 동의 버전 기록, 국세청 사업자 진위확인 |
| 영수증 OCR | [`app/receipts/ocr/`](https://github.com/ecokdh/VAT-AI/tree/main/app/receipts/ocr) | `OCR_PIPELINE` 계약, Qwen3와 Luna 호출, 프롬프트 계약, 소계 검증 가드 |
| 공제 판별과 RAG | [`app/deduction/`](https://github.com/ecokdh/VAT-AI/tree/main/app/deduction) | LangGraph 분기, 신뢰도 0.9 승격, 프롬프트, `laws.json` 884조목 검색 |
| 매출 집계 | [`app/sales_monthly/`](https://github.com/ecokdh/VAT-AI/tree/main/app/sales_monthly) | 홈택스 엑셀 파싱, 타 사업자번호 혼입 차단, 중복 매출 판별과 확정 |
| 세액과 신고서 | [`app/vat_return/`](https://github.com/ecokdh/VAT-AI/tree/main/app/vat_return) | 결정적 세액 계산 엔진, 별지 제21호서식 PDF 기입과 재판독 대조 |
| 비동기 작업자 | [`app/jobs/worker.py`](https://github.com/ecokdh/VAT-AI/blob/main/app/jobs/worker.py) | OCR, 공제 분석, PDF 작업 큐 처리와 Qwen 실패 시 Luna 자동 대체 |
| 모델 학습과 서빙 | [`training/`](https://github.com/ecokdh/VAT-AI/tree/main/training) | 신고서 검증, 공제 sLLM, 영수증 OCR LoRA 학습 코드와 서빙 스크립트 |
| 테스트와 자동화 | [`tests/`](https://github.com/ecokdh/VAT-AI/tree/main/tests) | 백엔드 pytest 39개 파일, 프론트엔드 4개 파일, GitHub Actions 워크플로 |

### 2.2 최상위 디렉터리 구조

백엔드 API, React 웹 앱, 자체 모델 학습 코드, AWS 배포 스크립트가 단일 저장소에 정리되어 있다. 루트의 `CLAUDE.md`에는 개발 규약과 아키텍처 불변 조건이 기록되어 있다.

```text
VAT-AI/
├── app/                     FastAPI 백엔드 도메인 모듈
│   ├── main.py              앱 진입점, 라우터 10개와 /health 등록
│   ├── auth/                회원가입, 약관 동의, 로그인, 비밀번호 재설정
│   ├── business/            사업자 정보, 국세청 API, 거래처 기억
│   ├── receipts/            영수증 저장, 확인 질문, OCR 파이프라인
│   ├── sales_monthly/       홈택스 엑셀 파싱과 매출 자료 보관
│   ├── sales_filing/        신고기간별 매출 대조, 중복 확인, 확정
│   ├── transactions/        거래 확정, 수정, 휴지통, 세액 요약
│   ├── deduction/           LangGraph 공제 판별, sLLM 호출, 법령 RAG
│   ├── vat_return/          세액 계산 엔진, 신고서 PDF, 칸 검증
│   ├── jobs/                비동기 작업 API와 별도 worker.py 프로세스
│   └── migrations/          Alembic 단일 head 마이그레이션 21개
├── frontend/                React 19 + Vite + TypeScript 모바일 웹 앱
├── tests/                   백엔드 pytest 테스트 39개 파일
├── training/                LoRA 학습, 평가, GPU 서빙 스크립트
├── data/laws.json           부가가치세법과 시행령 조문 884건 원본
├── deploy/                  EC2 초기 세팅, DB 적재, HTTPS 발급 스크립트
├── docs/                    AWS 독립 배포와 비밀번호 재설정 가이드
└── .github/workflows/       ci.yml 및 deploy.yml 자동화 정의
```

---

## 3. 시스템 구성과 GPU 대체 동작

### 3.1 API와 비동기 작업자 분리

VAT-AI는 응답 지연이 긴 외부 OCR 호출, LLM 추론, PDF 렌더링 작업을 웹 API 요청에서 분리해 별도 작업자 프로세스가 처리한다. 사용자는 업로드 직후 작업 ID를 응답받고, 화면은 진행 상태를 폴링해 글자 인식과 거래 구조화, 누락 검증 단계를 실시간으로 표시한다.

PostgreSQL 16과 `pgvector` 확장이 관계형 거래 원장과 법령 조문 벡터 임베딩을 단일 데이터베이스에서 관리한다. 영수증 원본과 생성된 신고서 PDF는 설정에 따라 로컬 `storage/` 또는 비공개 AWS S3 버킷에 저장된다. 모든 외부 AI 호출부는 `OCR_PIPELINE`과 `DEDUCTION_ANALYZER` 어댑터 계약 뒤에 배치되어 환경변수 변경만으로 구현체를 바꿀 수 있다.

### 3.2 선택 GPU 서버와 자동 대체 규칙

교내 NVIDIA DGX Spark 장비에서 자체 파인튜닝한 LoRA 모델 서버 세 개를 `training/start_all.sh`로 기동한다. GPU 서버가 연결되지 않은 로컬 환경에서도 모든 주요 기능은 아래 대체 경로로 중단 없이 동작한다.

| 선택 GPU 서버 | 포트 및 서빙 파일 | 담당 모델과 역할 | 미연결 또는 실패 시 대체 동작 |
|---|---|---|---|
| 신고서 검증 서버 | `8001` (`training/serve.py`) | Qwen3-VL-4B LoRA, PDF 1쪽 30칸 대조 | PDF 생성은 정상 완료하고 칸 대조만 `skipped` 생략 |
| 공제 판정 sLLM | `8002` (`training/deduction/serve_slm.py`) | Qwen3-4B LoRA, 공제 1차 판정 | LangGraph가 OpenAI LLM(`gpt-5.6-terra`)으로 직접 판정 |
| 매입 OCR 서버 | `8003` (`training/receipt_ocr/serve_receipt_ocr.py`) | Qwen3-4B와 Qwen3-VL-8B LoRA | 이미 읽은 CLOVA 토큰을 재사용해 Luna 경로로 전환 |

영수증 OCR 전환 로직은 `app/jobs/worker.py`의 `234~240`행에 구현되어 있으며, Qwen 경로가 `FAILED`를 반환하면 `cached_ocr` 인자를 넘겨 CLOVA API 재호출 없이 Luna로 이어간다. 신고서 세액은 모델이 만들지 않고 `app/vat_return/engine.py`의 규칙 코드가 확정하므로 검증 서버가 꺼져 있어도 금액 정확성은 그대로 유지된다.

---

## 4. 로컬 실행과 테스트

### 4.1 환경변수 구성

로컬 실행에는 Python 3.11 이상, Node.js, Docker Desktop이 필요하다. 루트의 `.env.example`을 복사해 `.env`를 만든 뒤 필수 외부 API 키를 채우면 전체 기능이 동작한다.

| 구분 | 환경변수 | 설명 |
|---|---|---|
| 필수 | `DB_URL`, `JWT_SECRET` | PostgreSQL(`pgvector`) 접속 주소와 JWT 서명 키 |
| 필수 | `OPENAI_API_KEY` | 공제 판별 LLM, 법령 임베딩, Luna 인식 |
| 필수 | `CLOVA_OCR_API_URL`, `CLOVA_OCR_SECRET_KEY` | 네이버 CLOVA General OCR 호출 주소와 인증 키 |
| 필수 | `NTS_BUSINESS_API_KEY` | 국세청 사업자등록 진위확인 및 상태조회 인증키 |
| 선택 | `OCR_PIPELINE`, `DEDUCTION_ANALYZER` | OCR과 공제 판별 어댑터 구현체 경로 지정 |
| 선택 | `QWEN_OCR_BASE_URL`, `QWEN_PHOTO_OCR_BASE_URL` | 자체 Qwen OCR 서버 주소, 비우면 Luna 대체 |
| 선택 | `DEDUCTION_SLM_URL`, `FORM_VERIFIER_URL` | 공제 sLLM과 신고서 검증 서버 주소 |
| 선택 | `S3_BUCKET`, `AWS_REGION`, `SMTP_*` | S3 저장소 연동과 비밀번호 재설정 메일 설정 |

### 4.2 로컬 기동 순서

PostgreSQL 컨테이너를 먼저 띄운 뒤 백엔드 API, 비동기 작업자, 프론트엔드 개발 서버를 순서대로 실행한다. 작업자 프로세스는 코드를 수정해도 자동 재시작되지 않으므로 변경 후 직접 다시 켠다.

```bash
# 1. PostgreSQL 16 + pgvector 기동
docker compose up -d db

# 2. 백엔드 환경 구성, 마이그레이션, API 기동
python -m venv .venv
source .venv/Scripts/activate          # PowerShell: .venv\Scripts\Activate.ps1
python -m pip install -r requirements-dev.txt
cp .env.example .env                   # API 키 입력
python -m alembic upgrade head
python -m uvicorn app.main:app --reload --port 8000

# 3. 법령 RAG 임베딩 적재 (최초 1회)
python -m app.deduction.rag.load_laws

# 4. 비동기 작업자 기동 (별도 터미널)
python -m app.jobs.worker

# 5. 프론트엔드 기동 (별도 터미널)
cd frontend && cp .env.example .env && npm install && npm run dev
```

기동 후 웹 화면은 `http://localhost:5173`, API 문서는 `http://localhost:8000/docs`, 상태 점검 응답은 `http://localhost:8000/health`에서 열린다.

### 4.3 테스트와 CI 파이프라인

백엔드 테스트는 PostgreSQL 환경에서 39개 `test_*.py` 파일을 수행하며, 프론트엔드 테스트는 Node 기본 러너로 4개 `*.test.mjs` 파일을 검증한다.

```bash
python -m pytest
cd frontend && node --test tests/*.test.mjs
```

`.github/workflows/ci.yml`은 `main` 브랜치 푸시와 풀 리퀘스트마다 자동 실행된다. `pgvector/pgvector:pg16` 서비스와 한글 폰트(`fonts-nanum`)를 준비하고 `alembic upgrade head`를 거친 뒤 전체 `pytest -v`가 통과해야 배포 단계로 이어진다. 프론트엔드 `qa4-navigation.test.mjs`는 신고기간 범위가 2026년 전용으로 조정되기 전의 2025년 기준 단언을 유지하고 있다.

---

## 5. AWS 배포와 CI/CD

### 5.1 배포 인프라와 자동 반영 흐름

공식 서비스 `https://vat-ai.duckdns.org`는 서울 리전(`ap-northeast-2`)에 구축되어 있으며, GitHub Actions가 테스트 통과본을 Docker 이미지로 빌드해 EC2에 자동 배포한다. NAT Gateway 없이 보안 그룹 최소 허용 규칙과 IAM Role을 적용해 비용과 보안을 함께 통제했다.

| 계층 | 리소스 | 역할 |
|---|---|---|
| CI/CD | GitHub Actions (`ci.yml`, `deploy.yml`), Docker Hub | 테스트 통과 시 `:backend`와 `:web` 이미지 빌드 후 SSH 배포 |
| 애플리케이션 | EC2 `t3.micro` (Ubuntu 24.04, 2GB 스왑) | `nginx`, `api`, `worker` Docker Compose 실행 |
| 데이터베이스 | RDS `db.t4g.micro` (PostgreSQL 16 + `pgvector`) | 퍼블릭 차단, EC2 보안 그룹에서만 TCP 5432 허용 |
| 저장소와 TLS | S3 비공개 버킷, DuckDNS, Let's Encrypt | 영수증 원본과 신고서 PDF 보관, HTTPS 인증서 갱신 |

`main` 브랜치에 새 커밋이 반영되면 `CI` 성공 직후 `deploy.yml`이 이미지를 푸시하고 EC2에 접속해 `docker compose -f docker-compose.prod.yml pull`, `vector` 확장 활성화, `alembic upgrade head`, `up -d --remove-orphans`를 차례로 실행한다. 직후 내부 `http://127.0.0.1/health` 응답을 최대 60초 동안 확인하고 전환을 마친다.

### 5.2 참고 문서

| 문서 | 수록 내용 |
|---|---|
| [`README.md`](https://github.com/ecokdh/VAT-AI/blob/main/README.md) | 서비스 소개, 아키텍처, 로컬 빠른 시작 가이드 |
| [`docs/AWS_DEPLOY.md`](https://github.com/ecokdh/VAT-AI/blob/main/docs/AWS_DEPLOY.md) | 과금 방지 원칙, AWS 리소스 생성, HTTPS 전환 절차 |
| [`training/README.md`](https://github.com/ecokdh/VAT-AI/blob/main/training/README.md) | 신고서 칸 인식 모델 학습과 DGX 검증 서버 실행 |
| [`training/deduction/README.md`](https://github.com/ecokdh/VAT-AI/blob/main/training/deduction/README.md) | 공제 판정 sLLM 데이터 구축, 학습, 골드셋 평가 |
| [`CLAUDE.md`](https://github.com/ecokdh/VAT-AI/blob/main/CLAUDE.md) | 개발 협업 규약과 아키텍처 불변 계약 |
