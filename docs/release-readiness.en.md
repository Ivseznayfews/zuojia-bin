# First release of the Pacman repository

[简体中文](release-readiness.md) · **English** · [Installation guide](../README.en.md)

**First release verified** · 2026-12-17 (UTC+8) · [5.24.0-6](https://github.com/Ivseznayfews/zuojia-bin/releases/tag/authorwrite-5.24.0-6) · [Release commit 13adfa2](https://github.com/Ivseznayfews/zuojia-bin/commit/13adfa2933412d4fedae1a9f36a2014ffac14eb5)

- The [dry run](https://github.com/Ivseznayfews/zuojia-bin/actions/runs/49858619304) skipped signing. The [approved release](https://github.com/Ivseznayfews/zuojia-bin/actions/runs/49859141410) published ten files. The downloaded public key, three signatures and embedded package signature were verified against the original primary fingerprint saved at key generation. The downloaded installer matched the reviewed artifact byte for byte.
- A separate Pacman root and keyring used a copy of the installed `5.24.0-5` files and dependency records. A real `-Syu` upgraded the client to `5.24.0-6` from GitHub [Latest](https://github.com/Ivseznayfews/zuojia-bin/releases/latest). A second upgrade found no changes. Removal and reinstallation passed with 18 entries and zero changes. The desktop entry launched offline.
- A [scheduled check](https://github.com/Ivseznayfews/zuojia-bin/actions/runs/49931641004) found `5.24.0` upstream and `5.24.0-6` in both the recipe and the public database. It opened no duplicate PR. The next real upstream version change remains to be observed.

[Before going live](#before-going-live) · [Update flow](#update-flow) · [Verify public downloads](#verify-public-downloads) · [Recovery](#recovery) · [Local test results](#local-test-results)

## Before going live

### 1. Review the changes with publishing disabled

- [ ] Keep the proprietary client out of the distributed package. The DEB declares an unknown license. Check the approved download source, SHA-256, launcher, signing workflow and PR results. The client must come directly from Yuewen or a matching local DEB.
- [ ] Leave the [repository variable](https://github.com/Ivseznayfews/zuojia-bin/settings/variables/actions) `ENABLE_PACMAN_REPO` unset or `false`. Protect the default branch `main` and choose a workable code review policy for your team. A maintainer merges after review.
- [ ] In [Settings → Actions → General](https://github.com/Ivseznayfews/zuojia-bin/settings/actions), under **Workflow permissions**, enable **Allow GitHub Actions to create and approve pull requests**. Keep the default token read-only. The project only creates PRs. It never approves or merges them. Review a bot-created PR before selecting **Approve workflows to run** if prompted.

See [Actions permissions](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository) and [workflow triggers](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow).

### 2. Run a dry run on main

The release workflow must be on the default branch before you can use [Run workflow](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow). No production credentials are needed for this check.

| Workflow | What to verify |
|---|---|
| [AuthorWrite Upstream Monitor](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/upstream-check.yml) | Check the official version, the main branch recipe and the client database. A new upstream version can trigger a PR. |
| [AuthorWrite Package Build Test](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/package-build-test.yml) | Both the build and separate repository tests should pass. The temporary environment uses a disposable key. |
| [AuthorWrite Pacman Repository Publish](https://github.com/Ivseznayfews/zuojia-bin/actions/workflows/publish-pacman-repo.yml) | Select `main` and leave `publish=false`. Check the unsigned package and `manifest.json` in `authorwrite-unsigned-<run_id>-<run_attempt>`. The signing job should be skipped and no release created. |

### 3. Protect the signing environment

Create `authorwrite-release` in [Settings → Environments](https://github.com/Ivseznayfews/zuojia-bin/settings/environments). Set **Required reviewers** and restrict deployments to `main`. Ensure that an eligible reviewer can approve a run, then choose appropriate restrictions on self-review and administrator bypass. Keep the approval requirement in place.

Configure the following under **Environment secrets** in that environment only. Use a dedicated key. Back up the key and revocation material securely. Keep signing credentials out of Git, chat, logs, pull requests and repository-level secrets.

| Name | Value |
|---|---|
| `REPO_SIGNING_KEY` | Passphrase-protected ASCII-armored OpenPGP private key |
| `REPO_SIGNING_PASSPHRASE` | Single-line passphrase |
| `REPO_SIGNING_FINGERPRINT` | Full primary fingerprint, never a short key ID |

After environment approval and before accessing the key, the signing job uses `actions: read` to check the [environment rules](https://docs.github.com/en/rest/deployments/environments#get-an-environment) and the [run approval history](https://docs.github.com/en/rest/actions/workflow-runs#get-the-review-history-for-a-workflow-run). The release job needs `contents: write` for publication. See [deployment environments](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments).

### 4. Publish the first signed release

- [ ] With maintainer approval, check for existing tags and drafts and set the repository variable `ENABLE_PACMAN_REPO=true`. Future recipe changes merged into `main` will also request approval.
- [ ] Dispatch the release workflow on `main` with `publish=true`. Review the **new build** for this run, including its commit, run ID, attempt, `.SRCINFO` digest, package digest and contents, before approving the deployment. Rerun all jobs together if needed.
- [ ] Check the [draft assets](https://docs.github.com/en/rest/releases/assets#upload-a-release-asset) and [Latest](https://github.com/Ivseznayfews/zuojia-bin/releases/latest). Distribute the full primary fingerprint independently, [verify public downloads](#verify-public-downloads) and follow the [installation guide](../README.en.md#repository-installation) on a fresh Arch system. Confirm `sudo pacman -Syu` on the next controlled release.
- [ ] Update the launch status in both languages after public verification. Keep the previous stable release and its signatures.

## Update flow

| Stage | Automatic work | Human review |
|---|---|---|
| [Monitor](../.github/workflows/upstream-check.yml) | At minute 17 each hour, compare the official Linux amd64 DEB, the recipe on `main` and the public database. Validate newer downloads, reset `pkgrel=1`, regenerate `.SRCINFO` and build. | Investigate regressions, format changes or verification failures. |
| Update PR | A read-only build hands the two recipe files to a separate write job by artifact ID. Existing PRs for the same version, including closed ones, prevent duplicates. | Check the source, SHA-256, package contents and diff. Merge manually. |
| [Release](../.github/workflows/publish-pacman-repo.yml) | Rebuild after a merged recipe or metadata change. When enabled and approved, verify the current commit and artifact, sign offline and validate the draft before making it Latest. | Inspect the new unsigned artifact and approve only the reviewed run. |
| Client | Pacman verifies the database and the installer. On first launch for each version, the installer downloads the official DEB as the current user and checks the pinned SHA-256. | Confirm the full system upgrade. Optionally run `authorwrite-prepare` before going offline. |

Run these read-only checks in the project root. `updated=false` means only that the official version did not exceed the recipe. The monitor also checks the public database and download availability. The client establishes trust and verifies signatures.

```bash
bash scripts/check-upstream.sh
bash scripts/check-repository.sh "$(bash download.sh --latest)"
```

Scheduled runs can be delayed under load or disabled after prolonged inactivity in a public repository. Inspect [Actions](https://github.com/Ivseznayfews/zuojia-bin/actions) and GitHub's [schedule documentation](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule) if runs stop.

## Verify public downloads

Each release uses an `authorwrite-<pkgver>-<pkgrel>` tag. Version `5.24.0-6` illustrates the 10 regular files expected. The two databases must be byte-identical and have separate signatures. `SHA256SUMS` covers the other nine files.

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

Run this from the repository root with the reviewed release tag available locally and `.SRCINFO` matching Latest. Enter the independently verified full primary fingerprint. The check downloads a temporary bundle and verifies the package, databases, signatures, digests and release commit. It leaves system trust and databases intact.

```bash
(
  set -euo pipefail
  read -r -p 'Verified primary fingerprint > ' expected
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

## Recovery

- **Upstream checks fail.** Keep the current release and review the API, CDN host, DEB filename and control data. Investigate same-version replacements. Retain the digest, version and signature checks.
- **Draft upload fails.** Inspect the draft ID and logs. Existing branches, releases and tags are protected from replacement. Resolve the remaining draft with maintainer approval before rebuilding from a trusted commit.
- **Public checks fail.** Pause publishing, communicate the impact and inspect the Latest pointer and actual client downloads. Only consider restoring the previous release as Latest after verifying it and obtaining approval.
- **A client has a bad version.** `pacman -Syu` will not downgrade it. Prefer a higher fixed revision. For a temporary downgrade, back up unsynced work and obtain the full previous release by a verified tag. In a separate directory, check the bundle with `scripts/verify-release.sh` and an independent fingerprint. Confirm dependency and data compatibility and continuing trust in the key. Run the block below in that directory. Avoid upgrading back into a known bad version. The old launcher also needs its matching client, either already installed or available as a verified local DEB.
- **Suspected key compromise.** Stop publishing and installing. Handle revocation, permissions review and key replacement, then verify the new fingerprint independently. Old signatures cannot resolve a compromise.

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

## Local test results

2026-12-17 · `authorwrite-bin 5.24.0-6` · x86_64. The package now ships only the installer, launchers, desktop entry, icon and pinned version information. The tests below used temporary directories, disposable signing keys and an isolated Pacman root. Check [Actions](https://github.com/Ivseznayfews/zuojia-bin/actions) for hosted results.

| Check | Result |
|---|---|
| Official source | The download API returned `5.24.0`. SHA-256 of the official DEB was `b4affcd66059f6aa84a47d6791ecfa6b6bcb60167047a4cf83879a98867cdad8`. The installer extracted the same 95 application files as the original DEB. A second preparation worked offline. |
| Update | A temporary `5.23.0` recipe found the real `5.24.0`, regenerated `.SRCINFO`, built `5.24.0-1` and returned `updated=false` on the next check. No simulated version was pushed. |
| Package | `makepkg --printsrcinfo` matched the checked-in file. The verifier rejected 22 invalid inputs including altered downloads, a modified version pin, bundled vendor content, unapproved links, hooks and metadata. |
| Installer | Offline tests cover concurrent launches, a corrupt download, malformed archive paths, symlinks, permissions, local DEB preparation and switching to a new version without removing the previous one. |
| Signing and publication | Disposable Ed25519 signatures on the installer and both databases verified. Both database files matched. A real `pacman -Si` query succeeded and rejected a bad database signature. Thirteen simulated release scenarios included missing approval, stale commits, failed uploads and digest mismatches. |
| Pacman | With an isolated root, a copy of installed dependency records from CachyOS, a temporary keyring and a local repository, Pacman 7.1 upgraded the full `5.24.0-5` package to the `-6` installer via `-Syu`. The next upgrade had nothing to do. Removal and fresh installation passed. Both `-Qkk` checks for `-6` reported 18 entries and zero changes. |
| Desktop | Offline `gtk-launch authorwrite` under Xvfb displayed a 1296 × 810 window and preserved the four compatibility flags. The desktop launcher still uses `--no-sandbox`. Login, manuscript sync and real input methods were not tested. |

Run [repository tests](../tests/test-repository.sh) with a new unsigned artifact. Full transactions, desktop launch and public verification are separate checks. Only compare public release notes to the exact commit used to build that release. A newer documentation commit can legitimately have a different SHA.
