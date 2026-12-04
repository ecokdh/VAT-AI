#!/usr/bin/env bash
# Ubuntu 24.04 AWS EC2 (무료 플랜 t3.micro) 최초 1회 초기 세팅 스크립트
set -euo pipefail

echo "[1/4] 2GB 스왑 메모리 확인 (t3.micro 1GB RAM OOM 방지)"
TOTAL_MEM_MB=$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)
if [ "$TOTAL_MEM_MB" -lt 1800 ] && [ ! -f /swapfile ]; then
  sudo fallocate -l 2G /swapfile
  sudo chmod 600 /swapfile
  sudo mkswap /swapfile
  sudo swapon /swapfile
  if ! grep -q '^/swapfile ' /etc/fstab; then
    echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
  fi
  echo "2GB 스왑 활성화 완료"
else
  echo "스왑 설정 불필요 또는 이미 존재함 (RAM ${TOTAL_MEM_MB}MB)"
fi

echo "[2/4] Docker Engine 및 Docker Compose 플러그인 설치"
if ! command -v docker >/dev/null 2>&1; then
  sudo apt-get update
  sudo apt-get install -y ca-certificates curl gnupg
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
    $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo usermod -aG docker "$USER"
fi

echo "[3/4] 배포 디렉터리 생성 (~/vat-ai)"
mkdir -p "$HOME/vat-ai/certbot/www" "$HOME/vat-ai/certbot/conf" "$HOME/vat-ai/deploy"

echo "[4/4] 완료"
echo "docker 그룹 권한 반영을 위해 SSH를 한 번 끊고 다시 접속한 뒤 ~/vat-ai/.env 를 작성해 주세요."
