#!/usr/bin/env bash
# AWS RDS 초기 1회 설정: pgvector 활성화 -> Alembic 마이그레이션 -> 법령 임베딩(RAG) 적재
set -euo pipefail

cd "$HOME/vat-ai"

if [ ! -f .env ]; then
  echo "ERROR: ~/vat-ai/.env 파일이 없습니다." >&2
  exit 1
fi

echo "[1/3] PostgreSQL pgvector 확장 활성화"
docker compose -f docker-compose.prod.yml run --rm --no-deps api \
  python -c "from sqlalchemy import text; from app.core.database import engine; c = engine.connect(); c.execute(text('CREATE EXTENSION IF NOT EXISTS vector')); c.commit(); c.close()"

echo "[2/3] Alembic 스키마 마이그레이션 (alembic upgrade head)"
docker compose -f docker-compose.prod.yml run --rm --no-deps api alembic upgrade head

echo "[3/3] 법령 임베딩(RAG) 확인 및 적재"
LAW_COUNT=$(docker compose -f docker-compose.prod.yml run --rm --no-deps api \
  python -c "from sqlalchemy import text; from app.core.database import engine; c = engine.connect(); print(c.execute(text('SELECT COUNT(*) FROM law_embeddings')).scalar_one()); c.close()" | tr -d '\r\n')

if [ "${LAW_COUNT:-0}" = "0" ]; then
  echo "law_embeddings 테이블이 비어 있어 data/laws.json 임베딩을 적재합니다."
  docker compose -f docker-compose.prod.yml run --rm --no-deps api python -m app.deduction.rag.load_laws
else
  echo "이미 법령 임베딩 ${LAW_COUNT}건이 적재되어 있어 건너뜁니다."
fi

echo "RDS 초기화가 완료되었습니다."
