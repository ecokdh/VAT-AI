#!/usr/bin/env bash
# Let's Encrypt 무료 HTTPS 인증서 발급 및 Nginx HTTPS 전환 스크립트
# 사용법: bash ~/vat-ai/deploy/init-https.sh vat-ai.duckdns.org you@example.com
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "사용법: $0 <도메인> <이메일>" >&2
  echo "예시:   $0 vat-ai.duckdns.org kjh01072299206@ajou.ac.kr" >&2
  exit 1
fi

DOMAIN="$1"
EMAIL="$2"
APP_DIR="$HOME/vat-ai"
cd "$APP_DIR"

if [ ! -f .env ]; then
  echo "ERROR: $APP_DIR/.env 파일이 없습니다." >&2
  exit 1
fi

echo "[1/4] Let's Encrypt 인증서 발급 ($DOMAIN)"
docker run --rm \
  -v "$APP_DIR/certbot/www:/var/www/certbot" \
  -v "$APP_DIR/certbot/conf:/etc/letsencrypt" \
  certbot/certbot certonly --webroot \
  -w /var/www/certbot \
  -d "$DOMAIN" \
  --email "$EMAIL" \
  --agree-tos \
  --no-eff-email \
  --non-interactive

echo "[2/4] .env의 DOMAIN_NAME 및 FRONTEND_URL 갱신"
python3 - "$APP_DIR/.env" "$DOMAIN" <<'PY'
from pathlib import Path
import sys

env_path = Path(sys.argv[1])
domain = sys.argv[2]
lines = env_path.read_text(encoding="utf-8").splitlines()
updated = []
seen = set()
targets = {
    "DOMAIN_NAME": domain,
    "FRONTEND_URL": f"https://{domain}",
}
for line in lines:
    key = line.split("=", 1)[0].strip() if "=" in line and not line.lstrip().startswith("#") else ""
    if key in targets:
        updated.append(f"{key}={targets[key]}")
        seen.add(key)
    elif key == "LOCAL_FRONTEND_ORIGIN" and "YOUR_DOMAIN" in line:
        updated.append(f"LOCAL_FRONTEND_ORIGIN=https://{domain}")
        seen.add(key)
    else:
        updated.append(line)
for key, value in targets.items():
    if key not in seen:
        updated.append(f"{key}={value}")
env_path.write_text("\n".join(updated) + "\n", encoding="utf-8")
PY

echo "[3/4] Nginx 및 API 컨테이너 재시작 (HTTPS 자동 활성화)"
docker compose -f docker-compose.prod.yml up -d --force-recreate api nginx

echo "[4/4] 인증서 자동 갱신 cron 등록"
CRON_CMD="0 4 * * * docker run --rm -v $APP_DIR/certbot/www:/var/www/certbot -v $APP_DIR/certbot/conf:/etc/letsencrypt certbot/certbot renew --quiet && docker compose -f $APP_DIR/docker-compose.prod.yml exec -T nginx nginx -s reload"
( (crontab -l 2>/dev/null || true) | grep -v "certbot/certbot renew" || true; echo "$CRON_CMD" ) | crontab -

echo "HTTPS 전환 완료: https://$DOMAIN"
