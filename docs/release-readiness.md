# Pacman 仓库首次发布指南

**简体中文** · [English](release-readiness.en.md) · [返回安装文档](../README.md)

**发布状态** · 本地演练已通过，首次正式发布尚待验收。2026-12-16 匿名访问[客户端数据库](https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download/authorwrite.db)返回 HTTP 404。请勿提前将仓库添加到日常系统。

[首次上线前](#首次上线前) · [版本流转](#版本流转) · [公开下载复验](#公开下载复验) · [回退与故障处理](#回退与故障处理) · [本地验证记录](#本地验证记录)

## 首次上线前

### 1. 审查变更并保持发布关闭

- [ ] 确认上游二进制的再分发条件。配方目前标为 `LicenseRef-Unknown`。检查下载来源、配方、启动器、签名脚本、工作流和 PR 构建结果。
- [ ] 保持[仓库变量](https://github.com/Ivseznayfews/zuojia-bin/settings/variables/actions) `ENABLE_PACMAN_REPO` 未设置或为 `false`。保护默认分支 `main`，按团队人数配置代码审查。通过审核后由维护者合并。
- [ ] 在 [Settings → Actions → General](https://github.com/Ivseznayfews/zuojia-bin/settings/actions) 的 **Workflow permissions** 下允许 **Allow GitHub Actions to create and approve pull requests**。保持默认令牌权限只读。项目只使用创建 PR 的能力，不自动批准或合并。若机器人 PR 出现 **Approve workflows to run**，先审查其内容再允许检查运行。

参考 [Actions 权限](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository)和[工作流触发规则](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow)。

### 2. 在 main 上试运行

发布工作流进入默认分支后，才能通过 [Run workflow](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow) 手动触发。试运行不需要正式密钥。

| 工作流 | 验收要点 |
|---|---|
| [AuthorWrite Upstream Monitor](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/upstream-check.yml) | 核对官网、主分支配方和客户端仓库状态。发现新版时会尝试创建 PR。 |
| [AuthorWrite Package Build Test](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/package-build-test.yml) | 构建与独立仓库测试都成功。测试密钥只在临时环境内使用。 |
| [AuthorWrite Pacman Repository Publish](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/publish-pacman-repo.yml) | 选 `main`，保持 `publish=false`。检查 `authorwrite-unsigned-<run_id>-<run_attempt>` 中的未签名包和 `manifest.json`。签名任务应跳过，且无新 Release。 |

### 3. 配置审核和签名

在 [Settings → Environments](https://github.com/Ivseznayfews/zuojia-bin/settings/environments) 创建 `authorwrite-release`，设置 **Required reviewers**，限制只有 `main` 可部署。确保实际有审核人可以批准运行，再按团队情况配置禁止自审及禁止管理员绕过。不要通过取消审批来解决审核人不足的问题。

仅在此环境的 **Environment secrets** 中配置以下值。使用专用密钥，并安全备份私钥和撤销材料。请勿在 Git、聊天、日志、PR 或普通仓库 Secrets 中存放这些签名凭据。

| 名称 | 值 |
|---|---|
| `REPO_SIGNING_KEY` | 受密码保护的 ASCII 装甲格式 OpenPGP 私钥 |
| `REPO_SIGNING_PASSPHRASE` | 单行私钥密码 |
| `REPO_SIGNING_FINGERPRINT` | 对应主密钥的完整指纹，不接受短 Key ID |

环境审批通过后，签名任务在读取密钥前使用 `actions: read` 核对[环境规则](https://docs.github.com/en/rest/deployments/environments#get-an-environment)和[本次审批记录](https://docs.github.com/en/rest/actions/workflow-runs#get-the-review-history-for-a-workflow-run)。`contents: write` 仅用于发布任务的仓库写入。详见[部署环境配置](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)。

### 4. 首次正式发布

- [ ] 经维护者授权、确认同名 Tag 和草稿不存在后，在仓库变量中设置 `ENABLE_PACMAN_REPO=true`。开关开启后，后续合并的配方变更也会请求审批。
- [ ] 在 `main` 手动运行发布工作流，选择 `publish=true`。复查**本次新构建**的源码提交、运行 ID、尝试次数、`.SRCINFO` 摘要、包摘要和内容，再批准环境部署。重试时重新运行全部任务。
- [ ] 核对[草稿资产](https://docs.github.com/en/rest/releases/assets#upload-a-release-asset)与 [Latest](https://github.com/Ivseznayfews/zuojia-bin/releases/latest)。通过独立可信渠道公布完整主密钥指纹，完成[公开下载复验](#公开下载复验)，在新的 Arch 客户端按[仓库安装](../README.md#仓库安装)实测。下一次受控发布时再验 `sudo pacman -Syu`。
- [ ] 公开复验成功后同步更新两种语言的启用状态。保留上一稳定版本及签名。

## 版本流转

| 阶段 | 自动执行 | 人工确认 |
|---|---|---|
| [监测](../.github/workflows/upstream-check.yml) | 计划每小时第 17 分钟查询阅文 Linux amd64 DEB，比较官网、`main` 配方和公开数据库。新版本先下载、校验、重置 `pkgrel=1`、生成 `.SRCINFO` 并构建。 | 若接口版本倒退、格式变化或校验不符，先查明原因。 |
| 更新 PR | 构建任务只有读权限。单独的写入任务按本次 Artifact ID 取回配方与元数据，推送版本分支并提出 PR。同版的已关闭 PR 也会阻止重复创建。 | 核对 DEB 来源、SHA-256、包内容和代码差异，审核后手动合并。 |
| [签名发布](../.github/workflows/publish-pacman-repo.yml) | 合并修改 `PKGBUILD` 或 `.SRCINFO` 后重新构建。开关开启且获批后，独立任务验证当前提交和本次产物，断网签名，检查草稿并设为 Latest。 | 审批人复核当前运行的未签名产物。授权只适用于经过审核的运行。 |
| 客户端 | Pacman 同步 `authorwrite.db`，验证数据库与包签名，比较本地版本并提示升级。 | 在完整系统升级时确认交易。客户端不直接下载官网 DEB，也不安装后台更新服务。 |

在项目根目录运行以下只读检查。`updated=false` 仅说明官网版本没有高于当前配方。监测脚本还会读取公开数据库并检查资产的可用性，客户端负责验签和建立信任。

```bash
bash scripts/check-upstream.sh
bash scripts/check-repository.sh "$(bash download.sh --latest)"
```

高负载时计划任务可能延迟，公开仓库长期无活动时也可能停用。超过预期时间没有新记录，请检查 [Actions](https://github.com/Ivseznayfews/zuojia-bin/actions) 和 [GitHub 的计划任务规则](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)。

## 公开下载复验

每个版本使用 `authorwrite-<pkgver>-<pkgrel>` Tag。以 `5.24.0-5` 为例，以下 10 个普通文件组成仓库。两份数据库的字节必须相同，各自带有独立签名。`SHA256SUMS` 覆盖其余九个文件。

```text
authorwrite.db
authorwrite.db.sig
authorwrite.db.tar.zst
authorwrite.db.tar.zst.sig
authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst
authorwrite-bin-5.24.0-5-x86_64.pkg.tar.zst.sig
authorwrite-repo-key.asc
authorwrite-repo-key.fingerprint
SHA256SUMS
RELEASE-NOTES.md
```

在已审核的发布提交根目录中运行以下命令。输入独立确认的完整主密钥指纹。它会临时下载一整套资产，核对包、数据库、签名、摘要和源码提交，不修改系统密钥环或数据库。若 Latest 已切换，请先核对当前检出的提交。

```bash
(
  set -euo pipefail
  read -r -p '独立核实的完整主密钥指纹 > ' expected
  expected="${expected//[[:space:]]/}"
  expected="${expected^^}"
  [[ "$expected" =~ ^([A-F0-9]{40}|[A-F0-9]{64})$ ]] || exit 1
  version="$(awk '$1=="pkgver" {print $3}' .SRCINFO)-$(awk '$1=="pkgrel" {print $3}' .SRCINFO)"
  [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+-[1-9][0-9]*$ ]] || exit 1
  package="authorwrite-bin-$version-x86_64.pkg.tar.zst"
  dir="$(mktemp -d)"
  trap 'rm -rf -- "$dir"' EXIT
  base=https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download
  for name in authorwrite.db authorwrite.db.sig authorwrite.db.tar.zst authorwrite.db.tar.zst.sig \
    "$package" "$package.sig" authorwrite-repo-key.asc authorwrite-repo-key.fingerprint \
    SHA256SUMS RELEASE-NOTES.md; do
    curl -qfsSL --proto '=https' --connect-timeout 15 --max-time 900 "$base/$name" -o "$dir/$name"
  done
  bash scripts/verify-release.sh "$dir" "$expected"
  sha="$(git rev-parse HEAD)"
  grep -Fx -- "- [Source commit $sha](https://github.com/Ivseznayfews/zuojia-bin/commit/$sha)" \
    "$dir/RELEASE-NOTES.md"
)
```

## 回退与故障处理

- **官网检测失败**时保留现有版本，查看 API、下载域名、DEB 文件名与控制信息。不要跳过摘要、版本或签名检查。同一版本的二进制若被替换，先调查来源和差异。
- **草稿阶段失败**时检查草稿 ID 和错误记录。程序会拒绝同名重发，也不会覆盖已有分支或 Release。人工确认后处理遗留草稿，再从可信提交重新构建。
- **公开后复验失败**时立即检查 Latest 和客户端实际下载内容。先暂停发布并通告影响，避免重试覆盖。保留上一稳定版及签名，确认可用后才考虑经授权将其恢复为 Latest。
- **客户端已装入问题版本**时，`pacman -Syu` 不会自动降级。优先发布更高版本的修复。确需临时降级时，先备份未同步作品，从已核实的上一稳定 Tag 取得完整资产，在单独目录以 `scripts/verify-release.sh` 和独立指纹复核。确认旧包依赖和数据格式兼容、原密钥仍可信，再从该目录执行下方操作。后续留意修复版本，避免重新升级到故障版本。
- **签名密钥可能泄露**时停止发布和安装，处理密钥吊销、权限审计和换钥。重新独立验证新指纹。旧签名不能解除泄露风险。

```bash
(
  set -euo pipefail
  shopt -s nullglob
  packages=(authorwrite-bin-*-x86_64.pkg.tar.zst)
  (( ${#packages[@]} == 1 )) || exit 1
  pkg="${packages[0]}"
  pacman-key --verify "$pkg.sig" "$pkg"
  sudo pacman -U "./$pkg"
)
```

## 本地验证记录

2026-12-16 · `authorwrite-bin 5.24.0-5` · Arch Linux x86_64。此处记录基于 `670344c` 工作区的本地演练，使用一次性密钥和本地 HTTPS 服务。线上 CI 状态以对应 PR 的检查记录为准。

| 层次 | 实测结果 | 范围 |
|---|---|---|
| 官方 API 与下载 | 返回 `5.24.0`。实际 DEB 的 SHA-256 为 `b4affcd66059f6aa84a47d6791ecfa6b6bcb60167047a4cf83879a98867cdad8`，与配方一致。 | 使用真实阅文 API 和 CDN，未保存临时签名链接。 |
| 新版检测 | 临时将配方设为 `5.23.0`，真实检测、重新下载、校验 DEB 控制信息、生成元数据并构建 `5.24.0-1`。再次查询返回 `updated=false`。 | 仅旧配方是模拟输入。未出现真实的新一版上游发布。 |
| 无密钥构建 | `makepkg --printsrcinfo` 与 `.SRCINFO` 一致，`makepkg --verifysource` 成功。Arch 与 CachyOS 均构建成功。 | 与工作区原有 `5.24.0-5` 对比，161 个安装条目的路径、类型、属主、模式、链接目标和内容均相同，维持 `pkgrel=5`。 |
| 产物与签名 | 拒绝错误运行、提交、摘要、包元数据、安装脚本、钩子、启动器或入口。一次性 Ed25519 密钥签包和两份数据库，三份签名通过，两个数据库字节相同，`PGPSIG` 与包签名相符。 | `pacman -Qo /usr/bin/repo-add` 确认提供者为 [pacman](https://archlinux.org/packages/core/x86_64/pacman/files/)。实际使用 `repo-add --include-sigs`。 |
| 更新分支与 PR | 10 个模拟场景覆盖新建、重复、已关闭、主分支变化、查询失败、同内容恢复、冲突和无效产物。 | 通过模拟 Git 和 GitHub 命令验证 PR 处理逻辑。 |
| Release | 10 个普通文件，`SHA256SUMS` 覆盖其余 9 个。13 个离线场景含审批缺失、过期提交、冲突、降级、上传中断、错误地址、摘要不符及成功。 | 另用真实 `gh` 和 `curl` 对接本地 HTTPS 模拟 API，按草稿 ID 上传、发布并回读全部资产。没有访问真实发布端点。 |
| Pacman | 隔离的 Arch x86_64、pacman 7.1、libalpm 16。按 README 建立测试信任，经过两次 HTTPS 重定向，查询、安装 `5.24.0-5`，切换测试仓库后用 `-Syu` 升至 `5.24.0-6`，再次升级无变更。两次 `-Qkk` 均为 161 个条目、0 个改动。 | `-6` 只用于升级测试。预装官方运行依赖，安装与更新没有跳过依赖或签名检查。错误指纹、未知或未受信密钥、缺失或错误的数据库签名、篡改的包均被拒绝。 |
| 恢复与卸载 | 从本地模拟 Latest 重新下载并核验全部 10 个文件和源码提交。按下方命令验签并用 `-U` 回退到 `-5`，再用 `-Syu` 升至 `-6`，最后 `-Rns` 卸载成功。 | 回退和重新升级后每次检查均为 161 个条目、0 个改动。仅测试同一上游版本的两个包装修订。 |
| 桌面入口 | 普通用户通过 `gtk-launch authorwrite` 启动，Xvfb 上确认可见的「作家助手」窗口和原有四个兼容参数。 | 未登录账号，未验证输入法、作品同步或全部桌面环境。`--no-sandbox` 的安全影响仍在。 |

可重复的[仓库测试](../tests/test-repository.sh)涵盖 17 个异常产物、构建与监测入口的签名变量限制、一次性签名、官网与仓库状态、真实 `pacman -Si` 查询与错误签名拒绝、模拟发布。完整系统安装、升级、回退和桌面启动另在临时 Arch 客户端执行。

本机无 Docker。Arch 测试采用独立根目录、用户和网络命名空间，构建工具和客户端依赖来自校验过的 Arch 包。单 UID 映射限制了初始化时部分系统服务的属主设置，构建环境还出现了与 `/dev/null` 有关的密钥环初始化和 info 索引钩子错误。打包时用 `fakeroot` 模拟属主变更，产物仍逐项核对 `root:root`。独立测试密钥环初始化、应用安装、升级及启动均成功。正式发布前仍需在正常的 Arch 测试机上复验。
