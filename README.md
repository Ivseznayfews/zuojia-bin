# 作家助手（AuthorWrite）非官方 Arch Linux 打包项目

# Yuewen AuthorWrite --- Unofficial Arch Linux Packaging

> 中文在前，英文紧随其后。 / Chinese first, followed by English.

  项目 / Project                     信息 / Information
  ---------------------------------- -------------------------------------------------
  软件包 / Package                   `authorwrite-bin`
  上游软件 / Upstream                阅文作家助手 / Yuewen AuthorWrite
  当前上游版本 / Upstream version    `5.24.0`
  当前打包修订 / Package release     `5`
  当前软件包版本 / Package version   `5.24.0-5`
  目标架构 / Architecture            `x86_64`
  维护者 / Maintainer                `Ivseznayfews`
  项目性质 / Status                  非官方社区打包 / Unofficial community packaging

------------------------------------------------------------------------

## 目录 / Contents

1.  [项目简介 / Introduction](#1-项目简介--introduction)
2.  [项目目标与范围 / Goals and
    Scope](#2-项目目标与范围--goals-and-scope)
3.  [当前状态 / Current Status](#3-当前状态--current-status)
4.  [技术实现 / Technical
    Implementation](#4-技术实现--technical-implementation)
5.  [项目文件结构 / Repository
    Structure](#5-项目文件结构--repository-structure)
6.  [环境要求 / Requirements](#6-环境要求--requirements)
7.  [安装方法 / Installation](#7-安装方法--installation)
8.  [构建与验证 / Build and
    Verification](#8-构建与验证--build-and-verification)
9.  [启动与输入法 / Launching and Input
    Methods](#9-启动与输入法--launching-and-input-methods)
10. [更新机制 / Update Mechanism](#10-更新机制--update-mechanism)
11. [安全说明 / Security Notes](#11-安全说明--security-notes)
12. [故障排查 / Troubleshooting](#12-故障排查--troubleshooting)
13. [卸载 / Uninstallation](#13-卸载--uninstallation)
14. [参与贡献 / Contributing](#14-参与贡献--contributing)
15. [免责声明 / Disclaimer](#15-免责声明--disclaimer)
16. [常见问题 / FAQ](#16-常见问题--faq)

------------------------------------------------------------------------

## 1. 项目简介 / Introduction

### 中文

`authorwrite-bin` 是一个面向 Arch Linux
及其衍生发行版的阅文作家助手非官方打包项目。

阅文作家助手的 Linux 安装包以 Debian `.deb` 格式提供，而 Arch Linux 使用
pacman 软件包管理体系。本项目通过 `PKGBUILD` 将官方 Debian
安装包重新组织为 Arch Linux 原生软件包，使用户可以使用 `makepkg`
构建，并通过 pacman 安装、查询、升级和卸载。

项目使用自定义下载脚本，在构建时请求阅文官方下载接口，获取对应版本的临时下载地址，再下载官方安装包。仓库本身只保存打包配置、下载脚本、元数据和文档，不保存大型
DEB 安装包。

项目还提供兼容性启动器，用于在部分 Linux
桌面环境中排查或规避应用程序启动问题。

**本项目不是作家助手官方 Linux 发行版，也不是作家助手的源代码项目。**
它只维护 Arch Linux 侧的下载、打包和启动适配。

### English

`authorwrite-bin` is an unofficial packaging project for Yuewen
AuthorWrite on Arch Linux and Arch-based distributions.

The Linux installer for Yuewen AuthorWrite is distributed in Debian
`.deb` format, while Arch Linux uses pacman. This project uses a
`PKGBUILD` to repackage the official Debian installer as a native Arch
package. Users can build it with `makepkg` and manage it with pacman.

A custom downloader requests a temporary download URL from Yuewen's
official download API during the build. The repository stores packaging
instructions, the downloader, metadata, and documentation rather than
the large DEB installer.

A compatibility launcher is also provided to help diagnose or work
around startup problems in some Linux desktop environments.

**This is not an official Linux release from Yuewen, nor is it the
source code of AuthorWrite.** It maintains only the Arch Linux download,
packaging, and launch adaptations.

## 2. 项目目标与范围 / Goals and Scope

### 中文

项目目标：

-   将官方 DEB 重新打包为 Arch Linux 软件包。
-   在构建时自动获取官方安装包，避免依赖长期有效的固定 CDN 地址。
-   检查官方接口返回的文件名、版本和下载域名。
-   使用 SHA-256 校验下载内容。
-   保留上游桌面文件和图标，并提供命令行启动入口。
-   提供兼容性启动方式，便于排查桌面启动问题。
-   将下载逻辑、打包逻辑和 AUR 元数据分开维护。

项目不负责：

-   修改或重新开发作家助手本体。
-   提供 Windows、macOS 或非 `x86_64` 版本。
-   提供阅文账号、短信验证、扫码登录或云服务。
-   保证所有桌面环境、显卡驱动和输入法组合均可工作。
-   修复上游应用程序自身的缺陷。

### English

Project goals:

-   Repackage the official DEB as an Arch Linux package.
-   Retrieve the official installer during builds instead of relying on
    a permanently stored CDN URL.
-   Validate the filename, version, and download host returned by the
    official API.
-   Verify downloaded content with SHA-256.
-   Retain upstream desktop files and icons and provide command-line
    launchers.
-   Provide a compatibility launch path for desktop startup diagnosis.
-   Maintain download logic, packaging logic, and AUR metadata
    separately.

Out of scope:

-   Modifying or reimplementing AuthorWrite itself.
-   Providing Windows, macOS, or non-`x86_64` packages.
-   Providing Yuewen accounts, SMS verification, QR login, or cloud
    services.
-   Guaranteeing compatibility with every desktop environment, graphics
    driver, or input method.
-   Fixing defects in the upstream application.

## 3. 当前状态 / Current Status

### 中文

以下信息对应当前工作目录中的打包配置，后续可能随上游版本或打包修订而变化。

  项目         当前值
  ------------ ------------------------------
  软件包名称   `authorwrite-bin`
  上游版本     `5.24.0`
  打包修订号   `5`
  软件包版本   `5.24.0-5`
  架构         `x86_64`
  软件来源     阅文官方 Debian 安装包
  下载方式     官方 API + 自定义 `DLAGENTS`
  构建工具     `makepkg`
  安装管理     pacman

当前工作版本已经完成 Bash 语法检查、PKGBUILD 语法检查、`.SRCINFO`
生成、源文件校验、隔离目录中的实际下载测试、本地软件包构建、软件包信息检查和归档完整性检查。

这些结果证明对应的打包流程和文件检查已通过，不代表所有硬件、桌面环境和运行场景均已测试。

### English

The following values reflect the packaging configuration in the current
working directory and may change with upstream releases or packaging
revisions.

  Item               Current value
  ------------------ ----------------------------------
  Package            `authorwrite-bin`
  Upstream version   `5.24.0`
  Package release    `5`
  Package version    `5.24.0-5`
  Architecture       `x86_64`
  Source             Official Yuewen Debian installer
  Download           Official API + custom `DLAGENTS`
  Build tool         `makepkg`
  Package manager    pacman

The current working revision has passed Bash and PKGBUILD syntax checks,
`.SRCINFO` generation, source verification, an actual download test in
an isolated directory, local package construction, package metadata
inspection, and archive integrity inspection.

These results validate the corresponding packaging steps. They do not
mean that every hardware configuration, desktop environment, or runtime
scenario has been tested.

## 4. 技术实现 / Technical Implementation

### 4.1 构建流程 / Build Pipeline

中文：构建由 `makepkg` 控制。它读取 `PKGBUILD`，获取
`download.sh`，通过自定义 `DLAGENTS` 调用下载器；下载器请求阅文
API，验证响应、文件名、版本和域名，再通过 HTTPS 下载 DEB。`makepkg`
随后执行 SHA-256 校验，`package()` 从 DEB 中提取
`data.tar.xz`，整理文件并生成 Arch 软件包。

English: The build is controlled by `makepkg`. It reads `PKGBUILD`,
retrieves `download.sh`, and invokes the downloader through custom
`DLAGENTS`. The downloader requests Yuewen's API, validates the
response, filename, version, and host, then downloads the DEB over
HTTPS. `makepkg` verifies the SHA-256 checksum. The `package()` function
extracts `data.tar.xz`, arranges the files, and creates the Arch
package.

``` text
makepkg
  |
  v
PKGBUILD -> download.sh
                |
                v
        Yuewen official API
                |
                v
        Validate response
        filename / version / host
                |
                v
        HTTPS download of DEB
                |
                v
        SHA-256 verification
                |
                v
        Extract data.tar.xz
                |
                v
        Install files and launchers
                |
                v
        Arch Linux package
```

### 4.2 官方下载 API / Official Download API

中文：当前脚本使用的接口：

``` text
https://write.qq.com/ccauthorweb/desk/author/getApk
```

请求参数包括：

-   `downType=linux_X64-deb`
-   `timestamp`：Unix 秒级时间戳
-   `sign`：按当前脚本实现计算的 MD5 值
-   HTTP 请求头 `timestamp`：毫秒级时间戳
-   HTTP 请求头 `ptform=authorwrite`

脚本要求 API 返回 `returnCode=2000`，并从 `result.downUrl`
取得下载地址。随后检查返回文件名是否与 `pkgver`
对应，以及下载主机是否为预期的阅文 CDN。

若 `PKGBUILD` 声明 `5.24.0`，但 API
返回其他版本，下载器会停止，不会静默使用不匹配的文件。

这里的 MD5 是当前 API 请求协议的一部分，不应被理解为独立的安全认证机制。

English: The current endpoint is:

``` text
https://write.qq.com/ccauthorweb/desk/author/getApk
```

The request includes:

-   `downType=linux_X64-deb`
-   `timestamp`: Unix timestamp in seconds
-   `sign`: MD5 value calculated according to the current script
-   HTTP header `timestamp`: timestamp in milliseconds
-   HTTP header `ptform=authorwrite`

The script requires `returnCode=2000` and obtains the download URL from
`result.downUrl`. It then checks that the returned filename matches
`pkgver` and that the download host is the expected Yuewen CDN.

If `PKGBUILD` declares `5.24.0` but the API returns a different version,
the downloader stops instead of silently using a mismatched file.

The MD5 value is part of the current API request protocol; it should not
be regarded as an independent security authentication mechanism.

### 4.3 下载检查 / Download Validation

中文：下载器执行以下检查：

1.  从源 URI 提取文件名。
2.  匹配 `authorwrite_VERSION_amd64.deb` 格式。
3.  提取预期版本。
4.  请求官方 API 并读取临时下载地址。
5.  比较预期文件名与 API 返回文件名。
6.  限制下载主机为 `author-appapkcdn.yuewen.com`。
7.  限制下载协议为 HTTPS。
8.  设置连接超时、总超时和重试次数。
9.  由 `makepkg` 根据 `sha256sums` 校验实际下载内容。

这些检查降低了错误地址、版本不匹配和传输内容变化带来的风险，但不能代替对上游服务器及应用程序的完整安全审计。

English: The downloader:

1.  Extracts the filename from the source URI.
2.  Matches `authorwrite_VERSION_amd64.deb`.
3.  Extracts the expected version.
4.  Requests the official API and obtains a temporary URL.
5.  Compares the expected and returned filenames.
6.  Restricts the host to `author-appapkcdn.yuewen.com`.
7.  Requires HTTPS.
8.  Sets connection timeout, total timeout, and retry options.
9.  Relies on `makepkg` and `sha256sums` to verify the downloaded
    content.

These checks reduce risks from incorrect URLs, version mismatches, and
changed transfer content. They do not replace a complete security audit
of the upstream server or application.

### 4.4 DEB 重新打包 / DEB Repackaging

中文：项目不运行 Debian 安装脚本，而是提取 DEB 中的应用程序数据：

``` bash
ar p "$srcdir/$deb" data.tar.xz > "$srcdir/data.tar.xz"
bsdtar -xf "$srcdir/data.tar.xz" -C "$pkgdir"
```

-   `ar`：读取 DEB 归档。
-   `data.tar.xz`：包含应用程序主体文件。
-   `bsdtar`：解压数据归档。
-   `pkgdir`：makepkg 组装最终软件包的临时目录。

English: The project does not execute Debian installation scripts. It
extracts the application payload:

``` bash
ar p "$srcdir/$deb" data.tar.xz > "$srcdir/data.tar.xz"
bsdtar -xf "$srcdir/data.tar.xz" -C "$pkgdir"
```

-   `ar`: Reads the DEB archive.
-   `data.tar.xz`: Contains the main application payload.
-   `bsdtar`: Extracts the data archive.
-   `pkgdir`: Temporary directory used by makepkg to assemble the
    package.

### 4.5 启动器 / Launchers

中文：当前软件包提供：

  命令                   作用
  ---------------------- -------------------------------------------
  `authorwrite`          指向 `/opt/作家助手/authorwrite` 的软链接
  `authorwrite-compat`   使用兼容参数启动应用程序

兼容启动器设置：

``` bash
export GTK_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
```

并传入：

``` text
--ozone-platform=x11
--disable-gpu
--disable-dev-shm-usage
--no-sandbox
```

当前桌面入口的 `Exec` 指向
`/usr/bin/authorwrite-compat %U`，所以从桌面菜单启动默认使用兼容模式。`--no-sandbox`
的安全影响见第 11 节。

English: The package provides:

  -----------------------------------------------------------------------
  Command                             Purpose
  ----------------------------------- -----------------------------------
  `authorwrite`                       Symlink to
                                      `/opt/作家助手/authorwrite`

  `authorwrite-compat`                Starts the application with
                                      compatibility options
  -----------------------------------------------------------------------

The compatibility launcher sets:

``` bash
export GTK_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
```

and passes:

``` text
--ozone-platform=x11
--disable-gpu
--disable-dev-shm-usage
--no-sandbox
```

The current desktop entry uses `Exec=/usr/bin/authorwrite-compat %U`, so
launching from the application menu uses compatibility mode by default.
See Section 11 for the security implications of `--no-sandbox`.

## 5. 项目文件结构 / Repository Structure

### 中文

建议 GitHub 仓库只保存维护所需文件：

``` text
authorwrite-bin/
├── PKGBUILD
├── .SRCINFO
├── download.sh
├── README.md
└── .gitignore
```

  文件            作用
  --------------- -----------------------------------------------
  `PKGBUILD`      Arch 软件包构建规则
  `.SRCINFO`      由 `makepkg --printsrcinfo` 生成的 AUR 元数据
  `download.sh`   请求官方 API、验证版本并下载 DEB
  `README.md`     中英文项目文档
  `.gitignore`    排除本地安装包、缓存和构建产物

不要提交
`*.deb`、`*.pkg.tar.zst`、`src/`、`pkg/`、`inspect/`、临时日志、私钥、访问令牌或个人配置。`.SRCINFO`
应保留并随 `PKGBUILD` 更新。

### English

The GitHub repository should contain only the files needed to maintain
the project:

``` text
authorwrite-bin/
├── PKGBUILD
├── .SRCINFO
├── download.sh
├── README.md
└── .gitignore
```

  -----------------------------------------------------------------------
  File                                Purpose
  ----------------------------------- -----------------------------------
  `PKGBUILD`                          Arch package build instructions

  `.SRCINFO`                          AUR metadata generated by
                                      `makepkg --printsrcinfo`

  `download.sh`                       Requests the official API,
                                      validates the version, and
                                      downloads the DEB

  `README.md`                         Chinese and English documentation

  `.gitignore`                        Excludes local installers, caches,
                                      and build artifacts
  -----------------------------------------------------------------------

Do not commit `*.deb`, `*.pkg.tar.zst`, `src/`, `pkg/`, `inspect/`,
temporary logs, private keys, access tokens, or personal configuration.
Keep `.SRCINFO` and update it whenever `PKGBUILD` changes.

### 推荐 `.gitignore` / Recommended `.gitignore`

``` gitignore
*.deb
*.deb.part
*.deb.new
*.pkg.tar.zst
*.pkg.tar.xz
*.pkg.tar.gz
*.sig
src/
pkg/
inspect/
*.log
*.tmp
*.part
*~
.DS_Store
Thumbs.db
```

## 6. 环境要求 / Requirements

### 中文

**目标运行环境：**

-   Arch Linux 或 Arch 系衍生发行版。
-   `x86_64` 架构。
-   能访问阅文官方下载 API 和 CDN。
-   支持 GTK/Chromium 类桌面应用的图形环境。
-   满足应用程序动态链接需求的系统库。

**构建依赖：**

  软件包         用途
  -------------- ----------------------
  `base-devel`   makepkg 常用构建工具
  `curl`         API 请求和文件下载
  `jq`           解析 JSON
  `binutils`     提供 `ar`
  `libarchive`   提供 `bsdtar`

安装：

``` bash
sudo pacman -S --needed base-devel curl jq binutils libarchive
```

运行时依赖由 `PKGBUILD` 的 `depends` 字段声明，pacman 会在安装时检查。

### English

**Target runtime environment:**

-   Arch Linux or an Arch-based distribution.
-   `x86_64` architecture.
-   Network access to Yuewen's official API and CDN.
-   A graphical environment capable of running GTK/Chromium-based
    applications.
-   System libraries required by the application.

**Build dependencies:**

  Package        Purpose
  -------------- ----------------------------
  `base-devel`   Common makepkg build tools
  `curl`         API requests and downloads
  `jq`           JSON parsing
  `binutils`     Provides `ar`
  `libarchive`   Provides `bsdtar`

Install them with:

``` bash
sudo pacman -S --needed base-devel curl jq binutils libarchive
```

Runtime dependencies are declared in `PKGBUILD` and checked by pacman
during installation.

## 7. 安装方法 / Installation

### 7.1 从 AUR 安装 / Install from the AUR

中文：**仅在软件包正式发布到 AUR 后适用。** 发布后可执行：

``` bash
yay -S authorwrite-bin
```

或：

``` bash
paru -S authorwrite-bin
```

升级：

``` bash
yay -Syu
```

在软件包尚未发布到 AUR 时，这些命令不会找到本项目。

English: **This method is available only after the package has been
published to the AUR.** Once published:

``` bash
yay -S authorwrite-bin
```

or:

``` bash
paru -S authorwrite-bin
```

Upgrade with:

``` bash
yay -Syu
```

These commands cannot find the package before it is published to the
AUR.

### 7.2 从 GitHub 构建 / Build from GitHub

中文：GitHub 仓库公开后：

``` bash
git clone https://github.com/Ivseznayfews/authorwrite-bin.git
cd authorwrite-bin
sudo pacman -S --needed base-devel curl jq binutils libarchive
makepkg -si
```

`-s` 检查并安装缺失依赖；`-i` 在构建成功后安装生成的软件包。

English: After the GitHub repository is public:

``` bash
git clone https://github.com/Ivseznayfews/authorwrite-bin.git
cd authorwrite-bin
sudo pacman -S --needed base-devel curl jq binutils libarchive
makepkg -si
```

`-s` checks for and installs missing dependencies; `-i` installs the
package after a successful build.

### 7.3 安装本地构建包 / Install a Local Package

``` bash
sudo pacman -U authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst
```

中文：请根据实际生成的文件名调整命令。\
English: Adjust the filename to match the package actually generated.

## 8. 构建与验证 / Build and Verification

中文：建议发布前执行以下检查：

``` bash
# 1. 检查语法
bash -n PKGBUILD
bash -n download.sh

# 2. 生成 AUR 元数据
makepkg --printsrcinfo > .SRCINFO

# 3. 获取并校验源文件
makepkg --verifysource

# 4. 构建软件包
LC_ALL=C.UTF-8 makepkg -f

# 5. 检查软件包信息
pacman -Qip authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst

# 6. 检查软件包文件列表
pacman -Qlp authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst

# 7. 检查归档
bsdtar -tf authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst > /dev/null \
  && echo "Package archive is valid"
```

每次修改 `PKGBUILD` 后都应重新生成
`.SRCINFO`。发布前还应检查软件包内容和实际运行情况。

English: Recommended pre-release checks:

``` bash
bash -n PKGBUILD
bash -n download.sh
makepkg --printsrcinfo > .SRCINFO
makepkg --verifysource
LC_ALL=C.UTF-8 makepkg -f
pacman -Qip authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst
pacman -Qlp authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst
bsdtar -tf authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst > /dev/null \
  && echo "Package archive is valid"
```

Regenerate `.SRCINFO` after every `PKGBUILD` change. Inspect the package
contents and test the application before publishing.

## 9. 启动与输入法 / Launching and Input Methods

### 中文

启动命令：

``` bash
authorwrite
authorwrite-compat
```

检查命令路径和进程：

``` bash
command -v authorwrite
command -v authorwrite-compat
pgrep -a -f authorwrite
```

当前兼容启动器通过 `--ozone-platform=x11` 使用 X11/XWayland 路径，并设置
fcitx 环境变量。它并非原生 Wayland 启动配置。

检查 fcitx5：

``` bash
pgrep -a fcitx5
env | grep -E 'GTK_IM_MODULE|QT_IM_MODULE|XMODIFIERS'
```

KDE 桌面菜单未刷新时：

``` bash
kbuildsycoca6 --noincremental
```

### English

Launch with:

``` bash
authorwrite
authorwrite-compat
```

Check command paths and running processes:

``` bash
command -v authorwrite
command -v authorwrite-compat
pgrep -a -f authorwrite
```

The compatibility launcher uses the X11/XWayland path through
`--ozone-platform=x11` and sets fcitx environment variables. It is not a
native Wayland launch configuration.

Check fcitx5:

``` bash
pgrep -a fcitx5
env | grep -E 'GTK_IM_MODULE|QT_IM_MODULE|XMODIFIERS'
```

Refresh the KDE application menu with:

``` bash
kbuildsycoca6 --noincremental
```

## 10. 更新机制 / Update Mechanism

### 中文

`pkgver` 表示上游软件版本，`pkgrel`
表示本项目针对该上游版本的打包修订号。例如：

``` bash
pkgver=5.24.0
pkgrel=5
```

**上游发布新版本时：**

1.  确认阅文官方确实发布了新版本。
2.  更新 `pkgver`，并将 `pkgrel` 重置为 `1`。
3.  确认下载器能识别新文件名。
4.  通过官方 API 下载新安装包。
5.  重新计算并更新 DEB 的 SHA-256。
6.  执行 `makepkg --printsrcinfo > .SRCINFO`。
7.  执行源文件验证和完整构建。
8.  检查软件包内容和运行情况。
9.  更新 GitHub；AUR 可用时同步更新 AUR。

**只修改打包逻辑时：** 上游版本不变，递增 `pkgrel`。

**用户升级：**

-   AUR 用户：包正式发布后使用 `yay -Syu`。
-   GitHub 用户：拉取新代码后重新执行 `makepkg -si`。
-   本地包用户：构建新包后执行 `sudo pacman -U 新包文件名`。

GitHub 仓库更新不会自动更新已经安装的软件包。

### English

`pkgver` is the upstream application version. `pkgrel` is the packaging
revision for that upstream version:

``` bash
pkgver=5.24.0
pkgrel=5
```

**When upstream releases a new version:**

1.  Confirm the release on Yuewen's official channel.
2.  Update `pkgver` and reset `pkgrel` to `1`.
3.  Confirm that the downloader recognizes the new filename.
4.  Download the new installer through the official API.
5.  Recalculate and update the DEB SHA-256 checksum.
6.  Run `makepkg --printsrcinfo > .SRCINFO`.
7.  Verify the sources and build the package.
8.  Inspect the package and test runtime behavior.
9.  Update GitHub and synchronize the AUR when available.

**For packaging-only changes:** Keep the upstream version and increment
`pkgrel`.

**User upgrades:**

-   AUR users: Run `yay -Syu` after publication.
-   GitHub users: Pull the updated source and run `makepkg -si`.
-   Local package users: Build the new package and run
    `sudo pacman -U PACKAGE_FILENAME`.

Updating GitHub does not automatically update an installed package.

## 11. 安全说明 / Security Notes

### 中文

**官方安装包与项目代码分离：** 仓库不应保存大型 DEB 文件，构建时通过官方
API 获取安装包。

**SHA-256：** `PKGBUILD` 使用 `sha256sums`
校验源文件。校验失败时不要直接修改校验值；应先确认版本、来源和文件内容。

**下载地址检查：** 下载器检查文件名、版本、域名并要求
HTTPS。这些措施不能代替完整的上游安全审计。

**Chromium 沙箱：** 当前兼容启动器包含：

``` text
--no-sandbox
```

该参数会关闭 Chromium 沙箱，降低应用进程隔离保护。因此：

-   兼容模式是当前的兼容性折中，不是理想的长期安全配置。
-   不要以 root 身份运行作家助手。
-   不要把关闭沙箱当作普通性能优化。
-   如果未来能解决原生沙箱或桌面启动问题，应优先移除该参数。
-   用户应自行判断是否接受这一风险。

当前 `PKGBUILD` 对 `chrome-sandbox` 执行
`chmod 0755`。这不等同于正确配置 Chromium 的 setuid
沙箱，不能据此声称沙箱已启用。

**非官方性质：**
本项目与阅文、腾讯或作家助手官方团队没有隶属或合作关系。

### English

**Separate the installer from project code:** The repository should not
store the large DEB file. The installer is retrieved through the
official API during the build.

**SHA-256:** `PKGBUILD` verifies source files using `sha256sums`. If
verification fails, do not simply replace the checksum. Confirm the
version, origin, and file contents first.

**Download validation:** The downloader checks the filename, version,
host, and HTTPS protocol. These measures do not replace a complete
upstream security audit.

**Chromium sandbox:** The current compatibility launcher includes:

``` text
--no-sandbox
```

This disables the Chromium sandbox and reduces process isolation.
Therefore:

-   Compatibility mode is a current workaround, not an ideal long-term
    security configuration.
-   Do not run AuthorWrite as root.
-   Do not treat disabling the sandbox as a routine performance
    optimization.
-   If native sandbox or desktop startup issues can be resolved,
    removing this option should be preferred.
-   Users should decide whether they accept this risk.

The current `PKGBUILD` runs `chmod 0755` on `chrome-sandbox`. This is
not equivalent to correctly configuring Chromium's setuid sandbox and
does not prove that the sandbox is enabled.

**Unofficial status:** This project is not affiliated with or endorsed
by Yuewen, Tencent, or the official AuthorWrite team.

## 12. 故障排查 / Troubleshooting

### API 请求失败 / API request failed

可能原因：官方接口暂时不可用、网络或 DNS
异常、上游调整请求参数、请求被拒绝。

Possible causes: temporary API outage, network or DNS issues, upstream
parameter changes, or rejected requests.

``` bash
curl -I --connect-timeout 10 https://write.qq.com/
makepkg --verifysource
```

不要为了绕过错误而使用来源不明的 DEB 或删除下载校验。

Do not use an installer from an unknown source or remove validation
checks just to bypass the error.

### 下载返回 403 / HTTP 403 during download

临时下载地址可能过期，或 CDN
对请求来源有限制。重新执行构建，让脚本通过官方 API
获取新地址。不要长期保存或复用临时 CDN URL。

The temporary URL may have expired, or the CDN may restrict the request
origin. Retry the build so the script can obtain a fresh URL through the
official API. Do not permanently store or reuse temporary CDN URLs.

### 版本不匹配 / Version mismatch

``` bash
grep -E '^(pkgver|pkgrel)=' PKGBUILD
```

确认官方版本后再更新 `pkgver` 和校验值。不要删除版本检查来强行构建。

Confirm the official release before changing `pkgver` and the checksum.
Do not remove the version check to force a build.

### SHA-256 校验失败 / SHA-256 verification failed

``` bash
grep -A5 '^sha256sums=' PKGBUILD
```

重新获取官方安装包并确认来源。只有确认文件来自预期渠道后，才更新校验值。

Retrieve the official installer again and confirm its origin. Update the
checksum only after confirming the expected source.

### 点击图标没有窗口 / No window after clicking the icon

``` bash
authorwrite-compat
pgrep -a -f authorwrite
journalctl --user -b --no-pager | grep -i authorwrite
```

从终端启动以捕获错误输出。进一步排查时，请记录完整日志、桌面环境、会话类型和显卡驱动信息。

Launch from a terminal to capture errors. For further diagnosis, record
the complete logs, desktop environment, session type, and graphics
driver.

### KDE 菜单未刷新 / KDE menu not refreshed

``` bash
kbuildsycoca6 --noincremental
```

### 中文输入异常 / Chinese input problems

``` bash
pgrep -a fcitx5
env | grep -E 'GTK_IM_MODULE|XMODIFIERS'
authorwrite-compat
```

输入法问题可能来自桌面会话、应用框架或输入法协议，不一定意味着软件包安装失败。

Input problems may be caused by the desktop session, application
framework, or input method protocol. They do not necessarily indicate a
failed package installation.

## 13. 卸载 / Uninstallation

### 中文

使用 pacman 卸载：

``` bash
sudo pacman -Rns authorwrite-bin
```

`-R` 移除软件包，`-n` 不保留标记为备份的配置文件，`-s`
移除不再被其他软件包需要的依赖。卸载前请确认没有其他软件包依赖这些依赖项。

卸载本地软件包不会删除阅文云端作品或账号数据；这些数据仍由上游服务管理。

### English

Remove the package with:

``` bash
sudo pacman -Rns authorwrite-bin
```

`-R` removes the package, `-n` does not preserve files marked as package
backups, and `-s` removes dependencies that are no longer required by
other packages. Make sure no other package needs those dependencies.

Removing the local package does not delete manuscripts or account data
stored by Yuewen's cloud service.

## 14. 参与贡献 / Contributing

### 中文

欢迎提交问题报告、兼容性测试结果和改进建议。报告问题时，尽量提供：

-   Linux 发行版及版本。
-   CPU 架构。
-   桌面环境。
-   Wayland 或 X11 会话类型。
-   显卡型号和驱动版本。
-   `authorwrite-compat` 完整终端输出。
-   `makepkg` 完整错误信息。
-   当前 `pkgver` 和 `pkgrel`。

提交前请确认问题可复现，并清除日志中的账号、令牌、个人路径等敏感信息。

维护规范：

-   修改 `PKGBUILD` 后重新生成 `.SRCINFO`。
-   打包逻辑变更时递增 `pkgrel`。
-   上游版本更新时同步更新 `pkgver`、文件名和 SHA-256。
-   不提交 DEB、构建包和缓存。
-   不随意删除版本、域名和 HTTPS 检查。
-   未经测试，不宣称新版本兼容。
-   修改启动器安全参数时，必须同步更新文档。

### English

Bug reports, compatibility results, and improvement suggestions are
welcome. Please include:

-   Linux distribution and version.
-   CPU architecture.
-   Desktop environment.
-   Wayland or X11 session type.
-   GPU model and driver version.
-   Complete `authorwrite-compat` terminal output.
-   Complete `makepkg` error output.
-   Current `pkgver` and `pkgrel`.

Make sure the issue is reproducible and remove account details, tokens,
and sensitive local paths from logs.

Maintenance rules:

-   Regenerate `.SRCINFO` after modifying `PKGBUILD`.
-   Increment `pkgrel` for packaging changes.
-   Update `pkgver`, filenames, and SHA-256 when upstream changes.
-   Do not commit DEBs, built packages, or caches.
-   Do not casually remove version, host, or HTTPS checks.
-   Do not claim compatibility without testing.
-   Update the documentation whenever launcher security options change.

## 15. 免责声明 / Disclaimer

### 中文

本项目是独立维护的非官方 Arch Linux
打包项目。`AuthorWrite`、阅文相关商标、软件名称及应用程序本体的权利归各自权利人所有。

本项目不代表阅文或腾讯官方立场，不声称拥有作家助手的著作权，也不保证上游软件的持续可用性、功能完整性、账号安全性或服务稳定性。

用户应遵守上游软件的用户协议、适用法律及相关服务规则。

### English

This is an independently maintained, unofficial Arch Linux packaging
project. The AuthorWrite name, Yuewen-related trademarks, application
name, and application remain the property of their respective rights
holders.

This project does not represent Yuewen or Tencent, does not claim
copyright ownership of AuthorWrite, and does not guarantee upstream
availability, functionality, account security, or service stability.

Users are responsible for complying with the upstream terms of service,
applicable laws, and relevant service policies.

## 16. 常见问题 / FAQ

### Q1：这是作家助手官方 Linux 版本吗？ / Is this the official Linux release?

中文：不是。这是社区维护的 Arch Linux 打包项目，应用本体来自阅文官方
DEB。\
English: No. This is a community-maintained Arch package. The
application is obtained from Yuewen's official DEB.

### Q2：为什么不把 DEB 上传到 GitHub？ / Why not upload the DEB to GitHub?

中文：安装包体积较大，项目选择在构建时通过官方 API
获取，避免在仓库中保存和分发大型二进制文件。\
English: The installer is large. The project retrieves it through the
official API during builds instead of storing and distributing a large
binary.

### Q3：为什么叫 `authorwrite-bin`？ / Why is it called `authorwrite-bin`?

中文：`-bin` 表示软件包使用预编译二进制程序，而不是从上游源代码编译。\
English: The `-bin` suffix indicates that the package uses prebuilt
binaries rather than compiling upstream source code.

### Q4：为什么使用官方 API 而不是固定 URL？ / Why use the API instead of a fixed URL?

中文：官方返回的下载地址可能是临时地址。构建时重新请求
API，可以避免依赖过期的临时 CDN 链接。\
English: The official download URL may be temporary. Requesting the API
during a build avoids relying on expired CDN links.

### Q5：为什么同时维护 GitHub 和 AUR？ / Why maintain both GitHub and AUR?

中文：GitHub 保存源码、文档和开发历史；AUR 为 Arch 用户提供可由 AUR
helper 获取的构建配方。两者职责不同。\
English: GitHub hosts source files, documentation, and development
history. The AUR distributes the build recipe to Arch users through AUR
helpers. They serve different purposes.

### Q6：项目会自动更新吗？ / Does the project update automatically?

中文：不会。下载脚本只在构建时获取安装包。维护者需要更新打包版本和校验值，用户再重新构建或通过
AUR 升级。\
English: No. The downloader fetches the installer only during a build.
The maintainer must update the package version and checksum before users
rebuild or upgrade through the AUR.

### Q7：可以在 CachyOS、EndeavourOS 或 Manjaro 使用吗？ / Does it work on CachyOS, EndeavourOS, or Manjaro?

中文：这些系统属于 Arch
系发行版，但实际兼容性取决于系统库、桌面环境和驱动。本项目的目标平台是
Arch 系 `x86_64`，不代表所有衍生版都已测试。\
English: These are Arch-based distributions, but compatibility depends
on libraries, desktop environments, and drivers. The target is
Arch-based `x86_64`; not every derivative has been tested.

### Q8：在哪里反馈问题？ / Where should I report issues?

中文：请在 GitHub 仓库的 Issues
页面提交问题，并提供必要日志。不要公开账号凭据、短信验证码、登录二维码、私钥或个人作品。\
English: Please use the GitHub repository's Issues page and include
relevant logs. Never publish account credentials, SMS codes, login QR
codes, private keys, or personal manuscripts.

------------------------------------------------------------------------

**维护者 / Maintainer:** `Ivseznayfews`\
**GitHub / Repository:**
`https://github.com/Ivseznayfews/authorwrite-bin`\
**软件包 / Package:** `authorwrite-bin`\
**上游软件 / Upstream:** Yuewen AuthorWrite

*最后更新 / Last updated: 2026-12-16*\
*文档修订 / Documentation revision: 1.0*
