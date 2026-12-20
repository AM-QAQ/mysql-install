#!/usr/bin/env bash
# MySQL 原生一键安装（Linux / macOS）
# Linux : curl -fsSL https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install.sh | sudo bash
# macOS : curl -fsSL https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install.sh | bash
# 可选环境变量: MYSQL_ROOT_PASSWORD（默认 mysql123456）  USE_MIRROR=0 关闭国内镜像加速（默认开启，使用清华 TUNA 镜像）
main() {
  set -euo pipefail

  MYSQL_ROOT_PASSWORD="${MYSQL_ROOT_PASSWORD:-mysql123456}"
  USE_MIRROR="${USE_MIRROR:-1}"

  info() { printf '\033[1;32m[MySQL]\033[0m %s\n' "$*"; }
  die()  { printf '\033[1;31m[MySQL] 错误:\033[0m %s\n' "$*" >&2; exit 1; }

  sql_escape() { printf '%s' "$1" | sed "s/\\\\/\\\\\\\\/g; s/'/\\\\\\\\'/g"; }

  set_root_password_linux() {
    local pw
    pw="$(sql_escape "$MYSQL_ROOT_PASSWORD")"
    if sudo mysql -e "SELECT 1" >/dev/null 2>&1; then
      sudo mysql -e "ALTER USER 'root'@'localhost' IDENTIFIED WITH caching_sha2_password BY '$pw'; FLUSH PRIVILEGES;"
    elif mysql -u root -p"$MYSQL_ROOT_PASSWORD" -e "SELECT 1" >/dev/null 2>&1; then
      info "root 密码已是指定密码"
    else
      die "无法以 root 登录 MySQL，请手动检查"
    fi
  }

  install_linux() {
    local sudo_cmd=""
    if [ "$(id -u)" -ne 0 ]; then
      command -v sudo >/dev/null 2>&1 || die "请使用 root 运行，或先安装 sudo"
      sudo_cmd="sudo"
    fi
    # shellcheck disable=SC1091
    . /etc/os-release
    case "${ID:-} ${ID_LIKE:-}" in
      *debian*|*ubuntu*)
        if [ "$USE_MIRROR" = "1" ]; then
          info "将 Ubuntu/Debian 软件源切换为清华 TUNA 镜像"
          $sudo_cmd sed -i -E 's@(https?://)([a-zA-Z0-9.-]*\.)?(archive|security|ports)\.ubuntu\.com@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)deb\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)security\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g' /etc/apt/sources.list 2>/dev/null || true
          $sudo_cmd find /etc/apt/sources.list.d -maxdepth 1 -type f \( -name '*.list' -o -name '*.sources' \) -exec sed -i -E 's@(https?://)([a-zA-Z0-9.-]*\.)?(archive|security|ports)\.ubuntu\.com@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)deb\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)security\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g' {} + 2>/dev/null || true
        fi
        info "安装 mysql-server"
        $sudo_cmd apt-get update
        $sudo_cmd env DEBIAN_FRONTEND=noninteractive apt-get install -y mysql-server
        $sudo_cmd systemctl enable --now mysql
        ;;
      *rhel*|*fedora*|*centos*|*rocky*|*almalinux*)
        if [ "$USE_MIRROR" = "1" ]; then
          info "将 CentOS/Rocky/Alma 软件源切换为清华 TUNA 镜像"
          $sudo_cmd sed -i -e 's|^mirrorlist=|#mirrorlist=|g' -e 's|^#baseurl=http://dl.rockylinux.org/|baseurl=https://mirrors.tuna.tsinghua.edu.cn/|g' -e 's|^#baseurl=https://dl.rockylinux.org/|baseurl=https://mirrors.tuna.tsinghua.edu.cn/|g' /etc/yum.repos.d/*.repo 2>/dev/null || true
        fi
        info "安装 mysql-server"
        if command -v dnf >/dev/null 2>&1; then
          $sudo_cmd dnf install -y mysql-server || $sudo_cmd dnf install -y @mysql
        else
          $sudo_cmd yum install -y mysql-server
        fi
        $sudo_cmd systemctl enable --now mysqld
        ;;
      *)
        die "暂不支持的 Linux 发行版: ${ID:-unknown}（支持 Ubuntu / Debian / RHEL 系）"
        ;;
    esac

    info "设置 root 密码"
    set_root_password_linux
    mysql --version
  }

  install_macos() {
    [ "$(id -u)" -ne 0 ] || die "macOS 请不要用 sudo 运行本脚本"
    if [ "$USE_MIRROR" = "1" ]; then
      export HOMEBREW_API_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api"
      export HOMEBREW_BOTTLE_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles"
      export HOMEBREW_BREW_GIT_REMOTE="https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git"
      export HOMEBREW_CORE_GIT_REMOTE="https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git"
      export HOMEBREW_PIP_INDEX_URL="https://pypi.tuna.tsinghua.edu.cn/simple"
    fi
    export HOMEBREW_NO_AUTO_UPDATE=1
    export NONINTERACTIVE=1

    if ! command -v brew >/dev/null 2>&1; then
      info "安装 Homebrew"
      /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/null
    fi
    if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"; fi
    command -v brew >/dev/null 2>&1 || die "Homebrew 安装失败"

    info "安装 mysql"
    brew install mysql
    brew services start mysql

    local prefix
    prefix="$(brew --prefix)"
    if ! grep -q 'brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
      printf 'eval "$(%s/bin/brew shellenv)"\n' "$prefix" >> "$HOME/.zprofile"
    fi

    info "等待 MySQL 启动..."
    local _
    for _ in $(seq 1 30); do
      if "$prefix/opt/mysql/bin/mysqladmin" ping --silent >/dev/null 2>&1; then break; fi
      sleep 2
    done
    info "设置 root 密码"
    if "$prefix/opt/mysql/bin/mysql" -u root -e "SELECT 1" >/dev/null 2>&1; then
      "$prefix/opt/mysql/bin/mysql" -u root -e "ALTER USER 'root'@'localhost' IDENTIFIED BY '$(sql_escape "$MYSQL_ROOT_PASSWORD")';"
    elif "$prefix/opt/mysql/bin/mysql" -u root -p"$MYSQL_ROOT_PASSWORD" -e "SELECT 1" >/dev/null 2>&1; then
      info "root 密码已是指定密码"
    else
      die "无法以 root 登录 MySQL，请手动检查"
    fi
    "$prefix/opt/mysql/bin/mysql" --version
  }

  case "$(uname -s)" in
    Linux)  install_linux ;;
    Darwin) install_macos ;;
    *) die "不支持的系统: $(uname -s)（Windows 请使用 scripts/install.ps1）" ;;
  esac

  cat <<EOF

==================== MySQL 安装完成 ====================
  地址   : 127.0.0.1:3306
  用户   : root
  密码   : $MYSQL_ROOT_PASSWORD

  登录   : mysql -u root -p
========================================================
EOF
}
main "$@"
