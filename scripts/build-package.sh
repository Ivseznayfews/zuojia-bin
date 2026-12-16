#!/usr/bin/env bash
# Build in a fresh directory. The only transferable output is the unsigned artifact.
set -euo pipefail

if [[ -v REPO_SIGNING_KEY || -v REPO_SIGNING_PASSPHRASE || -v REPO_SIGNING_FINGERPRINT ]]; then
    echo 'ERROR: Signing variables are forbidden in the build environment.' >&2
    exit 1
fi

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-$root/build-artifact}"
if [[ -e "$out" || -L "$out" ]]; then
    echo "ERROR: Choose a new artifact directory, already exists: $out" >&2
    exit 1
fi
mkdir -p -- "$(dirname -- "$out")"
work="$(mktemp -d "$(dirname -- "$out")/.authorwrite-build.XXXXXXXX")"
trap 'rm -rf -- "$work"' EXIT
work="$(realpath "$work")"
mkdir "$work/output"

export LC_ALL=C.UTF-8
(
    cd "$root"
    export PKGDEST="$work/output" BUILDDIR="$work"
    echo 'Checking .SRCINFO against the recipe...'
    makepkg --printsrcinfo > "$work/generated.SRCINFO"
    diff -u .SRCINFO "$work/generated.SRCINFO"

    echo 'Building unsigned package...'
    makepkg --cleanbuild --check --nosign --noconfirm --nodeps
    packages=("$PKGDEST"/*.pkg.tar.zst)
    [[ ${#packages[@]} == 1 && -s "${packages[0]}" ]] || {
        echo 'ERROR: Expected exactly one newly built .pkg.tar.zst.' >&2
        exit 1
    }
    pacman -Qip "${packages[0]}" >/dev/null
)

python3 -I "$root/scripts/verify-package.py" --create-manifest "$work/output"
mv -T -- "$work/output" "$out"
echo "Unsigned package and manifest: $out"
