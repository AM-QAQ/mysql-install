# MySQL 原生一键安装（Windows）
# 远程执行（以管理员身份打开 PowerShell）: irm https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install.ps1 | iex
# 可选环境变量: $env:MYSQL_ROOT_PASSWORD（默认 mysql123456）  $env:MYSQL_VERSION（默认自动获取 9.7 LTS 最新版）  $env:MYSQL_DOWNLOAD_URL  $env:MYSQL_HOME（默认 C:\mysql）
& {
  $ErrorActionPreference = 'Stop'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  function Info($m) { Write-Host "[MySQL] $m" -ForegroundColor Green }
  function Die($m)  { Write-Host "[MySQL] 错误: $m" -ForegroundColor Red; throw $m }

  $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Die '请以管理员身份打开 PowerShell 后再运行本脚本'
  }

  $rootPwd = if ($env:MYSQL_ROOT_PASSWORD) { $env:MYSQL_ROOT_PASSWORD } else { 'mysql123456' }
  $mysqlHome = if ($env:MYSQL_HOME) { $env:MYSQL_HOME } else { 'C:\mysql' }

  function Get-File($urls, $out) {
    foreach ($u in $urls) {
      try {
        Info "下载 $u"
        Invoke-WebRequest -Uri $u -OutFile $out -UseBasicParsing
        if ((Get-Item $out).Length -gt 1MB) { return }
      } catch { Write-Host "[MySQL] 下载失败，尝试下一个地址" -ForegroundColor Yellow }
    }
    Die "安装包下载失败"
  }

  # 1. Visual C++ 运行库（MySQL 运行依赖）
  $vcInstalled = (Test-Path 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64') -and ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64').Installed -eq 1)
  if (-not $vcInstalled) {
    Info '安装 Microsoft Visual C++ 运行库'
    $vc = Join-Path $env:TEMP 'vc_redist.x64.exe'
    Get-File @('https://aka.ms/vs/17/release/vc_redist.x64.exe') $vc
    Start-Process -FilePath $vc -ArgumentList '/install','/quiet','/norestart' -Wait
  } else {
    Info 'Visual C++ 运行库已安装'
  }

  # 2. 确定版本并下载 ZIP 免安装包
  $series = '9.7'
  $version = $env:MYSQL_VERSION
  if (-not $version) {
    try {
      $releases = Invoke-RestMethod -Uri 'https://endoflife.date/api/mysql.json' -UseBasicParsing
      $version = ($releases | Where-Object { $_.cycle -eq $series } | Select-Object -First 1).latest
    } catch { $version = $null }
    if (-not $version) { $version = '9.7.4' }
  }
  $zip = Join-Path $env:TEMP "mysql-$version-winx64.zip"
  if ($env:MYSQL_DOWNLOAD_URL) {
    $urls = @($env:MYSQL_DOWNLOAD_URL)
  } else {
    $urls = @(
      "https://cdn.mysql.com/Downloads/MySQL-$series/mysql-$version-winx64.zip",
      "https://cdn.mysql.com/Downloads/MySQL-$series/mysql-9.7.4-winx64.zip"
    )
  }
  if (-not ((Test-Path $zip) -and ((Get-Item $zip).Length -gt 1MB))) { Get-File $urls $zip }

  # 3. 解压到安装目录
  if (Get-Service -Name 'MySQL' -ErrorAction SilentlyContinue) {
    Info '检测到已有 MySQL 服务，先停止'
    Stop-Service -Name 'MySQL' -Force -ErrorAction SilentlyContinue
  }
  Info "解压到 $mysqlHome"
  $stage = Join-Path $env:TEMP 'mysql-extract'
  if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
  Expand-Archive -Path $zip -DestinationPath $stage -Force
  $inner = Get-ChildItem $stage -Directory | Select-Object -First 1
  if (-not (Test-Path $mysqlHome)) { New-Item -ItemType Directory -Path $mysqlHome | Out-Null }
  Copy-Item -Path (Join-Path $inner.FullName '*') -Destination $mysqlHome -Recurse -Force
  $bin = Join-Path $mysqlHome 'bin'
  $data = Join-Path $mysqlHome 'data'

  # 4. 写入配置文件
  $iniPath = Join-Path $mysqlHome 'my.ini'
  $basedirIni = $mysqlHome -replace '\\', '/'
  $dataIni = $data -replace '\\', '/'
  @"
[mysqld]
basedir=$basedirIni
datadir=$dataIni
port=3306
character-set-server=utf8mb4
collation-server=utf8mb4_unicode_ci

[client]
default-character-set=utf8mb4
"@ | Set-Content -Path $iniPath -Encoding ASCII

  # 5. 初始化数据目录（root 初始为空密码）
  if (-not (Test-Path (Join-Path $data 'mysql'))) {
    Info '初始化数据目录'
    & (Join-Path $bin 'mysqld.exe') --defaults-file="$iniPath" --initialize-insecure --console
    if ($LASTEXITCODE -ne 0) { Die '初始化失败' }
  } else {
    Info '数据目录已存在，跳过初始化'
  }

  # 6. 安装并启动 Windows 服务
  if (-not (Get-Service -Name 'MySQL' -ErrorAction SilentlyContinue)) {
    Info '注册 Windows 服务 MySQL'
    & (Join-Path $bin 'mysqld.exe') --install MySQL --defaults-file="$iniPath"
  }
  Set-Service -Name 'MySQL' -StartupType Automatic
  if ((Get-Service -Name 'MySQL').Status -ne 'Running') { Start-Service -Name 'MySQL' }

  # 7. 设置 root 密码
  Info '等待服务就绪并设置 root 密码'
  $mysql = Join-Path $bin 'mysql.exe'
  $ready = $false
  for ($i = 0; $i -lt 30; $i++) {
    & (Join-Path $bin 'mysqladmin.exe') ping --silent 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $ready = $true; break }
    Start-Sleep -Seconds 2
  }
  if (-not $ready) { Die 'MySQL 服务未能启动，请查看 data 目录下的 .err 日志' }
  $escaped = $rootPwd -replace "\\", "\\\\" -replace "'", "\\'"
  $sql = "ALTER USER 'root'@'localhost' IDENTIFIED BY '$escaped';"
  & $mysql -u root --connect-expired-password -e $sql 2>$null
  if ($LASTEXITCODE -ne 0) {
    & $mysql -u root "-p$rootPwd" -e 'SELECT 1;' 2>$null
    if ($LASTEXITCODE -ne 0) { Die '设置 root 密码失败（可能已设置过其他密码）' }
  }

  # 8. 加入系统 PATH
  $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
  if (($machinePath -split ';') -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', ($machinePath.TrimEnd(';') + ';' + $bin), 'Machine')
    Info "已将 $bin 加入系统 PATH（新开的终端生效）"
  }
  $env:Path = $env:Path + ';' + $bin

  & $mysql --version
  Write-Host ''
  Write-Host '==================== MySQL 安装完成 ===================='
  Write-Host "  安装目录 : $mysqlHome"
  Write-Host '  地址     : 127.0.0.1:3306'
  Write-Host '  用户     : root'
  Write-Host "  密码     : $rootPwd"
  Write-Host '  服务     : MySQL（开机自动启动）'
  Write-Host ''
  Write-Host '  登录     : mysql -u root -p   （请新开一个终端）'
  Write-Host '========================================================'
}
