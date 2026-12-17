# 作家助手 · Arch Linux

**简体中文** · [English](README.en.md)

`authorwrite-bin` 让你用 `sudo pacman -Syu` 更新[阅文作家助手](https://zuojia.write.qq.com/)。Pacman 安装社区维护的启动器、版本号和校验值。每个新版首次打开时，启动器从阅文官网下载 Linux 客户端，验证 SHA-256 后再运行。之后可离线启动。

> [!IMPORTANT]
> **签名仓库已上线。** [首次发布 5.24.0-6](https://github.com/Ivseznayfews/zuojia-bin/releases/tag/authorwrite-5.24.0-6) 已通过公网安装和升级验证。首次接入前请通过独立渠道核实主密钥完整指纹，再按[仓库安装](#仓库安装)操作。无法核实指纹时可用[本地构建](#本地构建)。

[仓库安装](#仓库安装) · [日常更新](#日常更新) · [本地构建](#本地构建) · [启动与输入法](#启动与输入法) · [故障排查](#故障排查) · [维护与发布](#维护与发布)

| 项目 | 说明 |
|---|---|
| 支持平台 | Arch Linux `x86_64`。衍生发行版的系统库和显卡驱动可能影响兼容性。 |
| 版本 | 当前配方见 [`.SRCINFO`](.SRCINFO)。从 `5.24.0-6` 起，仓库只分发安装器和启动入口，客户端从阅文下载。 |
| 安装位置 | Pacman 管理 `/opt/作家助手` 下的安装器和系统入口。每个用户的客户端放在 `${XDG_DATA_HOME:-$HOME/.local/share}/authorwrite-bin/`。 |
| 网络和磁盘 | 首次使用每个新版本需联网。以 `5.24.0` 为例，下载约 265 MiB，解包后约 674 MiB。每个新版请预留至少 1 GiB。 |

> [!CAUTION]
> 从桌面菜单启动时默认使用 `authorwrite-compat`。它传入 `--no-sandbox`，会关闭 Chromium 沙箱并降低进程隔离能力。请使用普通用户运行，并在安装前确认可以接受这一风险。

## 仓库安装

**每台机器只需配置一次。** 已装 `authorwrite-bin` 的用户无需卸载。首次从完整包升级到 `5.24.0-6` 时，Pacman 会用安装器替换原系统级客户端，请在联网时完成首次启动。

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
  umask 022
  sudo pacman-key --add "$keydir/verified.asc"
  sudo pacman-key --finger "$expected"
  sudo pacman-key --lsign-key "$expected"
  curl -qfsSL --proto '=https' "$base/authorwrite.db" -o "$keydir/authorwrite.db"
  curl -qfsSL --proto '=https' "$base/authorwrite.db.sig" -o "$keydir/authorwrite.db.sig"
  pacman-key --verify "$keydir/authorwrite.db.sig" "$keydir/authorwrite.db"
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
sudo pacman -S --needed authorwrite/authorwrite-bin
pacman -Qi authorwrite-bin
```

从菜单打开「作家助手」。如需提前准备离线使用，先以**普通用户**运行 `authorwrite-prepare`。已有相同版本和摘要的客户端会直接复用。

## 日常更新

**已启用仓库**时，日常更新只需要一条命令。

```bash
sudo pacman -Syu
```

GitHub 计划每小时检查一次官网，实际时间可能延迟。可查看[最近的检查记录](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/upstream-check.yml)。维护者审核、合并并批准签名后，Pacman 才会收到新版。

升级后第一次打开时，启动器下载与签名包内摘要匹配的客户端。单独变更 `pkgrel` 且 DEB 内容相同时，无需重下。没有后台更新服务。请避免[不完整升级](https://wiki.archlinux.org/title/System_maintenance#Partial_upgrades_are_unsupported)。

**仍使用本地构建**时，在没有本地改动的源码目录中执行 `git pull --ff-only`，检查配方与下载器变更后再运行 `makepkg -si`。只想了解官网、仓库和已安装版本时，可以分别查询。

```bash
bash download.sh --latest
pacman -Si authorwrite/authorwrite-bin
pacman -Q authorwrite-bin
```

第一条在项目根目录执行，只查官网，不下载 DEB。第二条读取已同步的本地仓库数据库，需要先配置仓库。第三条显示已安装版本，包括 Arch 包的修订号。

## 本地构建

使用普通用户执行以下命令。确保能访问阅文 API 和下载站点。安装器提供 `authorwrite`，与同名的 `authorwrite` 软件包冲突。

```bash
sudo pacman -Syu --needed git base-devel curl jq libarchive python
git clone https://github.com/Ivseznayfews/zuojia-bin.git
cd zuojia-bin
```

先审阅 [`PKGBUILD`](PKGBUILD)、[`下载器`](download.sh) 和[安装器](authorwrite.py)。`makepkg` 会校验官方 DEB 并测试解包。只有本项目的启动文件和校验值进入生成的软件包。请勿使用 `sudo makepkg`。

```bash
makepkg -si
pacman -Q authorwrite-bin
```

本地已下载的 DEB 可以复用。运行 `authorwrite-prepare /实际路径/authorwrite_5.24.0_amd64.deb`，替换为当前版本的路径。若版本或摘要不匹配，安装器会停止。Actions 未签名产物仅供审查。

## 启动与输入法

| 入口 | 行为 |
|---|---|
| 桌面菜单「作家助手」 | 执行 `/usr/bin/authorwrite-compat %U` |
| `authorwrite-compat` | 使用兼容参数启动，适合在终端查看桌面启动错误 |
| `authorwrite` | 通过 `/opt/作家助手/authorwrite` 准备客户端并启动，不添加兼容参数 |
| `authorwrite-prepare [文件.deb]` | 只准备当前版本，不启动应用。省略文件时从官网下载 |

兼容启动器设置 `GTK_IM_MODULE=fcitx`、`XMODIFIERS=@im=fcitx`，并传入 `--ozone-platform=x11`、`--disable-gpu`、`--disable-dev-shm-usage` 和 `--no-sandbox`。Wayland 会话需要可用的 XWayland。`chrome-sandbox` 的 `0755` 文件权限不能证明沙箱已启用。

准备客户端、启动和使用均请用普通用户。安装器拒绝以 root 运行。隔离测试已验证官网下载、离线启动、签名升级和桌面窗口。账号登录、作品同步和真实中文输入仍需单独验证。

## 故障排查

| 现象 | 先检查什么 |
|---|---|
| `authorwrite.db` 返回 404 | 核对软件源地址及[最新正式发布](https://github.com/Ivseznayfews/zuojia-bin/releases/latest)中的数据库和签名。若软件源持续不可用，可暂时注释整个 `[authorwrite]` 段，再执行完整系统升级。恢复后再启用该段。 |
| 官网有新版，Pacman 没有 | 比较官网、[更新 PR](https://github.com/Ivseznayfews/zuojia-bin/pulls)和[发布任务](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/publish-pacman-repo.yml)。还在审核或签名时，旧版仍是仓库可用版本。 |
| 密钥未知、未受信或签名失败 | 检查时钟、完整主密钥指纹、密钥有效期、仓库地址和签名文件。不要降低验签要求或盲目信任新密钥。 |
| 下载失败或摘要不匹配 | 在终端运行 `authorwrite-prepare` 查看错误。官网可能已切换版本。先运行 `sudo pacman -Syu` 并检查审核进度，或提供与当前签名包匹配的本地 DEB。不要绕过校验。 |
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

卸载会保留作品、用户目录里的客户端副本、软件源配置和密钥信任。旧版客户端会保留以便回退。退出应用，确认无需回退并备份作品后，可手动清理 `${XDG_DATA_HOME:-$HOME/.local/share}/authorwrite-bin/` 中已确认不用的版本目录。若不再使用软件源，从 `/etc/pacman.conf` 移除 `[authorwrite]` 段，核对密钥用途后再处理信任。

## 维护与发布

### 从官网更新到 Pacman

1. [官网监测](.github/workflows/upstream-check.yml)计划在每小时第 17 分钟运行。它比较阅文 Linux 版、`main` 配方和公开数据库版本。检测到新版时，先验证 DEB、计算 SHA-256、重置 `pkgrel=1`、生成 `.SRCINFO` 并在 Arch 环境构建。独立任务推送更新分支并创建 PR，已存在的同版本 PR 包括已关闭的 PR 都会阻止重复创建。
2. 维护者审查来源、配方和[构建测试](.github/workflows/package-build-test.yml)，手动合并。`main` 上的 `PKGBUILD` 或 `.SRCINFO` 变更触发[发布工作流](.github/workflows/publish-pacman-repo.yml)，重新构建未签名包。
3. 启用发布且通过人工审批后，独立任务在断网环境签名。发布脚本检查草稿中全部 10 个文件的名称、大小、上传状态和摘要，再设为 Latest 并逐项回读。

查看[发布验收记录与检查清单](docs/release-readiness.md)。维护者可用 `publish=false` 单独测试构建。已发布的 Tag 不覆盖。上游版本相同但安装内容有变时递增 `pkgrel`。

### 构建与信任边界

- `download.sh` 只接受指定阅文 HTTPS 域名、文件名、版本与架构。MD5 用于 API 请求。`makepkg` 和用户端安装器各自核对 DEB 的 SHA-256。安装器仅解包 `opt/作家助手` 内的普通文件和目录，不执行 Debian 安装脚本。
- 构建任务仅有 `contents: read`，无法访问签名凭据。独立任务按 Artifact ID 获取本次包与清单，[核对](scripts/verify-package.py)提交、运行、尝试次数、元数据以及 `.SRCINFO` 中每个文件的 SHA-256。额外客户端文件、安装脚本或钩子都会阻止签名。
- 签名任务使用 `actions: read` 核实审批、`contents: write` 发布。`repo-add --include-sigs` 将包签名嵌入数据库，数据库和包另有独立签名。签名能验证来源与完整性，闭源程序本身的行为仍需独立评估。

<details>
<summary>本地构建检查与一次性密钥测试</summary>

在干净的 Arch 环境中使用普通用户，确保未设置任何 `REPO_SIGNING_*` 变量。除构建依赖外，检查使用 Python 3.14 或更高版本、GNU tar、Zstandard、GnuPG、ShellCheck、actionlint 和 `pacman` 提供的 `repo-add`。修改配方后先执行 `makepkg --printsrcinfo > .SRCINFO`。

```bash
(
  set -euo pipefail
  actionlint .github/workflows/*.yml
  shellcheck download.sh authorwrite-compat scripts/*.sh tests/*.sh
  for f in PKGBUILD download.sh authorwrite-compat scripts/*.sh tests/*.sh; do bash -n "$f"; done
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
