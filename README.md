# mysql-install

<p align="center"><a href="#一一键安装脚本"><b>一键安装脚本</b></a> &nbsp;|&nbsp; <a href="#二手动安装"><b>手动安装</b></a>（<a href="#windows-安装">Windows</a> &nbsp;|&nbsp; <a href="#macos-安装">macOS</a> &nbsp;|&nbsp; <a href="#linux-安装">Linux</a>）</p>

## 一、一键安装脚本

### 方式 A：Docker 一键安装

Linux / macOS：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install-docker.sh | bash
```

Windows（PowerShell）：

```powershell
irm https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install-docker.ps1 | iex
```

### 方式 B：原生一键安装

Windows（以**管理员身份**打开 PowerShell）：

```powershell
irm https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install.ps1 | iex
```

macOS：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install.sh | bash
```

Linux：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/mysql-install/main/scripts/install.sh | sudo bash
```

> 将 `<owner>` 替换为发布后的 GitHub 用户名。默认 root 密码为 `mysql123456`，可用环境变量 `MYSQL_ROOT_PASSWORD` 修改。

---

## 二、手动安装

### 下载安装包

| 系统 | 安装包 | 下载 |
| --- | --- | --- |
| Windows | MSI 安装程序 x86_64 | [mysql-windows-x86_64.msi](../../releases/latest/download/mysql-windows-x86_64.msi) |
| Windows | ZIP 免安装版 x86_64 | [mysql-windows-x86_64.zip](../../releases/latest/download/mysql-windows-x86_64.zip) |
| macOS | Apple Silicon（M 系列） | [mysql-macos-apple-silicon.dmg](../../releases/latest/download/mysql-macos-apple-silicon.dmg) |
| macOS | Intel | [mysql-macos-intel.dmg](../../releases/latest/download/mysql-macos-intel.dmg) |
| Linux | APT 软件源配置包 | [mysql-apt-config.deb](../../releases/latest/download/mysql-apt-config.deb) |

> 安装包由 GitHub Actions 每周一北京时间 10:00 自动从 MySQL 官方同步到 [Releases](../../releases/latest)。

---

## Windows 安装

### 第 1 步：安装 Visual C++ 运行库

MySQL 需要 Microsoft Visual C++ 2019 或更高版本的运行库。若未安装，先下载并安装 [vc_redist.x64.exe](https://aka.ms/vs/17/release/vc_redist.x64.exe)。

### 第 2 步：运行 MSI 安装程序

双击 `mysql-windows-x86_64.msi`，在 **Setup Type** 页面选择 **Full**，之后一路点击 **Next**，最后点击 **Install**，完成后点击 **Finish**。

![Windows：MySQL 安装向导选择 Full](assets/win-step1-msi.png)

### 第 3 步：用 MySQL Configurator 配置

安装结束后会自动打开 **MySQL Configurator**（也可从开始菜单打开）。各页面保持默认并点击 **Next**；在 **Accounts and Roles** 页面设置 **root 密码** 并牢记；在 **Windows Service** 页面保持勾选 **Configure MySQL Server as a Windows Service**；到 **Apply Configuration** 页面点击 **Execute**，完成后点击 **Finish**。

![Windows：MySQL Configurator 设置 root 密码](assets/win-step2-config.png)

### 第 4 步：配置环境变量并验证

将 `C:\Program Files\MySQL\MySQL Server 9.7\bin` 添加到系统环境变量 **Path**，新开一个命令提示符运行：

```bat
mysql --version
mysql -u root -p
```

输入 root 密码后出现 `mysql>` 提示符即安装成功。

![Windows：命令提示符验证 MySQL 安装](assets/win-step3-verify.png)

---

## macOS 安装

### 第 1 步：安装 MySQL 并设置 root 密码

点击左上角 **苹果菜单 → 关于本机** 确认芯片类型，下载对应的 `.dmg` 并双击打开，再双击其中的 `.pkg`，一路点击 **继续 → 安装**。安装过程中会要求设置 **root 密码**，设置后点击 **完成**。

![macOS：安装 MySQL 并设置 root 密码](assets/mac-step1-dmg.png)

### 第 2 步：确认服务已启动

打开 **系统设置**，在左侧栏最下方点击 **MySQL**，确认状态为 **正在运行**（否则点击 **启动 MySQL 服务器**）。

![macOS：系统设置中的 MySQL 面板](assets/mac-step2-settings.png)

### 第 3 步：配置环境变量并验证

在「终端」中运行：

```bash
echo 'export PATH="/usr/local/mysql/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
mysql --version
mysql -u root -p
```

![macOS：终端验证 MySQL 安装](assets/mac-step3-verify.png)

---

## Linux 安装

### 第 1 步：安装并启动 MySQL

以 Ubuntu / Debian 为例：

```bash
sudo apt update
sudo apt install -y mysql-server
sudo systemctl enable --now mysql
```

### 第 2 步：设置 root 密码

Ubuntu 默认 root 通过系统账户认证，先用 `sudo mysql` 进入并设置密码：

```bash
sudo mysql
```

```sql
ALTER USER 'root'@'localhost' IDENTIFIED WITH caching_sha2_password BY '你的密码';
exit
```

![Linux：终端安装 MySQL 并设置 root 密码](assets/linux-step1-install.png)

### 第 3 步：安全设置并验证

```bash
sudo mysql_secure_installation
mysql -u root -p
```

![Linux：mysql_secure_installation 与登录验证](assets/linux-step2-verify.png)
