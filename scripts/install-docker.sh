#!/usr/bin/env bash
# 首次安装。可选环境变量：MYSQL_PORT、MYSQL_IMAGE、MYSQL_DOCKER_DIR、MYSQL_ROOT_PASSWORD、MYSQL_DATABASE
main() {
  set -euo pipefail
  umask 077
  die() { echo "[MySQL] $*" >&2; exit 1; }
  port="${MYSQL_PORT:-3306}"
  image="${MYSQL_IMAGE:-mysql:9.7}"
  work="${MYSQL_DOCKER_DIR:-$HOME/mysql-docker}"
  password="${MYSQL_ROOT_PASSWORD:-}"
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && [ "$port" -le 65535 ] || die "端口应为 1 到 65535"
  [[ "$image" =~ ^[a-zA-Z0-9._/:@-]+$ ]] || die "镜像名无效"
  extra="${MYSQL_DATABASE:-mydb}"
  [[ "$extra" =~ ^[a-zA-Z0-9_-]+$ ]] || die "MYSQL_DATABASE 只能包含字母、数字、下划线和短横线"
  if [ -z "$password" ]; then
    password="Aa7!$(od -An -N18 -tx1 /dev/urandom | tr -d ' \n')"
    [ "${#password}" -eq 40 ] || die "无法生成密码"
  fi
  [[ "$password" =~ ^[A-Za-z0-9_@%+=!.,:/-]+$ ]] || die "自定义密码请使用字母、数字或 _@%+=!.,:/-"

  docker compose version >/dev/null 2>&1 || die "请先安装 Docker 和 Compose：https://github.com/AM-QAQ/docker-install"
  docker info >/dev/null 2>&1 || die "请启动 Docker Desktop，Linux 请确认当前用户有 Docker 权限"
  [ ! -e "$work" ] || die "已有目录 $work，已停止以保留原有配置。"
  names=$(docker ps -a --format '{{.Names}}')
  volumes=$(docker volume ls -q)
  if grep -Fxq mysql <<<"$names" || grep -Fxq am-mysql_data <<<"$volumes"; then
    die "已有 MySQL 容器或数据卷，已停止，未覆盖。"
  fi
  if (: >/dev/tcp/127.0.0.1/$port) 2>/dev/null; then
    die "端口 $port 已被占用，请先检查原来的安装。"
  fi
  echo "正在下载 $image，首次下载可能需要几分钟..."
  docker image inspect "$image" >/dev/null 2>&1 || docker pull "$image" || die "镜像下载失败，请检查网络后重试"
  mkdir -p "$(dirname "$work")"
  mkdir "$work"
  cd "$work"
  cat > .env <<EOF
MYSQL_PORT=$port
MYSQL_IMAGE=$image
MYSQL_ROOT_PASSWORD=$password
MYSQL_DATABASE=$extra
EOF
  cat > docker-compose.yml <<'YAML'
name: am-mysql
services:
  mysql:
    image: ${MYSQL_IMAGE:?}
    container_name: mysql
    restart: unless-stopped
    ports:
      - "127.0.0.1:${MYSQL_PORT:?}:3306"
    volumes:
      - data:/var/lib/mysql
    environment:
      MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD:?}
      MYSQL_DATABASE: ${MYSQL_DATABASE:?}
      TZ: Asia/Shanghai
    command: ["--character-set-server=utf8mb4", "--collation-server=utf8mb4_unicode_ci"]
volumes:
  data:
YAML
  docker compose -p am-mysql --env-file .env -f docker-compose.yml up -d --no-recreate ||
    die "启动失败，请检查 $port 端口是否被占用。配置保存在 $work"
  echo "正在验证连接..."
  for ((i=0; i<60; i++)); do
    if result=$(docker exec mysql sh -c 'mysql -h127.0.0.1 -uroot -p"$MYSQL_ROOT_PASSWORD" -Nse "SELECT 1"' 2>/dev/null) && [ "$result" = "1" ]; then
      echo "MySQL 安装成功！地址 127.0.0.1:$port，用户 root"
      echo "密码：$password（请保存，仅供自己使用）"
      echo "配置与密码保存在 $work/.env"
      return 0
    fi
    sleep 2
  done
  die "连接验证未通过。请运行 docker logs mysql 查看原因。配置保存在 $work"
}
main "$@"
