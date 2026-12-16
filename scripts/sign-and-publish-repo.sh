#!/usr/bin/env bash
# Offline signer. A separate, token-only step publishes the verified output.
set +x
set -euo pipefail
umask 077
export LC_ALL=C.UTF-8
# Do not pass the secrets on to subprocesses. Only GnuPG reads them on stdin.
export -n REPO_SIGNING_KEY REPO_SIGNING_PASSPHRASE REPO_SIGNING_FINGERPRINT
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
artifact="${1:?Usage: sign-and-publish-repo.sh ARTIFACT_DIR [DIST_DIR]}"
dist="${2:-$root/dist}"
fail() { echo "ERROR: $*" >&2; exit 1; }

[[ ! -e "$dist" && ! -L "$dist" ]] || fail "Output path already exists: $dist"
command -v repo-add >/dev/null || fail 'Install pacman for repo-add.'
python3 -I "$root/scripts/verify-package.py" "$artifact"
manifest="$artifact/manifest.json"
pkg="$(jq -er .filename "$manifest")"
pkgver="$(jq -er .pkgver "$manifest")"
pkgrel="$(jq -er .pkgrel "$manifest")"
commit="$(jq -er .commit_sha "$manifest")"
checksum="$(jq -er .sha256 "$manifest")"

: "${REPO_SIGNING_KEY:?Missing REPO_SIGNING_KEY}"
: "${REPO_SIGNING_PASSPHRASE:?Missing REPO_SIGNING_PASSPHRASE}"
: "${REPO_SIGNING_FINGERPRINT:?Missing REPO_SIGNING_FINGERPRINT}"
fpr="${REPO_SIGNING_FINGERPRINT//[[:space:]]/}"
fpr="${fpr^^}"
[[ "$fpr" =~ ^([A-F0-9]{40}|[A-F0-9]{64})$ ]] || fail 'Expected the full primary key fingerprint.'
[[ "$REPO_SIGNING_KEY" == '-----BEGIN PGP PRIVATE KEY BLOCK-----'* ]] || fail 'Expected an armored private key.'
[[ "$REPO_SIGNING_PASSPHRASE" != *$'\n'* ]] || fail 'Expected a single-line passphrase.'

mkdir -p -- "$(dirname -- "$dist")"
work="$(mktemp -d "$(dirname -- "$dist")/.authorwrite-sign.XXXXXXXX")"
GNUPGHOME="$(mktemp -d)"
export GNUPGHOME
cleanup() {
    gpgconf --kill all || true
    rm -rf -- "$GNUPGHOME" "$work"
}
trap cleanup EXIT
chmod 700 "$GNUPGHOME"
stage="$work/release"
mkdir "$stage"
cp -- "$artifact/$pkg" "$stage/$pkg"
[[ "$(sha256sum "$stage/$pkg" | cut -d' ' -f1)" == "$checksum" ]] || fail 'Package changed during staging.'

gpg --batch --quiet --import <<< "$REPO_SIGNING_KEY"
unset REPO_SIGNING_KEY
actual="$(gpg --batch --with-colons --list-secret-keys |
    awk -F: '$1 == "sec" {primary=1} $1 == "fpr" && primary {print $10; primary=0}')"
[[ "$actual" == "$fpr" ]] || fail 'Expected exactly one matching secret primary key.'
gpg --batch --armor --export "$fpr" > "$stage/authorwrite-repo-key.asc"
printf '%s\n' "$fpr" > "$stage/authorwrite-repo-key.fingerprint"

sign_file() {
    local file="$1"
    gpg --batch --pinentry-mode loopback --passphrase-fd 0 \
        --local-user "$fpr" --digest-algo SHA256 \
        --detach-sign --output "$file.sig" "$file" <<< "$REPO_SIGNING_PASSPHRASE"
    gpg --batch --verify "$file.sig" "$file"
}
sign_file "$stage/$pkg"
repo-add --include-sigs "$work/authorwrite.db.tar.zst" "$stage/$pkg"
cp -L -- "$work/authorwrite.db" "$stage/authorwrite.db"
cp -L -- "$work/authorwrite.db.tar.zst" "$stage/authorwrite.db.tar.zst"
sign_file "$stage/authorwrite.db"
sign_file "$stage/authorwrite.db.tar.zst"
unset REPO_SIGNING_PASSPHRASE

cat > "$stage/RELEASE-NOTES.md" <<NOTES
# AuthorWrite $pkgver-$pkgrel (Arch Linux x86_64)

This package contains the unofficial launcher. On first use of each version it downloads the client directly from Yuewen and checks its pinned SHA-256. Run \`authorwrite-prepare\` as a normal user to download in advance.

本包仅提供非官方安装器和启动入口。每个版本首次使用时从阅文官网下载客户端并核对 SHA-256。可用普通用户运行 \`authorwrite-prepare\` 提前下载。

- Package \`$pkg\`
- Package SHA-256 \`$checksum\`
- [Source commit $commit](https://github.com/Ivseznayfews/zuojia-bin/commit/$commit)
- OpenPGP primary fingerprint \`$fpr\`

Verify this fingerprint through an independent trusted channel before importing the key.
请通过独立可信渠道核对完整主密钥指纹后再导入公钥。

\`\`\`ini
[authorwrite]
SigLevel = Required
Server = https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download
\`\`\`
NOTES

bash "$root/scripts/verify-release.sh" --write-sums "$stage" "$fpr"
chmod 644 "$stage"/*
chmod 755 "$stage"
mv -T -- "$stage" "$dist"
echo "Verified release bundle: $dist"
