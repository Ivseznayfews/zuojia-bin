# AuthorWrite for Arch Linux

[简体中文](README.md) · **English**

`authorwrite-bin` repackages the official Linux DEB from [Yuewen AuthorWrite](https://zuojia.write.qq.com/) for Arch Linux. This community package keeps the desktop icon and adds a compatibility launcher for X11, XWayland and Fcitx.

> [!IMPORTANT]
> **[Build locally](#build-locally) for now.** The Pacman repository is awaiting its first signed public release. Wait for a working repository and an independently verifiable key fingerprint before editing `/etc/pacman.conf`. Adding an unavailable repository can interrupt system upgrades.

[Build locally](#build-locally) · [Repository installation](#repository-installation) · [Updates](#updates) · [Launch and input methods](#launch-and-input-methods) · [Troubleshooting](#troubleshooting) · [Maintenance](#maintenance-and-releases)

| Item | Details |
|---|---|
| Platform | Arch Linux `x86_64`. Compatibility on derivatives depends on system libraries and graphics drivers. |
| Recipe version | See `pkgver` and `pkgrel` in [`.SRCINFO`](.SRCINFO). The version tested on 2026-12-16 was `5.24.0-5`. |
| Package and path | `authorwrite-bin` installs to `/opt/作家助手`. It provides `authorwrite` and conflicts with a package named `authorwrite`. |
| Distribution | Local builds from GitHub are available now. Once the repository is live, Pacman can install and upgrade the package without an AUR helper. |

> [!CAUTION]
> The desktop menu uses `authorwrite-compat` by default. It passes `--no-sandbox`, disabling the Chromium sandbox and reducing process isolation. Run the app as an ordinary user and consider this risk before installing.

## Build locally

Use this method until the first signed release. Make sure you can reach Yuewen's download API and CDN. Prepare the dependencies and clone the project from a normal user session.

```bash
sudo pacman -Syu --needed git base-devel curl jq binutils libarchive
git clone https://github.com/Ivseznayfews/zuojia-bin.git
cd zuojia-bin
```

Review [`PKGBUILD`](PKGBUILD) and [`download.sh`](download.sh) first. `makepkg` executes the recipe, retrieves and checks the official DEB, resolves missing dependencies and invokes Pacman to install the package. Do not run `sudo makepkg`.

```bash
makepkg -si
pacman -Q authorwrite-bin
```

For a trusted local build, run `sudo pacman -U ./filename` in the package directory, using the actual filename. Unsigned Actions artifacts are for review only.

## Repository installation

**One-time setup after the repository goes live.** A locally installed `authorwrite-bin` can stay in place. Pacman will offer an upgrade when the repository has a higher version.

### 1. Verify the signing key

Obtain the **full OpenPGP primary key fingerprint** from the maintainer through an independently authenticated channel. The key, `.fingerprint` file and checksums share a download source. They cannot independently establish identity. Stop if you lack a trusted fingerprint or if the key is expired or revoked.

Check the clock and ensure the Pacman keyring is initialized. Run this block in Bash, inspect the displayed key and enter the fingerprint you verified independently. Spaces are allowed. The block imports only the matching public key. `--lsign-key` establishes local trust in the signer across the Pacman keyring.

```bash
(
  set -euo pipefail
  keydir="$(mktemp -d)"
  trap 'rm -rf -- "$keydir"' EXIT
  export GNUPGHOME="$keydir"
  base=https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download
  curl -qfsSL --proto '=https' "$base/authorwrite-repo-key.asc" -o "$keydir/repo.asc"
  gpg --batch --show-keys --with-fingerprint "$keydir/repo.asc"
  read -r -p 'Verified primary fingerprint > ' expected
  expected="${expected//[[:space:]]/}"
  expected="${expected^^}"
  [[ "$expected" =~ ^([A-F0-9]{40}|[A-F0-9]{64})$ ]] || exit 1
  actual="$(gpg --batch --with-colons --show-keys "$keydir/repo.asc" |
    awk -F: '$1=="pub" {primary=1} $1=="fpr" && primary {print $10; primary=0}')"
  [[ "$actual" == "$expected" ]] || { echo 'Fingerprint mismatch' >&2; exit 1; }
  gpg --batch --no-autostart --import "$keydir/repo.asc"
  gpg --batch --armor --export "$expected" > "$keydir/verified.asc"
  sudo pacman-key --add "$keydir/verified.asc"
  sudo pacman-key --finger "$expected"
  sudo pacman-key --lsign-key "$expected"
)
```

### 2. Configure the repository

After the key step succeeds, run `sudoedit /etc/pacman.conf`. Append this section once, **after** the enabled official repositories.

```ini
[authorwrite]
SigLevel = Required
Server = https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download
```

`SigLevel = Required` requires valid signatures for both the database and the package. Keep the default `TrustedOnly` policy. Use `pacman-conf -r authorwrite SigLevel` to inspect the effective settings. See [pacman.conf(5)](https://man.archlinux.org/man/pacman.conf.5.en) and [pacman-key(8)](https://man.archlinux.org/man/pacman-key.8.en).

### 3. Sync, inspect and install

Run these in order. After a full system upgrade, check the query output for repository `authorwrite`, architecture `x86_64` and signature validation. If a step fails, [troubleshoot](#troubleshooting) before continuing.

```bash
sudo pacman -Syu
pacman -Si authorwrite/authorwrite-bin
sudo pacman -S authorwrite-bin
pacman -Qi authorwrite-bin
```

## Updates

**With the repository configured**, use your normal system upgrade.

```bash
sudo pacman -Syu
```

The server periodically checks Yuewen for new versions. The repository database changes after review, signing and publication. Pacman checks the database during a system upgrade and asks you to confirm the transaction. The package runs no background updater. Avoid [partial upgrades](https://wiki.archlinux.org/title/System_maintenance#Partial_upgrades_are_unsupported) such as installing a package after a standalone `pacman -Sy`.

**For local builds**, run `git pull --ff-only` in a clean checkout. Review the updated recipe and downloader before running `makepkg -si` again. To compare the upstream, repository and installed versions, use these independent queries.

```bash
bash download.sh --latest
pacman -Si authorwrite/authorwrite-bin
pacman -Q authorwrite-bin
```

Run the first command in the project root to query Yuewen without downloading the DEB. The second reads the last synchronized database and needs a configured repository. The third shows the installed version including the Arch package revision.

## Launch and input methods

| Entry point | Behavior |
|---|---|
| Desktop menu item 作家助手 | Runs `/usr/bin/authorwrite-compat %U` |
| `authorwrite-compat` | Uses the compatibility options. Run it from a terminal to see desktop startup errors. |
| `authorwrite` | Starts `/opt/作家助手/authorwrite` directly through a symlink. |

The compatibility launcher sets `GTK_IM_MODULE=fcitx` and `XMODIFIERS=@im=fcitx`. It passes `--ozone-platform=x11`, `--disable-gpu`, `--disable-dev-shm-usage` and `--no-sandbox`. Wayland sessions need XWayland. Mode `0755` on `chrome-sandbox` does not establish that the sandbox is enabled.

An isolated local test covered first installation, signed upgrades, rollback and desktop window creation. Account login, document sync, real input methods and compatibility across derivatives remain unverified.

## Troubleshooting

| Symptom | What to check |
|---|---|
| `authorwrite.db` returns 404 | Check that the [latest release](https://github.com/Ivseznayfews/zuojia-bin/releases/latest) includes the database and signature. If you added the repository before launch, remove its section and rerun a full upgrade. |
| Yuewen lists a newer version | Compare the official version, [update PRs](https://github.com/Ivseznayfews/zuojia-bin/pulls) and [release runs](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/publish-pacman-repo.yml). Pacman offers the previous version while review or signing is pending. |
| Unknown key, untrusted signer or bad signature | Check the clock, full primary fingerprint, expiry, repository URL and signature files. Keep verification enabled and verify replacement keys independently. |
| HTTP 403, version or SHA-256 mismatch | Retry to obtain a fresh URL. Check `bash download.sh --latest`, `PKGBUILD` and `makepkg --verifysource`. Investigate any upstream replacement before changing checksums. |
| The desktop icon opens no window | Run `authorwrite-compat` in a terminal and inspect `journalctl --user -b`. For a stale Plasma 6 menu, run `kbuildsycoca6 --noincremental`. |
| Chinese input fails | Check `pgrep -a fcitx5`, input method variables and the X11 or XWayland session. |

After verifying the key and establishing trust, you can check the database signature in a temporary directory without replacing any system databases.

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

## Uninstall

Back up unsynchronized work and review the dependency list before confirming removal.

```bash
sudo pacman -Rns authorwrite-bin
```

Removing the package leaves the repository configuration and key trust intact. To retire this source, also remove the `[authorwrite]` section from `/etc/pacman.conf`. Check whether anything else relies on the key before changing local trust.

## Maintenance and releases

### From upstream to Pacman

1. The [upstream monitor](.github/workflows/upstream-check.yml) is scheduled for minute 17 of each hour. It compares Yuewen's Linux version, the `main` recipe and the public database. For a newer version it checks the DEB, computes SHA-256, resets `pkgrel=1`, regenerates `.SRCINFO` and builds on Arch. A separate job pushes a branch and opens a PR. An existing PR for the version, including a closed PR, prevents duplicates.
2. A maintainer reviews the source, recipe and [build checks](.github/workflows/package-build-test.yml), then merges manually. Changes to `PKGBUILD` or `.SRCINFO` on `main` trigger a fresh unsigned build in the [release workflow](.github/workflows/publish-pacman-repo.yml).
3. When publishing is enabled and approved, a separate job signs offline. The publisher compares the names, sizes, upload states and digests of all 10 draft assets before promoting the release to Latest and downloading each asset again.

Follow the [first-release checklist](docs/release-readiness.en.md#before-going-live). Leave `ENABLE_PACMAN_REPO` disabled for a `publish=false` run. Set up a protected environment, reviewers and an independent fingerprint channel before enabling production signing. Never replace a published tag. Increment `pkgrel` if the installed files change at the same upstream version.

### Build and trust boundaries

- `download.sh` gets a short-lived HTTPS URL from Yuewen and checks the host `author-appapkcdn.yuewen.com`, filename, version and architecture. MD5 is part of the API request protocol. `makepkg` verifies the source SHA-256 values and extracts `data.tar.xz` without running Debian installation scripts.
- The release build has only `contents: read` and receives no signing key. The separate signing job downloads the current run's artifact by ID. It [checks](scripts/verify-package.py) the commit, run, attempt, digests, metadata, launcher and desktop entry. An unexpected `.INSTALL`, hook or path blocks signing.
- The signing job uses `actions: read` to verify approval and `contents: write` to publish. `repo-add --include-sigs` embeds the package signature in the database. The database and package also have detached signatures. Signatures attest to origin and integrity. The behavior of the proprietary app still needs independent assessment.

<details>
<summary>Local build checks and disposable signing tests</summary>

Use an ordinary account in a clean Arch environment with all `REPO_SIGNING_*` variables unset. In addition to build dependencies, these checks use Python 3.14+, GNU tar, Zstandard, GnuPG, ShellCheck, actionlint and `repo-add` from `pacman`. After editing the recipe, run `makepkg --printsrcinfo > .SRCINFO` first.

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

Use a fresh `build-artifact/` directory. It will contain only an unsigned package and `manifest.json`. In a separate Arch test environment, check out the same commit, transfer that artifact and run `bash tests/test-repository.sh build-artifact`. Tests use a disposable key, an isolated Pacman database and mock APIs. Keep production credentials out of the test environment.

</details>

## Project and feedback

[Maintainer Ivseznayfews](https://github.com/Ivseznayfews) · [Source](https://github.com/Ivseznayfews/zuojia-bin) · [Issues](https://github.com/Ivseznayfews/zuojia-bin/issues) · [Releases](https://github.com/Ivseznayfews/zuojia-bin/releases) · [Verification and rollback](docs/release-readiness.en.md)

Include the distribution, desktop, session type, package version and redacted reproduction logs when reporting a problem. Keep credentials, tokens, login QR codes, temporary download URLs and manuscripts private.

This unofficial package is maintained independently of Yuewen, Tencent and the AuthorWrite team. The application and trademarks belong to their respective owners. Check upstream licensing and terms before use or redistribution.
