#!/usr/bin/env bash
# MySQL 首次安装。不会替换系统镜像源或覆盖已有安装。
main() {
  set -euo pipefail
  die() { echo "[MySQL] $*" >&2; exit 1; }
  existing() { die "已有 MySQL 程序、配置或数据，已停止。请先检查原来的安装。"; }
  command -v mysqld >/dev/null 2>&1 && existing
  for file in /etc/mysql/mysql.conf.d/mysqld.cnf /var/lib/mysql /var/lib/mariadb /usr/local/mysql /usr/sbin/mariadbd /etc/my.cnf.d/server.cnf /opt/homebrew/var/mysql /usr/local/var/mysql /opt/homebrew/etc/mysqld.conf /usr/local/etc/mysqld.conf; do
    [ ! -e "$file" ] || existing
  done
  if (: > /dev/tcp/127.0.0.1/3306) 2>/dev/null; then
    die "端口 3306 已被占用，请确认是否装过 MySQL"
  fi
  password="${MYSQL_ROOT_PASSWORD:-}"
  if [ -z "$password" ]; then
    password="Aa7!$(od -An -N18 -tx1 /dev/urandom | tr -d ' \n')"
    [ "${#password}" -eq 40 ] || die "无法生成密码"
  fi
  [[ "$password" =~ ^[A-Za-z0-9_@%+=!.,:/-]+$ ]] || die "自定义密码请使用字母、数字或 _@%+=!.,:/-"

  case "$(uname -s)" in
    Darwin)
      [ "$(id -u)" -ne 0 ] || die "请在 Mac 终端直接运行，不要加 sudo"
      if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
      elif [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"; fi
      if ! command -v brew >/dev/null 2>&1; then
        echo "正在安装 Homebrew，请按提示输入 Mac 登录密码并按回车。"
        installer=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
        /bin/bash -c "$installer" </dev/tty
        if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
        else eval "$(/usr/local/bin/brew shellenv)"; fi
      fi
      prefix=$(brew --prefix)
      if ! grep -q 'brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
        printf '\neval "$(%s/bin/brew shellenv)"\n' "$prefix" >> "$HOME/.zprofile"
      fi
      [ ! -d "$prefix/opt/mysql" ] || existing
      brew install mysql
      brew services start mysql
      ;;
    Linux)
      [ "$(id -u)" -eq 0 ] || die "请按教程使用 sudo bash"
      [ -d /run/systemd/system ] || die "需要 systemd 管理服务，请改用 Docker 安装"
      . /etc/os-release
      case "$ID" in
        ubuntu|debian)
          export DEBIAN_FRONTEND=noninteractive
          if [ "$ID" = debian ]; then
            case "${VERSION_CODENAME:-}:$(dpkg --print-architecture)" in
              bookworm:amd64|trixie:amd64) ;;
              *) die "Debian 原生安装支持 12/13 的 x86_64 系统，其他版本请用 Docker" ;;
            esac
            list=/etc/apt/sources.list.d/am-mysql.list
            key=/usr/share/keyrings/am-mysql.asc
            [ ! -e "$list" ] && [ ! -e "$key" ] || existing
            apt-get update
            apt-get install -y ca-certificates
            curl -fsSL https://repo.mysql.com/RPM-GPG-KEY-mysql-2025 -o "$key"
            echo "deb [arch=amd64 signed-by=$key] https://repo.mysql.com/apt/debian $VERSION_CODENAME mysql-9.7-lts" > "$list"
            chmod 644 "$key" "$list"
          fi
          apt-get update
          apt-get install -y mysql-server
          unit=mysql
          ;;
        rhel|rocky|almalinux|fedora|centos)
          manager=dnf
          command -v dnf >/dev/null 2>&1 || manager=yum
          "$manager" install -y mysql-server
          unit=mysqld
          ;;
        *) die "当前发行版暂不支持，请改用 Docker 安装" ;;
      esac
      systemctl enable --now "$unit"
      ;;
    *) die "请按教程选择对应系统的命令" ;;
  esac

  echo "正在验证连接..."
  for ((i=0; i<30; i++)); do
    if mysql --no-defaults -u root -Nse 'SELECT 1' >/dev/null 2>&1; then
      printf "ALTER USER 'root'@'localhost' IDENTIFIED WITH caching_sha2_password BY '%s';\n" "$password" |
        mysql --no-defaults -u root || die "设置密码失败，请检查 MySQL 日志"
      if answer=$(MYSQL_PWD="$password" mysql --no-defaults -u root -Nse 'SELECT 1') && [ "$answer" = 1 ]; then
        echo "MySQL 安装成功！用户 root，密码：$password（请立即保存）"
        return 0
      fi
      die "密码已设置，但登录验证未通过。请保存密码：$password"
    fi
    sleep 2
  done
  die "连接验证未通过。Mac 请运行 brew services list，Linux 请运行 systemctl status ${unit:-mysql}。"
}
main "$@"
