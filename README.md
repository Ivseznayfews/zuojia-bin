# 作家助手 · Arch Linux

**简体中文** · [English](README.en.md)

`authorwrite-bin` 将[阅文作家助手](https://zuojia.write.qq.com/)的官方 Linux 版 DEB 打包为 Arch Linux 软件包。项目由社区维护，保留原有桌面图标，并提供适配 X11、XWayland 和 Fcitx 的兼容启动器。

> [!IMPORTANT]
> **现在请用[本地构建](#本地构建)安装。** 自建 Pacman 仓库尚未完成首次正式签名发布。请等维护者公布完整公钥指纹并确认仓库可用后，再修改 `/etc/pacman.conf`。过早添加仓库可能导致整个系统的更新同步失败。

[本地构建](#本地构建) · [仓库安装](#仓库安装) · [日常更新](#日常更新) · [启动与输入法](#启动与输入法) · [故障排查](#故障排查) · [维护与发布](#维护与发布)

| 项目 | 说明 |
|---|---|
| 支持平台 | Arch Linux `x86_64`。衍生发行版的系统库和显卡驱动可能影响兼容性。 |
| 当前配方 | [`.SRCINFO`](.SRCINFO) 中的 `pkgver` 和 `pkgrel`。2026-12-16 验证版本为 `5.24.0-5`。 |
| 包名与安装位置 | `authorwrite-bin` 安装到 `/opt/作家助手`，提供 `authorwrite`，与已安装的同名 `authorwrite` 包冲突。 |
| 分发方式 | 当前可从 GitHub 构建。正式仓库上线后可通过 Pacman 安装和升级，无需 AUR 助手。 |

> [!CAUTION]
> 从桌面菜单启动时默认使用 `authorwrite-compat`。它传入 `--no-sandbox`，会关闭 Chromium 沙箱并降低进程隔离能力。请使用普通用户运行，并在安装前确认可以接受这一风险。

## 本地构建

适合首次签名发布前使用。确保能访问阅文的下载接口和 CDN，在普通用户的终端里准备依赖并取得源码。

```bash
sudo pacman -Syu --needed git base-devel curl jq binutils libarchive
git clone https://github.com/Ivseznayfews/zuojia-bin.git
cd zuojia-bin
```

先审阅 [`PKGBUILD`](PKGBUILD) 和 [`download.sh`](download.sh)。`makepkg` 会执行配方，下载并校验官方 DEB，安装缺少的依赖，最后调用 Pacman 安装生成的包。请勿使用 `sudo makepkg`。

```bash
makepkg -si
pacman -Q authorwrite-bin
```

如果你已在本机生成可信的软件包，可在包所在目录用 `sudo pacman -U ./实际文件名` 安装。Actions 上传的未签名构建产物仅供审查，请勿将它当作正式仓库。

## 仓库安装

**正式上线后只需配置一次。** 如果已经从本地安装了 `authorwrite-bin`，无需先卸载。启用仓库后，Pacman 会在仓库版本更高时提示升级。

### 1. 核验公钥

先从经过身份认证的维护者联系方式或其他独立可信渠道获取 **OpenPGP 主密钥完整指纹**。同一下载页的 `.fingerprint`、校验和与公钥只能相互对照。没有独立指纹、密钥过期或已被撤销时，请停止操作。

确认系统时钟准确、Pacman 密钥环已初始化。用 Bash 执行以下命令，查看密钥信息后输入独立核实的指纹。可以包含空格。脚本仅导入匹配的公钥，`--lsign-key` 会在整个本机 Pacman 密钥环中信任该签名者。

```bash
(
  set -euo pipefail
  keydir="$(mktemp -d)"
  trap 'rm -rf -- "$keydir"' EXIT
  export GNUPGHOME="$keydir"
  base=https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download
  curl -qfsSL --proto '=https' "$base/authorwrite-repo-key.asc" -o "$keydir/repo.asc"
  gpg --batch --show-keys --with-fingerprint "$keydir/repo.asc"
  read -r -p '独立核实的完整主密钥指纹 > ' expected
  expected="${expected//[[:space:]]/}"
  expected="${expected^^}"
  [[ "$expected" =~ ^([A-F0-9]{40}|[A-F0-9]{64})$ ]] || exit 1
  actual="$(gpg --batch --with-colons --show-keys "$keydir/repo.asc" |
    awk -F: '$1=="pub" {primary=1} $1=="fpr" && primary {print $10; primary=0}')"
  [[ "$actual" == "$expected" ]] || { echo '指纹不匹配' >&2; exit 1; }
  gpg --batch --no-autostart --import "$keydir/repo.asc"
  gpg --batch --armor --export "$expected" > "$keydir/verified.asc"
  sudo pacman-key --add "$keydir/verified.asc"
  sudo pacman-key --finger "$expected"
  sudo pacman-key --lsign-key "$expected"
)
```

### 2. 配置软件源

上一步成功后，运行 `sudoedit /etc/pacman.conf`。在已启用的官方仓库**之后**添加以下段落，只添加一次。

```ini
[authorwrite]
SigLevel = Required
Server = https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download
```

`SigLevel = Required` 要求数据库和软件包都具有有效签名。保留默认的 `TrustedOnly` 策略，用 `pacman-conf -r authorwrite SigLevel` 核对实际配置。详见 [pacman.conf(5)](https://man.archlinux.org/man/pacman.conf.5.en) 和 [pacman-key(8)](https://man.archlinux.org/man/pacman-key.8.en)。

### 3. 同步、查询并安装

按顺序执行。先完整更新系统，再确认查询结果中的仓库为 `authorwrite`、架构为 `x86_64` 且验证方式含签名。任一步失败都请先[排查原因](#故障排查)。

```bash
sudo pacman -Syu
pacman -Si authorwrite/authorwrite-bin
sudo pacman -S authorwrite-bin
pacman -Qi authorwrite-bin
```

## 日常更新

**已启用仓库**时，日常更新只需要一条命令。

```bash
sudo pacman -Syu
```

服务器定时检查阅文官网。审核和签名完成后，新版才会出现在仓库数据库中。客户端在执行系统升级时检查数据库并提示确认，不会在后台静默安装。请避免运行 `pacman -Sy` 后单独安装软件造成[部分升级](https://wiki.archlinux.org/title/System_maintenance#Partial_upgrades_are_unsupported)。

**仍使用本地构建**时，在没有本地改动的源码目录中执行 `git pull --ff-only`，检查配方与下载器变更后再运行 `makepkg -si`。只想了解官网、仓库和已安装版本时，可以分别查询。

```bash
bash download.sh --latest
pacman -Si authorwrite/authorwrite-bin
pacman -Q authorwrite-bin
```

第一条在项目根目录执行，只查官网，不下载 DEB。第二条读取已同步的本地仓库数据库，需要先配置仓库。第三条显示已安装版本，包括 Arch 包的修订号。

## 启动与输入法

| 入口 | 行为 |
|---|---|
| 桌面菜单「作家助手」 | 执行 `/usr/bin/authorwrite-compat %U` |
| `authorwrite-compat` | 使用兼容参数启动，适合在终端查看桌面启动错误 |
| `authorwrite` | 通过软链接直接启动 `/opt/作家助手/authorwrite` |

兼容启动器设置 `GTK_IM_MODULE=fcitx`、`XMODIFIERS=@im=fcitx`，并传入 `--ozone-platform=x11`、`--disable-gpu`、`--disable-dev-shm-usage` 和 `--no-sandbox`。Wayland 会话需要可用的 XWayland。`chrome-sandbox` 的 `0755` 文件权限不能证明沙箱已启用。

本地隔离测试覆盖了首次安装、签名升级、回退和桌面窗口显示。账号登录、作品同步、真实中文输入以及所有衍生发行版的兼容性仍需单独验证。

## 故障排查

| 现象 | 先检查什么 |
|---|---|
| `authorwrite.db` 返回 404 | 确认[最新正式发布](https://github.com/Ivseznayfews/zuojia-bin/releases/latest)已提供数据库及签名。若过早添加了尚未上线的仓库，移除这段配置后再做完整系统升级。 |
| 官网有新版，Pacman 没有 | 比较官网、[更新 PR](https://github.com/Ivseznayfews/zuojia-bin/pulls)和[发布任务](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/publish-pacman-repo.yml)。还在审核或签名时，旧版仍是仓库可用版本。 |
| 密钥未知、未受信或签名失败 | 检查时钟、完整主密钥指纹、密钥有效期、仓库地址和签名文件。不要降低验签要求或盲目信任新密钥。 |
| 下载 403、版本或 SHA-256 不匹配 | 重试以取得新地址。核对 `bash download.sh --latest`、`PKGBUILD` 和 `makepkg --verifysource`。上游可能已替换安装包，请勿直接跳过校验。 |
| 点击图标没有窗口 | 在终端运行 `authorwrite-compat`，查看 `journalctl --user -b`。Plasma 6 菜单未刷新时可运行 `kbuildsycoca6 --noincremental`。 |
| 中文输入异常 | 用 `pgrep -a fcitx5` 检查进程，核对输入法环境变量以及 X11 或 XWayland 会话。 |

已核验公钥并建立信任后，可在临时目录中单独验证数据库签名。以下操作不会替换系统数据库。

```bash
(
  set -euo pipefail
  checkdir="$(mktemp -d)"
  trap 'rm -rf -- "$checkdir"' EXIT
  cd "$checkdir"
  base=https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download
  for file in authorwrite.db authorwrite.db.sig; do
    curl -qfsSL --proto '=https' "$base/$file" -o "$file"
  done
  pacman-key --verify authorwrite.db.sig authorwrite.db
)
```

## 卸载

先备份尚未同步的作品，并检查 Pacman 列出的待移除依赖。

```bash
sudo pacman -Rns authorwrite-bin
```

卸载不会移除仓库配置或撤销密钥信任。若以后不再使用此仓库，另行从 `/etc/pacman.conf` 移除 `[authorwrite]` 段，并确认密钥用途后再处理本地信任。

## 维护与发布

### 从官网更新到 Pacman

1. [官网监测](.github/workflows/upstream-check.yml)计划在每小时第 17 分钟运行。它比较阅文 Linux 版、`main` 配方和公开数据库版本。检测到新版时，先验证 DEB、计算 SHA-256、重置 `pkgrel=1`、生成 `.SRCINFO` 并在 Arch 环境构建。独立任务推送更新分支并创建 PR，已存在的同版本 PR 包括已关闭的 PR 都会阻止重复创建。
2. 维护者审查来源、配方和[构建测试](.github/workflows/package-build-test.yml)，手动合并。`main` 上的 `PKGBUILD` 或 `.SRCINFO` 变更触发[发布工作流](.github/workflows/publish-pacman-repo.yml)，重新构建未签名包。
3. 启用发布且通过人工审批后，独立任务在断网环境签名。发布脚本检查草稿中全部 10 个文件的名称、大小、上传状态和摘要，再设为 Latest 并逐项回读。

首次启用请按[发布检查清单](docs/release-readiness.md#首次上线前)执行。先保持 `ENABLE_PACMAN_REPO` 关闭并运行 `publish=false`，确认受保护环境、审核人和独立指纹渠道就绪后再启用正式签名。已发布的 Tag 不覆盖。上游版本相同但安装内容有变时递增 `pkgrel`。

### 构建与信任边界

- `download.sh` 从阅文接口申请短时 HTTPS 地址，校验 `author-appapkcdn.yuewen.com`、文件名、版本与架构。请求中的 MD5 属于接口协议。`makepkg` 根据配方核对源文件 SHA-256，解包 `data.tar.xz`，不运行 Debian 安装脚本。
- 发布工作流的构建任务仅有 `contents: read`，无法访问签名密钥。独立签名任务按当前运行的 Artifact ID 取回软件包与清单，[复核](scripts/verify-package.py)提交、运行编号、尝试次数、摘要、元数据、启动器与入口。意外的 `.INSTALL`、钩子和异常路径会阻止签名。
- 签名任务使用 `actions: read` 核实审批、`contents: write` 发布。`repo-add --include-sigs` 将包签名嵌入数据库，数据库和包另有独立签名。签名能验证来源与完整性，闭源程序本身的行为仍需独立评估。

<details>
<summary>本地构建检查与一次性密钥测试</summary>

在干净的 Arch 环境中使用普通用户，确保未设置任何 `REPO_SIGNING_*` 变量。除构建依赖外，检查使用 Python 3.14 或更高版本、GNU tar、Zstandard、GnuPG、ShellCheck、actionlint 和 `pacman` 提供的 `repo-add`。修改配方后先执行 `makepkg --printsrcinfo > .SRCINFO`。

```bash
(
  set -euo pipefail
  actionlint .github/workflows/*.yml
  shellcheck download.sh scripts/*.sh tests/*.sh
  for f in PKGBUILD download.sh scripts/*.sh tests/*.sh; do bash -n "$f"; done
  git diff --check
  makepkg --printsrcinfo | diff -u .SRCINFO -
  bash scripts/build-package.sh
  python3 -I scripts/verify-package.py build-artifact
  pacman -Qip build-artifact/authorwrite-bin-*-x86_64.pkg.tar.zst
  pacman -Qlp build-artifact/authorwrite-bin-*-x86_64.pkg.tar.zst
)
```

`build-artifact/` 需为新目录。它只包含一个未签名包和 `manifest.json`。在独立的 Arch 测试环境检出相同提交，传入构建产物，运行 `bash tests/test-repository.sh build-artifact`。测试使用一次性密钥、隔离的 Pacman 数据库和模拟 API。请勿提供正式凭据。

</details>

## 项目与反馈

[维护者 Ivseznayfews](https://github.com/Ivseznayfews) · [源代码](https://github.com/Ivseznayfews/zuojia-bin) · [问题反馈](https://github.com/Ivseznayfews/zuojia-bin/issues) · [发布记录](https://github.com/Ivseznayfews/zuojia-bin/releases) · [验证与回退](docs/release-readiness.md)

反馈时请附发行版、桌面环境、会话类型、包版本和脱敏后的复现日志。请勿公开账号、令牌、登录二维码、临时下载地址或作品内容。

本项目为非官方打包项目，与阅文、腾讯及作家助手团队无隶属关系。应用程序和商标归各自权利人所有。使用与分发前请核对上游许可和服务条款。
