# AuthorWrite for Arch Linux

[简体中文](README.md) · **English**

Use `sudo pacman -Syu` to update [Yuewen AuthorWrite](https://zuojia.write.qq.com/). The community package `authorwrite-bin` installs a launcher, a version number and a checksum. On first use of each version, the launcher downloads the Linux client from Yuewen and verifies its SHA-256. Later launches work offline.

> [!IMPORTANT]
> **The signed repository is live.** [Release 5.24.0-6](https://github.com/Ivseznayfews/zuojia-bin/releases/tag/authorwrite-5.24.0-6) passed installation and upgrade tests using public downloads. Independently verify the full primary fingerprint before following [repository installation](#repository-installation). If you cannot verify the fingerprint, [build locally](#build-locally).

[Repository installation](#repository-installation) · [Updates](#updates) · [Build locally](#build-locally) · [Launch and input methods](#launch-and-input-methods) · [Troubleshooting](#troubleshooting) · [Maintenance](#maintenance-and-releases)

| Item | Details |
|---|---|
| Platform | Arch Linux `x86_64`. Compatibility on derivatives depends on system libraries and graphics drivers. |
| Version | See [`.SRCINFO`](.SRCINFO) for the current recipe. Starting with `5.24.0-6`, the repository distributes the installer and launchers. Yuewen supplies the client. |
| Location | Pacman manages the installer in `/opt/作家助手` and the system launchers. Per-user clients live under `${XDG_DATA_HOME:-$HOME/.local/share}/authorwrite-bin/`. |
| Network and disk | Each new version needs a connection on first use. Version `5.24.0` downloads about 265 MiB and uses about 674 MiB unpacked. Allow at least 1 GiB of free space per new version. |

> [!CAUTION]
> The desktop menu uses `authorwrite-compat` by default. It passes `--no-sandbox`, disabling the Chromium sandbox and reducing process isolation. Run the app as an ordinary user and consider this risk before installing.

## Repository installation

**Set this up once per machine.** Keep any existing `authorwrite-bin` installation. Upgrading from the old full package to `5.24.0-6` replaces the system-wide client with the installer. Stay online for the first launch.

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
  umask 022
  sudo pacman-key --add "$keydir/verified.asc"
  sudo pacman-key --finger "$expected"
  sudo pacman-key --lsign-key "$expected"
  curl -qfsSL --proto '=https' "$base/authorwrite.db" -o "$keydir/authorwrite.db"
  curl -qfsSL --proto '=https' "$base/authorwrite.db.sig" -o "$keydir/authorwrite.db.sig"
  pacman-key --verify "$keydir/authorwrite.db.sig" "$keydir/authorwrite.db"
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
sudo pacman -S --needed authorwrite/authorwrite-bin
pacman -Qi authorwrite-bin
```

Open AuthorWrite from the application menu. To prepare for offline use, run `authorwrite-prepare` as an **ordinary user**. An installed client with the same version and digest is reused.

## Updates

**With the repository configured**, use your normal system upgrade.

```bash
sudo pacman -Syu
```

GitHub schedules an hourly check of Yuewen. Runs may be delayed. See the [monitor history](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/upstream-check.yml). Pacman offers the new package after a maintainer reviews the update, merges it and approves signing.

On first use after an update, the launcher downloads the client matching the digest in the signed package. A `pkgrel` change alone does not require downloading an unchanged DEB again. No background service runs. Avoid [partial upgrades](https://wiki.archlinux.org/title/System_maintenance#Partial_upgrades_are_unsupported).

**For local builds**, run `git pull --ff-only` in a clean checkout. Review the updated recipe and downloader before running `makepkg -si` again. To compare the upstream, repository and installed versions, use these independent queries.

```bash
bash download.sh --latest
pacman -Si authorwrite/authorwrite-bin
pacman -Q authorwrite-bin
```

Run the first command in the project root to query Yuewen without downloading the DEB. The second reads the last synchronized database and needs a configured repository. The third shows the installed version including the Arch package revision.

## Build locally

Run the following as an ordinary user with access to the Yuewen API and CDN. The installer provides `authorwrite` and conflicts with a package named `authorwrite`.

```bash
sudo pacman -Syu --needed git base-devel curl jq libarchive python
git clone https://github.com/Ivseznayfews/zuojia-bin.git
cd zuojia-bin
```

Review [`PKGBUILD`](PKGBUILD), the [downloader](download.sh) and the [installer](authorwrite.py). `makepkg` checks the official DEB and tests extraction. Only the project launch files and the version pin go into the package. Do not run `sudo makepkg`.

```bash
makepkg -si
pacman -Q authorwrite-bin
```

To reuse a local download, run `authorwrite-prepare /path/to/authorwrite_5.24.0_amd64.deb` with the actual path for this version. A version or digest mismatch stops installation. Unsigned Actions artifacts are for review only.

## Launch and input methods

| Entry point | Behavior |
|---|---|
| Desktop menu item 作家助手 | Runs `/usr/bin/authorwrite-compat %U` |
| `authorwrite-compat` | Uses the compatibility options. Run it from a terminal to see desktop startup errors. |
| `authorwrite` | Runs the installer in `/opt/作家助手/authorwrite` and starts the client without compatibility options. |
| `authorwrite-prepare [file.deb]` | Prepares this version without launching it. Omit the path to download from Yuewen. |

The compatibility launcher sets `GTK_IM_MODULE=fcitx` and `XMODIFIERS=@im=fcitx`. It passes `--ozone-platform=x11`, `--disable-gpu`, `--disable-dev-shm-usage` and `--no-sandbox`. Wayland sessions need XWayland. Mode `0755` on `chrome-sandbox` does not establish that the sandbox is enabled.

Use an ordinary user for installation of the client and desktop launches. The installer refuses to run as root. Isolated tests covered official downloads, offline launch, signed upgrades and desktop window creation. Account login, document sync and real input methods remain unverified.

## Troubleshooting

| Symptom | What to check |
|---|---|
| `authorwrite.db` returns 404 | Check the configured URL and the database and signature in the [latest release](https://github.com/Ivseznayfews/zuojia-bin/releases/latest). If the repository stays unavailable, temporarily comment out the entire `[authorwrite]` section and run a full system upgrade. Re-enable it after recovery. |
| Yuewen lists a newer version | Compare the official version, [update PRs](https://github.com/Ivseznayfews/zuojia-bin/pulls) and [release runs](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/publish-pacman-repo.yml). Pacman offers the previous version while review or signing is pending. |
| Unknown key, untrusted signer or bad signature | Check the clock, full primary fingerprint, expiry, repository URL and signature files. Keep verification enabled and verify replacement keys independently. |
| Failed download or checksum mismatch | Run `authorwrite-prepare` in a terminal to see the error. Yuewen may already serve a newer version. Run `sudo pacman -Syu` and check pending reviews, or supply a DEB matching the current signed package. Keep verification enabled. |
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

Removal leaves manuscripts, per-user clients, repository settings and key trust intact. Previous clients are kept for rollback. After quitting the app and backing up your work, you can manually remove obsolete version directories under `${XDG_DATA_HOME:-$HOME/.local/share}/authorwrite-bin/`. To retire this source, remove the `[authorwrite]` section from `/etc/pacman.conf` and review other uses of the key before changing trust.

## Maintenance and releases

### From upstream to Pacman

1. The [upstream monitor](.github/workflows/upstream-check.yml) is scheduled for minute 17 of each hour. It compares Yuewen's Linux version, the `main` recipe and the public database. For a newer version it checks the DEB, computes SHA-256, resets `pkgrel=1`, regenerates `.SRCINFO` and builds on Arch. A separate job pushes a branch and opens a PR. An existing PR for the version, including a closed PR, prevents duplicates.
2. A maintainer reviews the source, recipe and [build checks](.github/workflows/package-build-test.yml), then merges manually. Changes to `PKGBUILD` or `.SRCINFO` on `main` trigger a fresh unsigned build in the [release workflow](.github/workflows/publish-pacman-repo.yml).
3. When publishing is enabled and approved, a separate job signs offline. The publisher compares the names, sizes, upload states and digests of all 10 draft assets before promoting the release to Latest and downloading each asset again.

See the [release verification record and checklist](docs/release-readiness.en.md). Maintainers can run `publish=false` for an unsigned build. Never replace a published tag. Increment `pkgrel` if the installed files change at the same upstream version.

### Build and trust boundaries

- `download.sh` checks the Yuewen HTTPS host, filename, version and architecture. MD5 is part of the API protocol. Both `makepkg` and the per-user installer verify the DEB SHA-256. The installer extracts only regular files and directories under `opt/作家助手`. It never runs Debian installation scripts.
- The build has only `contents: read` and receives no signing key. A separate job downloads the current artifact by ID and [checks](scripts/verify-package.py) the commit, run, attempt, metadata and all file hashes against `.SRCINFO`. Any additional client file, install script or hook blocks signing.
- The signing job uses `actions: read` to verify approval and `contents: write` to publish. `repo-add --include-sigs` embeds the package signature in the database. The database and package also have detached signatures. Signatures attest to origin and integrity. The behavior of the proprietary app still needs independent assessment.

<details>
<summary>Local build checks and disposable signing tests</summary>

Use an ordinary account in a clean Arch environment with all `REPO_SIGNING_*` variables unset. In addition to build dependencies, these checks use Python 3.14+, GNU tar, Zstandard, GnuPG, ShellCheck, actionlint and `repo-add` from `pacman`. After editing the recipe, run `makepkg --printsrcinfo > .SRCINFO` first.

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

Use a fresh `build-artifact/` directory. It will contain only an unsigned package and `manifest.json`. In a separate Arch test environment, check out the same commit, transfer that artifact and run `bash tests/test-repository.sh build-artifact`. Tests use a disposable key, an isolated Pacman database and mock APIs. Keep production credentials out of the test environment.

</details>

## Project and feedback

[Maintainer Ivseznayfews](https://github.com/Ivseznayfews) · [Source](https://github.com/Ivseznayfews/zuojia-bin) · [Issues](https://github.com/Ivseznayfews/zuojia-bin/issues) · [Releases](https://github.com/Ivseznayfews/zuojia-bin/releases) · [Verification and rollback](docs/release-readiness.en.md)

Include the distribution, desktop, session type, package version and redacted reproduction logs when reporting a problem. Keep credentials, tokens, login QR codes, temporary download URLs and manuscripts private.

This unofficial package is maintained independently of Yuewen, Tencent and the AuthorWrite team. The application and trademarks belong to their respective owners. Check upstream licensing and terms before use or redistribution.
