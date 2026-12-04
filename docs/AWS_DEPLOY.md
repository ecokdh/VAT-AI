# VAT-AI AWS 무료 플랜 독립 배포 가이드

이 문서는 AWS 신규 계정의 무료 플랜 크레딧(최대 6개월, 100~200달러) 또는 기존 무료 한도 안에서 추가 유료 부가 서비스 없이 VAT-AI를 독립 배포하는 절차를 정리한다.

## 아키텍처 구성

- CI/CD: GitHub Actions(`CI` 통과 후 `Deploy to AWS EC2` 자동 실행) -> Docker Hub 단일 저장소(`:backend`, `:web` 태그) -> AWS EC2 SSH 배포
- EC2 (`t3.micro`, Ubuntu 24.04, 2GB 스왑): Docker Compose로 `nginx`(React 정적 파일 + `/api/` 프록시 + HTTPS), `api`(FastAPI), `worker`(OCR, 공제 분석, PDF 생성) 3개 컨테이너 실행
- RDS (`db.t4g.micro`, PostgreSQL 16 + `pgvector`, Single-AZ, 20GB `gp3`, 프라이빗 접속)
- S3 (비공개 버킷 1개, EC2 IAM Role로 접근, 영수증 원본과 신고서 PDF 영구 저장)
- 무료 도메인과 HTTPS: `duckdns.org` + Let's Encrypt

## 0단계. 과금 사고 방지 4원칙

1. AWS 가입 직후 Billing -> Budgets에서 월 1달러 초과 알림을 먼저 만든다.
2. NAT Gateway는 절대 생성하지 않는다. EC2는 퍼블릭 서브넷, RDS는 기본 VPC 프라이빗 접근으로 두면 무료로 통신한다.
3. RDS 생성 시 템플릿을 반드시 `개발/테스트` 또는 `프리 티어` 기준으로 낮추고 `db.t4g.micro`, Single-AZ, `gp3` 20GB, 퍼블릭 액세스 `아니요`로 맞춘다.
4. 시연과 평가가 끝나면 EC2 인스턴스 종료, RDS 삭제, 탄력적 IP 릴리스, S3 버킷 비우기 및 삭제를 모두 실행한다.

## 1단계. AWS 콘솔 리소스 생성 (서울 리전 `ap-northeast-2`)

### 1) S3 버킷과 EC2 IAM Role

1. S3에서 비공개 버킷 1개를 만든다(예: `vat-ai-files-본인이름`, 모든 퍼블릭 액세스 차단 유지).
2. IAM -> 역할(Roles) -> 역할 생성 -> AWS 서비스 -> `EC2` 선택 후 아래 최소 권한 인라인 정책을 붙인다(역할 이름 예: `vat-ai-ec2-s3-role`).

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"],
      "Resource": "arn:aws:s3:::YOUR_S3_BUCKET_NAME/*"
    }
  ]
}
```

### 2) 보안 그룹 2개

1. `vat-ai-ec2-sg` (EC2용 인바운드): TCP `22`(SSH), TCP `80`(HTTP), TCP `443`(HTTPS) 허용.
2. `vat-ai-rds-sg` (RDS용 인바운드): PostgreSQL TCP `5432` 소스를 `vat-ai-ec2-sg` 보안 그룹으로만 지정.

### 3) AWS RDS (PostgreSQL 16)

1. RDS -> 데이터베이스 생성 -> 표준 생성 -> `PostgreSQL` (엔진 버전 `16.x`).
2. 템플릿: `프리 티어` 또는 `개발/테스트`, 가용성: `단일 DB 인스턴스(Single-AZ)`.
3. 인스턴스 클래스: 버스터블 `db.t4g.micro`.
4. 스토리지: `gp3`, 할당 스토리지 `20 GiB`, 스토리지 자동 조정 비활성화.
5. 자격 증명: 마스터 사용자 이름 `postgres`, 비밀번호 설정(`%` 문자는 제외 권장).
6. 연결: 기본 VPC, 퍼블릭 액세스 `아니요`, VPC 보안 그룹 `vat-ai-rds-sg`.
7. 추가 구성 -> 초기 데이터베이스 이름에 `vatai` 입력 후 생성. 완료되면 엔드포인트 주소를 복사한다.

### 4) AWS EC2 (Ubuntu 24.04)

1. EC2 -> 인스턴스 시작 -> OS `Ubuntu Server 24.04 LTS (64비트 x86)`.
2. 인스턴스 유형: `t3.micro` (크레딧 여유가 있고 더 넉넉한 속도를 원하면 `t3.small`).
3. 키 페어 새로 생성(`.pem` 파일 안전 보관).
4. 네트워크: 기본 VPC, 퍼블릭 IP 자동 할당 활성화, 보안 그룹 `vat-ai-ec2-sg`.
5. 스토리지: `20 GiB gp3`.
6. 고급 세부 정보 -> IAM 인스턴스 프로파일에 `vat-ai-ec2-s3-role` 선택 후 시작.
7. 탄력적 IP 1개를 할당해 방금 만든 EC2에 연결한다.

## 2단계. 무료 도메인 연결 (`duckdns.org`)

1. https://www.duckdns.org 에 로그인해 원하는 서브도메인(예: `vat-ai-demo`)을 추가한다.
2. `current ip` 칸에 EC2 탄력적 IP를 입력하고 `update ip`를 누른다.

## 3단계. Docker Hub 토큰과 GitHub Secrets 등록

1. Docker Hub 무료 계정 로그인 -> Account Settings -> Personal access tokens -> `Read & Write` 토큰을 발급한다.
2. 로컬 PowerShell에서 `gh secret set`으로 GitHub 저장소(`ecokdh/VAT-AI`) 시크릿을 등록한다.

```powershell
gh secret set DOCKERHUB_USERNAME -R ecokdh/VAT-AI
gh secret set DOCKERHUB_TOKEN -R ecokdh/VAT-AI
gh secret set EC2_HOST -R ecokdh/VAT-AI
gh secret set EC2_USER -R ecokdh/VAT-AI -b "ubuntu"
Get-Content "다운로드한_키페어.pem" -Raw | gh secret set EC2_SSH_KEY -R ecokdh/VAT-AI
```

## 4단계. EC2 최초 1회 세팅

로컬에서 EC2에 SSH로 접속한 뒤 초기 스크립트와 `.env`를 준비한다.

```bash
ssh -i 키페어.pem ubuntu@EC2_탄력적_IP
```

EC2 터미널에서 아래 명령을 실행한다.

```bash
curl -fsSL https://raw.githubusercontent.com/ecokdh/VAT-AI/main/deploy/ec2-setup.sh | bash
exit
```

SSH에 다시 접속해 `~/vat-ai/.env`를 만든다.

```bash
ssh -i 키페어.pem ubuntu@EC2_탄력적_IP
curl -fsSL https://raw.githubusercontent.com/ecokdh/VAT-AI/main/deploy/.env.prod.example -o ~/vat-ai/.env
nano ~/vat-ai/.env
```

`.env`에서 최소한 아래 항목을 채워 저장한다(`Ctrl+O`, `Enter`, `Ctrl+X`).

- `DOCKERHUB_IMAGE`: `본인도커허브ID/vat-ai`
- `DB_URL`: `postgresql://postgres:RDS비밀번호@RDS엔드포인트:5432/vatai?sslmode=require`
- `JWT_SECRET`: 임의의 긴 문자열
- `S3_BUCKET`: 1단계에서 만든 버킷 이름
- `OPENAI_API_KEY`, `CLOVA_OCR_API_URL`, `CLOVA_OCR_SECRET_KEY`, `NTS_BUSINESS_API_KEY`: 로컬 `.env` 값 입력
- `FRONTEND_URL`, `LOCAL_FRONTEND_ORIGIN`: `https://본인도메인.duckdns.org`

## 5단계. 자동 배포 실행, DB 초기화, HTTPS 전환

1. 로컬에서 변경분을 `main`에 커밋하고 푸시하면 `CI` 통과 후 `Deploy to AWS EC2`가 자동 실행된다.
2. 수동으로 배포를 다시 돌리려면 아래 명령을 실행한다.

```powershell
gh workflow run deploy.yml -R ecokdh/VAT-AI
```

3. 첫 배포가 끝난 뒤 EC2에서 법령 임베딩 적재와 HTTPS 인증서 발급을 한 번씩 실행한다.

```bash
bash ~/vat-ai/deploy/init-db.sh
bash ~/vat-ai/deploy/init-https.sh 본인도메인.duckdns.org 본인이메일@ajou.ac.kr
```

4. 브라우저에서 `https://본인도메인.duckdns.org` 접속과 `https://본인도메인.duckdns.org/health`의 `{"status":"ok","database":"connected"}` 응답을 확인한다.

## 6단계. 발표 종료 후 정리 (과금 차단)

1. EC2: 인스턴스 종료(Terminate) 후 연결했던 탄력적 IP를 릴리스한다.
2. RDS: 데이터베이스 삭제(최종 스냅샷과 자동 백업 보존 해제).
3. S3: 버킷 비우기 후 버킷 삭제.
