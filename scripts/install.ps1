# MySQL 原生一键安装（Windows）
# 远程执行（以管理员身份打开 PowerShell）: irm https://raw.githubusercontent.com/AM-QAQ/mysql-install/main/scripts/install.ps1 | iex
# 可选环境变量: $env:MYSQL_ROOT_PASSWORD（默认随机生成）  $env:MYSQL_VERSION（默认自动获取 9.7 LTS 最新版）  $env:MYSQL_DOWNLOAD_URL  $env:MYSQL_HOME（默认 C:\mysql）
& {
  $ErrorActionPreference = 'Stop'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  function Info($m) { Write-Host "[MySQL] $m" -ForegroundColor Green }
  function Die($m)  { Write-Host "[MySQL] 错误: $m" -ForegroundColor Red; throw $m }

  $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Die '请以管理员身份打开 PowerShell 后再运行本脚本'
  }
  $mysqlHome = if ($env:MYSQL_HOME) { $env:MYSQL_HOME } else { 'C:\mysql' }
  if ((Get-Service -Name 'MySQL*','MariaDB*' -ErrorAction SilentlyContinue) -or
      (Get-Command mysqld.exe -ErrorAction SilentlyContinue) -or
      (Test-Path -LiteralPath $mysqlHome) -or (Test-Path "$env:ProgramData\MySQL\MySQL Server*")) {
    Die '检测到 MySQL 服务或目录，已停止。请先检查原来的安装。'
  }
  if ([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port -contains 3306) {
    Die '端口 3306 已被占用，请确认是否装过 MySQL。'
  }
  $ProgressPreference = 'SilentlyContinue'
  $tempDir = Join-Path $env:TEMP ([guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tempDir | Out-Null

  function New-Password {
    $buf = New-Object byte[] 18
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($buf) } finally { $rng.Dispose() }
    'Aa7!' + [Convert]::ToBase64String($buf)
  }
  $rootPwd = if ($env:MYSQL_ROOT_PASSWORD) { $env:MYSQL_ROOT_PASSWORD } else { New-Password }
  if ($rootPwd -notmatch '^[a-z0-9_@%+=!.,:/-]+\z') { Die '自定义密码请使用字母、数字或 _@%+=!.,:/-' }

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

  # Visual C++ 运行库（MySQL 运行依赖）
  $vcInstalled = (Test-Path 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64') -and ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64').Installed -eq 1)
  if (-not $vcInstalled) {
    Info '安装 Microsoft Visual C++ 运行库'
    $vc = Join-Path $tempDir 'vc_redist.x64.exe'
    Get-File @('https://aka.ms/vs/17/release/vc_redist.x64.exe') $vc
    Start-Process -FilePath $vc -ArgumentList '/install','/quiet','/norestart' -Wait -PassThru | ForEach-Object {
      if ($_.ExitCode -notin 0,1638,3010) { Die 'Visual C++ 运行库安装失败' }
    }
  } else {
    Info 'Visual C++ 运行库已安装'
  }

  # 确定版本并下载 ZIP 免安装包
  $series = '9.7'
  $version = $env:MYSQL_VERSION
  if (-not $version) {
    try {
      $releases = Invoke-RestMethod -Uri 'https://endoflife.date/api/mysql.json' -UseBasicParsing
      $version = ($releases | Where-Object { $_.cycle -eq $series } | Select-Object -First 1).latest
    } catch { $version = $null }
    if (-not $version) { $version = '9.7.4' }
  }
  $zip = Join-Path $tempDir "mysql-$version-winx64.zip"
  if ($env:MYSQL_DOWNLOAD_URL) {
    $urls = @($env:MYSQL_DOWNLOAD_URL)
  } else {
    $urls = @(
      "https://cdn.mysql.com/Downloads/MySQL-$series/mysql-$version-winx64.zip",
      "https://cdn.mysql.com/Downloads/MySQL-$series/mysql-9.7.4-winx64.zip"
    )
  }
  if (-not ((Test-Path $zip) -and ((Get-Item $zip).Length -gt 1MB))) { Get-File $urls $zip }

  Info "解压到 $mysqlHome"
  $stage = Join-Path $tempDir 'files'
  Expand-Archive -Path $zip -DestinationPath $stage -Force
  $inner = Get-ChildItem $stage -Directory | Select-Object -First 1
  if (-not $inner -or -not (Test-Path (Join-Path $inner.FullName 'bin\mysqld.exe'))) { Die '安装包不完整' }
  New-Item -ItemType Directory -Path $mysqlHome | Out-Null
  Copy-Item -Path (Join-Path $inner.FullName '*') -Destination $mysqlHome -Recurse -Force
  $bin = Join-Path $mysqlHome 'bin'
  $data = Join-Path $mysqlHome 'data'

  # 写入配置文件
  $iniPath = Join-Path $mysqlHome 'my.ini'
  $basedirIni = $mysqlHome -replace '\\', '/'
  $dataIni = $data -replace '\\', '/'
  @"
[mysqld]
basedir=$basedirIni
datadir=$dataIni
port=3306
bind-address=127.0.0.1
mysqlx-bind-address=127.0.0.1
character-set-server=utf8mb4
collation-server=utf8mb4_unicode_ci

[client]
default-character-set=utf8mb4
"@ | Set-Content -Path $iniPath -Encoding ASCII

  $server = Join-Path $bin 'mysqld.exe'
  $client = Join-Path $bin 'mysql.exe'
  Info '正在初始化数据库...'
  & $server "--defaults-file=$iniPath" --initialize-insecure --console
  if ($LASTEXITCODE) { Die '初始化失败，请检查 data 目录的错误日志' }
  & $server --install MySQL "--defaults-file=$iniPath"
  if ($LASTEXITCODE) { Die '注册 MySQL 服务失败' }
  Start-Service MySQL
  $previous = $env:MYSQL_PWD
  try {
    $env:MYSQL_PWD = $null
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
      $ErrorActionPreference = 'Continue'
      $result = & $client --no-defaults -u root -Nse 'SELECT 1' 2>$null
      $ErrorActionPreference = 'Stop'
      if ($LASTEXITCODE -eq 0 -and "$result" -eq '1') { $ready = $true; break }
      Start-Sleep -Seconds 2
    }
    if (-not $ready) { Die '服务未就绪，请检查 data 目录中的错误日志' }
    "ALTER USER 'root'@'localhost' IDENTIFIED BY '$rootPwd';" | & $client --no-defaults -u root
    if ($LASTEXITCODE) { Die '设置密码失败' }
    $env:MYSQL_PWD = $rootPwd
    $answer = & $client --no-defaults -u root -Nse 'SELECT 1'
    if ($LASTEXITCODE -ne 0 -or "$answer" -ne '1') { Die 'MySQL 登录验证失败' }
  } catch {
    Stop-Service MySQL -ErrorAction SilentlyContinue
    throw
  } finally { $env:MYSQL_PWD = $previous }
  Write-Host "MySQL 安装成功！用户 root，密码：$rootPwd（请立即保存）"

  # 加入系统 PATH
  $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
  if (($machinePath -split ';') -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', ($machinePath.TrimEnd(';') + ';' + $bin), 'Machine')
    Info "已将 $bin 加入系统 PATH（新开的终端生效）"
  }
  $env:Path = $env:Path + ';' + $bin

  if ((Split-Path -Parent $tempDir) -eq $env:TEMP.TrimEnd('\') -and (Split-Path -Leaf $tempDir) -match '^[a-f0-9]{32}$') {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}
