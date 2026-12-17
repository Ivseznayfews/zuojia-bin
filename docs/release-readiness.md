# Pacman 仓库首次发布指南

**简体中文** · [English](release-readiness.en.md) · [返回安装文档](../README.md)

**首次上线验收通过** · 2026-12-17（北京时间）· [5.24.0-6](https://github.com/Ivseznayfews/zuojia-bin/releases/tag/authorwrite-5.24.0-6) · [发布提交 13adfa2](https://github.com/Ivseznayfews/zuojia-bin/commit/13adfa2933412d4fedae1a9f36a2014ffac14eb5)

- [试运行](https://github.com/Ivseznayfews/zuojia-bin/actions/runs/49858619304)跳过了签名。[正式运行](https://github.com/Ivseznayfews/zuojia-bin/actions/runs/49859141410)获人工批准后发布了 10 个文件。从公网下载后，按签名密钥生成时留存的完整指纹核验了公钥、三份签名和数据库中的包签名。安装器与审核的构建产物逐字节一致。
- 在独立的 Pacman 根目录和密钥环中，使用原来已安装的 `5.24.0-5` 文件和依赖记录副本，从 GitHub 的 [Latest](https://github.com/Ivseznayfews/zuojia-bin/releases/latest) 执行 `-Syu` 升至 `5.24.0-6`。再次升级无变更。卸载后重新安装成功，完整性检查为 18 个条目、0 个改动。断网桌面测试通过。
- [定时检查](https://github.com/Ivseznayfews/zuojia-bin/actions/runs/49931641004)确认官网为 `5.24.0`，配方和公开仓库均为 `5.24.0-6`，未重复创建 PR。真实的下一次上游版本变更仍需在发生后核实。

[首次上线前](#首次上线前) · [版本流转](#版本流转) · [公开下载复验](#公开下载复验) · [回退与故障处理](#回退与故障处理) · [本地验证记录](#本地验证记录)

## 首次上线前

### 1. 审查变更并保持发布关闭

- [ ] 确认分发包不含阅文客户端。原 DEB 的许可标为 unknown。审核官网下载来源、SHA-256、启动器、签名工作流和 PR 构建结果。客户端只能从阅文官网下载，或由用户提供匹配的本地 DEB。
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
| 客户端 | Pacman 验证仓库数据库和安装器。每个版本首次启动时，安装器以普通用户身份下载官方 DEB，并核对签名包中指定的 SHA-256。 | 确认完整系统升级。需要离线使用时可提前运行 `authorwrite-prepare`。 |

在项目根目录运行以下只读检查。`updated=false` 仅说明官网版本没有高于当前配方。监测脚本还会读取公开数据库并检查资产的可用性，客户端负责验签和建立信任。

```bash
bash scripts/check-upstream.sh
bash scripts/check-repository.sh "$(bash download.sh --latest)"
```

高负载时计划任务可能延迟，公开仓库长期无活动时也可能停用。超过预期时间没有新记录，请检查 [Actions](https://github.com/Ivseznayfews/zuojia-bin/actions) 和 [GitHub 的计划任务规则](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)。

## 公开下载复验

每个版本使用 `authorwrite-<pkgver>-<pkgrel>` Tag。以 `5.24.0-6` 为例，以下 10 个普通文件组成仓库。两份数据库的字节必须相同，各自带有独立签名。`SHA256SUMS` 覆盖其余九个文件。

```text
authorwrite.db
authorwrite.db.sig
authorwrite.db.tar.zst
authorwrite.db.tar.zst.sig
authorwrite-bin-5.24.0-6-x86_64.pkg.tar.zst
authorwrite-bin-5.24.0-6-x86_64.pkg.tar.zst.sig
authorwrite-repo-key.asc
authorwrite-repo-key.fingerprint
SHA256SUMS
RELEASE-NOTES.md
```

在仓库根目录运行以下命令，确保本地已有经审核的发布 Tag，且 `.SRCINFO` 对应 Latest。输入独立确认的完整主密钥指纹。脚本临时下载一整套资产，核对包、数据库、签名、摘要和发布提交，不修改系统密钥环或数据库。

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
  sha="$(git rev-parse --verify "refs/tags/authorwrite-$version^{commit}")"
  git diff --exit-code "$sha" -- .SRCINFO
  grep -Fx -- "- [Source commit $sha](https://github.com/Ivseznayfews/zuojia-bin/commit/$sha)" \
    "$dir/RELEASE-NOTES.md"
)
```

## 回退与故障处理

- **官网检测失败**时保留现有版本，查看 API、下载域名、DEB 文件名与控制信息。不要跳过摘要、版本或签名检查。同一版本的二进制若被替换，先调查来源和差异。
- **草稿阶段失败**时检查草稿 ID 和错误记录。程序会拒绝同名重发，也不会覆盖已有分支或 Release。人工确认后处理遗留草稿，再从可信提交重新构建。
- **公开后复验失败**时立即检查 Latest 和客户端实际下载内容。先暂停发布并通告影响，避免重试覆盖。保留上一稳定版及签名，确认可用后才考虑经授权将其恢复为 Latest。
- **客户端已装入问题版本**时，`pacman -Syu` 不会自动降级。优先发布更高版本的修复。确需临时降级时，先备份未同步作品，从已核实的上一稳定 Tag 取得完整资产，在单独目录以 `scripts/verify-release.sh` 和独立指纹复核。确认旧包依赖和数据格式兼容、原密钥仍可信，再从该目录执行下方操作。后续留意修复版本，避免重新升级到故障版本。 回退后还需要对应版本的客户端，请先确认用户目录中仍有该版本，或已保存可验证的旧版 DEB。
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

2026-12-17 · `authorwrite-bin 5.24.0-6` · x86_64。当前包只包含安装器、启动入口、图标和版本校验信息。下列测试使用临时目录、一次性签名密钥和独立 Pacman 根目录。线上结果见 [Actions](https://github.com/Ivseznayfews/zuojia-bin/actions)。

| 检查项 | 实测结果 |
|---|---|
| 官网下载 | 阅文接口返回 `5.24.0`，官方 DEB 的 SHA-256 为 `b4affcd66059f6aa84a47d6791ecfa6b6bcb60167047a4cf83879a98867cdad8`。安装器解出的 95 个程序文件与原包逐一一致，再次准备可离线完成。 |
| 版本流转 | 临时将配方改为 `5.23.0`，真实检测 `5.24.0`，生成 `.SRCINFO` 并构建 `5.24.0-1`。再次查询返回 `updated=false`。没有推送模拟版本。 |
| 产物 | `makepkg --printsrcinfo` 与仓库文件一致。验包脚本拒绝了 22 个异常输入，包括下载器和版本摘要被替换、夹带上游程序、意外链接、钩子和元数据变化。 |
| 安装器 | 离线测试覆盖并发启动、下载损坏、异常路径、符号链接、权限、本地 DEB 和保留旧版的升级。 |
| 签名和发布 | 使用一次性 Ed25519 密钥，安装器和两份数据库验签通过。数据库字节相同。实际运行 `pacman -Si`，拒绝错误数据库签名。13 个模拟发布场景包括缺少审批、过期提交、上传中断和摘要不符。 |
| Pacman | 使用独立根目录、CachyOS 已安装依赖记录副本、临时密钥环和本地软件源。Pacman 7.1 通过 `-Syu` 从 `5.24.0-5` 完整包升到 `-6` 安装器。重复升级无变更，卸载和全新安装成功。`-6` 两次 `-Qkk` 均为 18 个条目、0 个改动。 |
| 桌面 | 断网 Xvfb 环境下执行 `gtk-launch authorwrite`，显示 1296 × 810 的「作家助手」窗口，保留四个兼容参数。桌面入口仍使用 `--no-sandbox`。未验证登录、作品同步和真实输入法。 |

使用新构建的未签名产物执行[仓库测试](../tests/test-repository.sh)。完整安装交易、桌面启动和公开复验需要另外执行。复验发布说明时应检出实际发布提交，后续文档提交的 SHA 可以不同。
