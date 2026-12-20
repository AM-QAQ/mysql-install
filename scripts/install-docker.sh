#!/usr/bin/env bash
# MySQL Docker 一键安装（Linux / macOS）
# 远程执行: curl -fsSL https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install-docker.sh | bash
# 可选环境变量: MYSQL_PORT MYSQL_ROOT_PASSWORD MYSQL_DATABASE MYSQL_IMAGE MYSQL_DOCKER_DIR DOCKER_MIRROR
main() {
  set -euo pipefail

  MYSQL_PORT="${MYSQL_PORT:-3306}"
  MYSQL_ROOT_PASSWORD="${MYSQL_ROOT_PASSWORD:-mysql123456}"
  MYSQL_DATABASE="${MYSQL_DATABASE:-mydb}"
  MYSQL_IMAGE="${MYSQL_IMAGE:-mysql:9.7}"
  WORKDIR="${MYSQL_DOCKER_DIR:-$HOME/mysql-docker}"

  info() { printf '\033[1;32m[MySQL]\033[0m %s\n' "$*"; }
  die()  { printf '\033[1;31m[MySQL] 错误:\033[0m %s\n' "$*" >&2; exit 1; }

  command -v docker >/dev/null 2>&1 || die "未检测到 docker。请先安装 Docker：参见 docker-install 仓库（https://github.com/<owner>/docker-install）"
  docker compose version >/dev/null 2>&1 || die "未检测到 docker compose。请先安装 Docker Compose：参见 docker-install 仓库（https://github.com/<owner>/docker-install）"
  docker info >/dev/null 2>&1 || die "Docker 未运行或当前用户无权限。请先启动 Docker（macOS 请打开 Docker Desktop），Linux 可执行: sudo usermod -aG docker $USER 后重新登录"

  # 可选：配置 Docker 国内镜像加速，例如 DOCKER_MIRROR=https://docker.m.daocloud.io
  if [ -n "${DOCKER_MIRROR:-}" ] && [ "$(uname -s)" = "Linux" ] && command -v sudo >/dev/null 2>&1; then
    info "配置 Docker 镜像加速: $DOCKER_MIRROR"
    sudo mkdir -p /etc/docker
    printf '{\n  "registry-mirrors": ["%s"]\n}\n' "$DOCKER_MIRROR" | sudo tee /etc/docker/daemon.json >/dev/null
    sudo systemctl restart docker 2>/dev/null || true
  fi

  info "创建工作目录: $WORKDIR"
  mkdir -p "$WORKDIR/data"

  cat > "$WORKDIR/.env" <<EOF
MYSQL_PORT=$MYSQL_PORT
MYSQL_ROOT_PASSWORD=$MYSQL_ROOT_PASSWORD
MYSQL_DATABASE=$MYSQL_DATABASE
MYSQL_IMAGE=$MYSQL_IMAGE
EOF

  cat > "$WORKDIR/docker-compose.yml" <<'EOF'
services:
  mysql:
    image: ${MYSQL_IMAGE:-mysql:9.7}
    container_name: mysql
    restart: unless-stopped
    ports:
      - "${MYSQL_PORT:-3306}:3306"
    environment:
      MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD:-mysql123456}
      MYSQL_DATABASE: ${MYSQL_DATABASE:-mydb}
      TZ: Asia/Shanghai
    command: ["--character-set-server=utf8mb4", "--collation-server=utf8mb4_unicode_ci"]
    volumes:
      - ./data:/var/lib/mysql
EOF

  info "拉取镜像并启动容器: $MYSQL_IMAGE"
  ( cd "$WORKDIR" && docker compose up -d )

  info "等待 MySQL 启动..."
  ok=0
  for _ in $(seq 1 60); do
    if docker exec mysql mysqladmin ping -h 127.0.0.1 -uroot -p"$MYSQL_ROOT_PASSWORD" --silent >/dev/null 2>&1; then ok=1; break; fi
    sleep 2
  done
  state="$(docker inspect -f '{{.State.Status}}' mysql 2>/dev/null || echo unknown)"
  [ "$state" = "running" ] || die "容器未运行（状态: $state），请查看日志: docker logs mysql"
  [ "$ok" = "1" ] || info "容器已运行，但 MySQL 仍在初始化，稍后再试连接"

  cat <<EOF

==================== MySQL (Docker) 安装完成 ====================
  容器状态 : $state
  工作目录 : $WORKDIR   （数据保存在 $WORKDIR/data）
  地址     : 127.0.0.1:$MYSQL_PORT
  用户     : root
  密码     : $MYSQL_ROOT_PASSWORD
  数据库   : $MYSQL_DATABASE

  进入命令行: docker exec -it mysql mysql -uroot -p
  停止 / 启动: cd "$WORKDIR" && docker compose stop | docker compose start
=================================================================
EOF
}
main "$@"
