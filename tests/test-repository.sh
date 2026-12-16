#!/usr/bin/env bash
# Run separately from the build. The temporary key and mock releases never leave this test.
set +x
set -euo pipefail
export LC_ALL=C.UTF-8
umask 077
[[ ! -v REPO_SIGNING_KEY && ! -v REPO_SIGNING_PASSPHRASE && ! -v REPO_SIGNING_FINGERPRINT ]] ||
    { echo 'Refusing to test with configured signing credentials.' >&2; exit 1; }
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
artifact="$(realpath -- "${1:?Usage: tests/test-repository.sh ARTIFACT_DIR}")"
cd "$root"
python3 -I tests/check-artifact.py "$artifact"
python3 -I tests/test-installer.py
work="$(mktemp -d)"
GNUPGHOME="$work/keys"
export GNUPGHOME
mkdir "$GNUPGHOME"
trap 'gpgconf --kill all || true; rm -rf -- "$work"' EXIT

# Even an empty signing variable is forbidden at a build or monitor entry point.
for name in REPO_SIGNING_KEY REPO_SIGNING_PASSPHRASE REPO_SIGNING_FINGERPRINT; do
    for script in build-package ci-arch-build check-upstream update-upstream; do
        if env "$name=" bash "scripts/$script.sh" > "$work/guard.log" 2>&1; then exit 1; fi
        grep -Eiq 'signing (variables|credentials)' "$work/guard.log"
    done
done
echo 'PASS: build and monitor reject signing variables'

passphrase="$(head -c 32 /dev/urandom | base64)"
gpg --batch --pinentry-mode loopback --passphrase-fd 0 --quick-gen-key \
    'AuthorWrite disposable test <test@example.invalid>' ed25519 sign 1d <<< "$passphrase"
fpr="$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1=="fpr" {print $10}')"
key="$(gpg --batch --pinentry-mode loopback --passphrase-fd 0 \
    --armor --export-secret-keys "$fpr" <<< "$passphrase")"

sign() {
    REPO_SIGNING_KEY="$key" REPO_SIGNING_PASSPHRASE="$passphrase" REPO_SIGNING_FINGERPRINT="$1" \
        bash scripts/sign-and-publish-repo.sh "$artifact" "$work/dist"
}
if sign 0000000000000000000000000000000000000000 > "$work/mismatch.log" 2>&1; then
    echo 'Wrong fingerprint accepted.' >&2
    exit 1
fi
grep -Fq 'matching secret primary key' "$work/mismatch.log"
[[ ! -e "$work/dist" ]]
sign "$fpr"
unset key passphrase
gpgconf --kill all
(cd "$work/dist" && sha256sum -c SHA256SUMS)
bash tests/test-monitor.sh "$work/dist"

# Query the generated sync database through libalpm without touching system state.
# Only the test key's public material and its disposable trust database are copied.
mkdir -p "$work/client/"{root,sync,keys}
gpg --batch --dearmor --output "$work/client/keys/pubring.gpg" "$work/dist/authorwrite-repo-key.asc"
cp "$GNUPGHOME/trustdb.gpg" "$work/client/keys/"
cp "$work/dist/"authorwrite.db{,.sig} "$work/client/sync/"
cat > "$work/pacman.conf" <<CONFIG
[options]
RootDir = $work/client/root
DBPath = $work/client
GPGDir = $work/client/keys
LogFile = $work/pacman.log
Architecture = x86_64
SigLevel = Required

[authorwrite]
SigLevel = Required
Server = file://$work/dist
CONFIG
query=(pacman --config "$work/pacman.conf" -Si authorwrite/authorwrite-bin)
info="$("${query[@]}")"
version="$(jq -er '.pkgver + "-" + .pkgrel' "$artifact/manifest.json")"
[[ "$(awk '$1=="Version" {print $3}' <<< "$info")" == "$version" ]]
grep -Eq '^Validated By +: .*Signature' <<< "$info"
cp "$work/dist/"*.pkg.tar.zst.sig "$work/client/sync/authorwrite.db.sig"
if "${query[@]}" > "$work/invalid-db.log" 2>&1; then exit 1; fi
grep -Eqi 'invalid.*signature|signature.*invalid' "$work/invalid-db.log"
echo "PASS: pacman queried $version and rejected an invalid database signature"

touch "$work/dist/not-for-release"
if bash scripts/verify-release.sh "$work/dist" "$fpr" > "$work/extra.log" 2>&1; then exit 1; fi
grep -Fq 'Unexpected file in release directory' "$work/extra.log"
rm -- "$work/dist/not-for-release"

# No real token or GitHub client is used in the publication tests.
unset GH_TOKEN GITHUB_TOKEN
mkdir "$work/bin"
for tool in gh curl; do
    ln -s "$root/tests/mock-github.py" "$work/bin/$tool"
done
export PATH="$work/bin:$PATH"
[[ "$(command -v gh)" == "$work/bin/gh" && "$(command -v curl)" == "$work/bin/curl" ]]
GH_TOKEN="$(head -c 32 /dev/urandom | base64)"
export GH_TOKEN
GITHUB_SHA="$(jq -er .commit_sha "$artifact/manifest.json")"
TEST_TAG="$(jq -er '"authorwrite-" + .pkgver + "-" + .pkgrel' "$artifact/manifest.json")"
export GITHUB_SHA TEST_TAG GITHUB_REPOSITORY=Ivseznayfews/zuojia-bin GITHUB_REF=refs/heads/main
export GITHUB_RUN_ID=101 TEST_LOG="$work/calls" TEST_CASE
for TEST_CASE in unprotected unapproved stale duplicate draft downgrade wrong-upload-host upload-failure \
                 upload-redirect missing wrong-digest tag-race success; do
    : > "$TEST_LOG"
    target=--preflight
    case "$TEST_CASE" in
        wrong-upload-host|upload-*|missing|wrong-digest|tag-race|success) target="$work/dist" ;;
    esac
    if bash scripts/publish-release.sh "$target" >"$work/release.log" 2>&1; then
        [[ "$TEST_CASE" == success ]]
        grep -q 'PATCH' "$TEST_LOG"
        [[ "$(grep -c 'uploads.github.com/' "$TEST_LOG")" == 10 ]]
        diff -u <(cd "$work/dist" && printf '%s\n' * | sort) \
            <(sed -n 's/.*assets?name=//p' "$TEST_LOG" | sort)
        [[ "$(grep -c 'releases/latest/download/' "$TEST_LOG")" == 10 ]]
    else
        if [[ "$TEST_CASE" == success ]] || grep -q 'PATCH' "$TEST_LOG"; then
            cat "$work/release.log" >&2
            exit 1
        fi
        if [[ "$target" == --preflight ]]; then
            if grep -q 'POST' "$TEST_LOG"; then exit 1; fi
        elif [[ "$TEST_CASE" == wrong-upload-host ]]; then
            grep -Fq 'Unexpected upload URL' "$work/release.log"
            if grep -q 'upload-file' "$TEST_LOG"; then exit 1; fi
        else
            grep -q 'uploads.github.com/' "$TEST_LOG"
        fi
    fi
    if grep -Fq -- "$GH_TOKEN" "$TEST_LOG" "$work/release.log"; then exit 1; fi
    echo "PASS: $TEST_CASE"
done
