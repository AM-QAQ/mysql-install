# MySQL Docker 一键安装（Windows）
# 远程执行: irm https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install-docker.ps1 | iex
# 可选环境变量见下方默认值；如需 Docker 镜像加速，请在 Docker Desktop 设置中配置
& {
  $ErrorActionPreference = 'Stop'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  function Info($m) { Write-Host "[MySQL] $m" -ForegroundColor Green }
  function Die($m)  { Write-Host "[MySQL] 错误: $m" -ForegroundColor Red; throw $m }

  $port = if ($env:MYSQL_PORT) { $env:MYSQL_PORT } else { '3306' }
  $rootPwd = if ($env:MYSQL_ROOT_PASSWORD) { $env:MYSQL_ROOT_PASSWORD } else { 'mysql123456' }
  $db = if ($env:MYSQL_DATABASE) { $env:MYSQL_DATABASE } else { 'mydb' }
  $image = if ($env:MYSQL_IMAGE) { $env:MYSQL_IMAGE } else { 'mysql:9.7' }
  $workdir = if ($env:MYSQL_DOCKER_DIR) { $env:MYSQL_DOCKER_DIR } else { Join-Path $HOME 'mysql-docker' }

  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Die '未检测到 docker。请先安装 Docker Desktop：参见 docker-install 仓库（https://github.com/<owner>/docker-install）'
  }
  docker compose version *> $null
  if ($LASTEXITCODE -ne 0) { Die '未检测到 docker compose。请先安装 Docker Desktop：参见 docker-install 仓库（https://github.com/<owner>/docker-install）' }
  docker info *> $null
  if ($LASTEXITCODE -ne 0) { Die 'Docker 未运行。请先启动 Docker Desktop，待其显示运行中后再执行本脚本' }

  Info "创建工作目录: $workdir"
  New-Item -ItemType Directory -Force -Path (Join-Path $workdir 'data') | Out-Null

  @("MYSQL_PORT=$port", "MYSQL_ROOT_PASSWORD=$rootPwd", "MYSQL_DATABASE=$db", "MYSQL_IMAGE=$image") | Set-Content -Path (Join-Path $workdir '.env') -Encoding ASCII

  @'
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
'@ | Set-Content -Path (Join-Path $workdir 'docker-compose.yml') -Encoding ASCII

  Info "拉取镜像并启动容器"
  Push-Location $workdir
  try {
    docker compose up -d
    if ($LASTEXITCODE -ne 0) { Die 'docker compose up 失败' }
  } finally { Pop-Location }

  Info '等待 MySQL 启动...'
  $ok = $false
  for ($i = 0; $i -lt 45; $i++) {
    docker exec mysql mysqladmin ping -h 127.0.0.1 -uroot "-p$rootPwd" --silent *> $null
    if ($LASTEXITCODE -eq 0) { $ok = $true }
    if ($ok) { break }
    Start-Sleep -Seconds 2
  }
  $state = (docker inspect -f '{{.State.Status}}' mysql 2>$null)
  if ($state -ne 'running') { Die "容器未运行（状态: $state），请查看日志: docker logs mysql" }
  if (-not $ok) { Info '容器已运行，但服务仍在初始化，稍后再试连接' }

  Write-Host ''
  Write-Host '==================== MySQL (Docker) 安装完成 ===================='
  Write-Host "  容器状态 : $state"
  Write-Host "  工作目录 : $workdir   （数据保存在 $workdir\data）"
  Write-Host "  地址     : 127.0.0.1:$port"
  Write-Host '  用户     : root'
  Write-Host "  密码     : $rootPwd"
  Write-Host "  数据库   : $db"
  Write-Host ''
  Write-Host '  进入命令行: docker exec -it mysql mysql -uroot -p'
  Write-Host ''
  Write-Host "  停止 / 启动: cd $workdir; docker compose stop   或   docker compose start"
  Write-Host '=================================================================='
}
