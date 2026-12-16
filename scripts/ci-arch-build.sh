#!/usr/bin/env bash
# Mount a copy of the build inputs, never .git or runner credentials.
set -euo pipefail
if [[ -v REPO_SIGNING_KEY || -v REPO_SIGNING_PASSPHRASE || -v REPO_SIGNING_FINGERPRINT ]]; then
    echo 'ERROR: Signing variables are forbidden on the build runner.' >&2
    exit 1
fi
work="$(mktemp -d "${RUNNER_TEMP:?}/authorwrite.XXXXXXXX")"
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/scripts"
cp PKGBUILD download.sh authorwrite.py authorwrite-compat authorwrite.desktop authorwrite.svg .SRCINFO "$work/"
cp scripts/{build-package.sh,update-upstream.sh,verify-package.py} "$work/scripts/"
task=scripts/build-package.sh
if [[ -n "${1:-}" ]]; then
    [[ $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
    task=scripts/update-upstream.sh
fi

docker run --rm \
    -e GITHUB_ACTIONS -e GITHUB_SHA -e GITHUB_RUN_ID -e GITHUB_RUN_ATTEMPT \
    -v "$work:/workspace" -w /workspace archlinux:base \
    bash -euo pipefail -c '
        pacman -Syu --needed --noconfirm base-devel curl jq binutils libarchive python
        useradd -m -u "$(stat -c %u /workspace)" builder
        runuser -u builder -- env -i PATH=/usr/bin HOME=/home/builder LC_ALL=C.UTF-8 \
            GITHUB_ACTIONS="$GITHUB_ACTIONS" GITHUB_SHA="$GITHUB_SHA" \
            GITHUB_RUN_ID="$GITHUB_RUN_ID" GITHUB_RUN_ATTEMPT="$GITHUB_RUN_ATTEMPT" \
            bash "$@"
    ' bash "$task" "$@"

if [[ "$task" == scripts/update-upstream.sh ]]; then
    for file in PKGBUILD .SRCINFO; do
        [[ -f "$work/$file" && ! -L "$work/$file" ]]
        cp -- "$work/$file" "$file"
    done
else
    [[ -d "$work/build-artifact" && ! -L "$work/build-artifact" ]]
    for file in "$work/build-artifact/"{manifest.json,authorwrite-bin-*-x86_64.pkg.tar.zst}; do
        [[ -s "$file" && -f "$file" && ! -L "$file" ]]
    done
    [[ ! -e build-artifact && ! -L build-artifact ]]
    mv -T -- "$work/build-artifact" build-artifact
fi
