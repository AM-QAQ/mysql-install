# MySQL 安装教程

**只选一种方式。** 第一次安装，选下方的系统，复制命令一键安装。想手动操作就展开图文步骤。已经装好 Docker 的用户也可以选 [Docker 安装](#docker-安装)。

[Windows](#windows) · [macOS](#macos) · [Linux](#linux) · [安装遇到问题](#安装遇到问题)

适合个人电脑首次安装。已装过的用户请先按图文步骤末尾的方法验证。配图仅供参考。

## Windows

适用于 Intel / AMD 64 位电脑。

按 `Win + S`，搜索 `PowerShell`，选择 **以管理员身份运行 → 是**。复制下面的命令，粘贴到窗口并按回车。

```powershell
irm https://raw.githubusercontent.com/AM-QAQ/mysql-install/main/scripts/install.ps1 | iex
```

看到 **「MySQL 安装成功」** 就完成了。请保存脚本显示的 root 密码。

<details>
<summary>想手动安装？展开 Windows 图文步骤</summary>

### 1. 下载并安装

先安装 [微软 Visual C++ 运行库](https://aka.ms/vs/17/release/vc_redist.x64.exe)（已安装可跳过），再下载 [MySQL 安装程序（Intel / AMD 64 位）](../../releases/latest/download/mysql-windows-x86_64.msi)。

双击 `.msi`，点击 **Next**，接受许可后在 **Choose Setup Type** 页面点击 **Complete**（完整安装），再点 **Install → Finish**。

### 2. 设置密码

打开 **MySQL Configurator**（未自动打开时从开始菜单搜索）。仅本机使用时，取消勾选 **Open Windows Firewall ports for network access**。在 **Accounts and Roles** 输入两次自己设置的 root 密码，记好密码。保持勾选 **Windows Service** 页的服务选项，最后点 **Execute → Finish**。

![Windows：MySQL Configurator 设置 root 密码](assets/win-step2-config.png)

### 3. 添加 Path

1. 按 `Win + E` 打开文件资源管理器，把 `C:\Program Files\MySQL` 粘贴到地址栏，按回车。
2. 依次打开 名称以 **MySQL Server** 开头的文件夹和里面的 **bin** 文件夹。确认能看到 `mysql.exe`，按 `Ctrl + L` 再按 `Ctrl + C` 复制地址。
3. 按 `Win + S`，搜索并打开 **编辑系统环境变量**，点 **环境变量**。
4. 在上方 **用户变量** 中双击 **Path**，点 **新建**，按 `Ctrl + V` 粘贴地址。保留原有条目，逐层点 **确定**。

> 粘贴后的路径类似 `C:\Program Files\MySQL\MySQL Server 9.7\bin`，版本号以你的电脑为准。

### 4. 验证

关掉旧终端。按 `Win + R`，输入 `cmd` 并回车，运行下面的命令。

```bat
mysql -u root -p
```

输入第 2 步设置的密码并回车，输入时不会显示字符。看到 **`mysql>`** 就成功了。

![Windows：命令提示符验证 MySQL 安装](assets/win-step3-verify.png)

</details>

## macOS

按 `Command + 空格`，输入「终端」并回车。首次运行会按需安装 Homebrew。如需密码，输入电脑登录密码并回车，输入时屏幕不会显示字符。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/mysql-install/main/scripts/install.sh | bash
```

看到 **「MySQL 安装成功」** 就完成了。请保存脚本显示的 root 密码。

<details>
<summary>想手动安装？展开 macOS 图文步骤</summary>

点击左上角 **苹果菜单 → 关于本机**。显示 M 系列芯片就下载 [苹果芯片版](../../releases/latest/download/mysql-macos-apple-silicon.dmg)，显示 Intel 就下载 [Intel 版](../../releases/latest/download/mysql-macos-intel.dmg)。

双击 `.dmg`，再双击其中的 `.pkg`。按提示点 **继续 → 安装**，设置并保存 root 密码。

![macOS：安装 MySQL 并设置 root 密码](assets/mac-step1-dmg.png)

打开 **系统设置 → MySQL**，确认正在运行。如果未运行，点 **启动 MySQL 服务器**。

![macOS：系统设置中的 MySQL 面板](assets/mac-step2-settings.png)

在终端逐行运行，最后输入刚才设置的密码并回车。

```bash
echo 'export PATH="/usr/local/mysql/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
mysql -u root -p
```

看到 **`mysql>`** 就成功了。

![macOS：终端验证 MySQL 安装](assets/mac-step3-verify.png)

</details>

## Linux

Ubuntu、Debian 12 / 13（x86_64），需使用 systemd。打开终端（Ubuntu 可按 `Ctrl + Alt + T`）。如需密码，输入电脑登录密码并回车，输入时屏幕不会显示字符。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/mysql-install/main/scripts/install.sh | sudo bash
```

看到 **「MySQL 安装成功」** 就完成了。请保存脚本显示的 root 密码。

<details>
<summary>想手动安装？展开 Linux 图文步骤</summary>

以下步骤适用于 Ubuntu 24.04。Debian 12 / 13（Intel 或 AMD 64 位）请使用上方脚本，它会添加 MySQL 官方软件源。

```bash
sudo apt update
sudo apt install -y mysql-server
sudo systemctl enable --now mysql
sudo mysql
```

出现 `mysql>` 后，把下面的 `你的密码` 换成自己的密码，保留英文单引号，逐行执行。

```sql
ALTER USER 'root'@'localhost' IDENTIFIED WITH caching_sha2_password BY '你的密码';
exit
```

![Linux：终端安装 MySQL 并设置 root 密码](assets/linux-step1-install.png)

回到终端后运行 `mysql -u root -p`，输入刚才设置的密码并回车。再次看到 **`mysql>`** 就成功了。

</details>

## Docker 安装

只适用于已安装并启动 [Docker](https://github.com/AM-QAQ/docker-install) 的电脑。**如果前面已安装成功，请跳过。**

**Windows**　按 `Win + S` 搜索并打开 PowerShell。

```powershell
irm https://raw.githubusercontent.com/AM-QAQ/mysql-install/main/scripts/install-docker.ps1 | iex
```

**macOS / Linux**　打开终端。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/mysql-install/main/scripts/install-docker.sh | bash
```

看到 **「MySQL 安装成功」** 后请保存密码。端口默认只对本机开放。

## 安装遇到问题

<details>
<summary>点击查看解决方法</summary>

**提示找不到 mysql 命令**　Windows 请确认 Path 末尾是 `bin`，关闭所有终端再打开。Mac 请试 `/usr/local/mysql/bin/mysql -u root -p`。

**提示 Access denied**　确认输入的是 MySQL 的 root 密码。脚本生成的密码在安装结果中，手动安装使用自己设置的密码。

**提示目录已存在或端口被占用**　先检查是否已经安装。不要删除已有文件夹，也不要同时使用两种安装方式。

**脚本下载失败**　可展开对应系统的手动步骤。Linux 提示没有 `curl` 时，Ubuntu / Debian 可先运行 `sudo apt update && sudo apt install -y curl`。

</details>
