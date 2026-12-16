#!/usr/bin/env bash
set -euo pipefail

if [[ -v REPO_SIGNING_KEY || -v REPO_SIGNING_PASSPHRASE || -v REPO_SIGNING_FINGERPRINT ]]; then
    echo 'ERROR: Do not run the updater with signing credentials.' >&2
    exit 1
fi

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

latest_version="${1:?Usage: update-upstream.sh VERSION}"

if [[ ! "$latest_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "ERROR: Invalid version." >&2
    exit 1
fi

current_version="$(sed -nE 's/^pkgver=([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' PKGBUILD | head -n1)"

[[ -n "$current_version" ]] || { echo "ERROR: Invalid PKGBUILD version." >&2; exit 1; }
comparison="$(vercmp "$latest_version" "$current_version")"

if (( comparison <= 0 )); then
    echo "No update required."
    exit 0
fi

# Keep caches and the checkout untouched until the candidate has passed a full build.
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/scripts"
cp PKGBUILD download.sh authorwrite.py authorwrite-compat authorwrite.desktop authorwrite.svg "$work/"
cp scripts/{build-package.sh,verify-package.py} "$work/scripts/"
GITHUB_SHA="${GITHUB_SHA:-$(git rev-parse HEAD)}"
export GITHUB_SHA
cd "$work"
deb_name="authorwrite_${latest_version}_amd64.deb"
deb_path="$work/$deb_name"

echo "Downloading official package: $deb_name"
bash ./download.sh "authorwrite://$deb_name" "$deb_path"
members="$(ar t "$deb_path")"
[[ "$members" == $'debian-binary\ncontrol.tar.xz\ndata.tar.xz' ]] || {
    echo 'ERROR: Unexpected Debian archive layout. Review upstream changes.' >&2
    exit 1
}
control="$(ar p "$deb_path" control.tar.xz | bsdtar -xOf - ./control)"
for expected in "Package: authorwrite" "Version: $latest_version" "Architecture: amd64"; do
    [[ "$(grep "^${expected%%:*}:" <<< "$control")" == "$expected" ]] || {
        echo "ERROR: Unexpected DEB metadata, expected $expected." >&2
        exit 1
    }
done

# Calculate SHA-256 of the downloaded installer.
deb_sha256="$(sha256sum "$deb_path" | awk '{print $1}')"

echo "Official DEB SHA-256: $deb_sha256"

# Update PKGBUILD without changing unrelated configuration.
python3 - "$latest_version" "$deb_sha256" <<'PY'
from pathlib import Path
import re
import sys

version, checksum = sys.argv[1], sys.argv[2]

path = Path("PKGBUILD")
text = path.read_text(encoding="utf-8")

text, count = re.subn(
    r"(?m)^pkgver=.*$",
    f"pkgver={version}",
    text,
    count=1,
)
if count != 1:
    raise SystemExit("ERROR: Cannot update pkgver.")

text, count = re.subn(
    r"(?m)^pkgrel=.*$",
    "pkgrel=1",
    text,
    count=1,
)
if count != 1:
    raise SystemExit("ERROR: Cannot update pkgrel.")

match = re.search(
    r"(?ms)^sha256sums=\(\n(.*?)^\)",
    text,
)

if not match:
    raise SystemExit("ERROR: Cannot find sha256sums.")

body = match.group(1)
hashes = list(re.finditer(r"'[0-9a-f]{64}'", body))

if len(hashes) != 6:
    raise SystemExit(
        f"ERROR: Expected six SHA-256 entries, found {len(hashes)}."
    )

target = hashes[-1]

body = (
    body[:target.start()]
    + f"'{checksum}'"
    + body[target.end():]
)

text = (
    text[:match.start(1)]
    + body
    + text[match.end(1):]
)

path.write_text(text, encoding="utf-8")

print(f"Updated PKGBUILD to {version}")
PY

# Regenerate AUR metadata.
echo "Regenerating .SRCINFO..."
makepkg --printsrcinfo > .SRCINFO

bash scripts/build-package.sh
jq -e --arg version "$latest_version" '.pkgver == $version and .pkgrel == "1"' \
    build-artifact/manifest.json >/dev/null
cp PKGBUILD .SRCINFO "$ROOT_DIR/"
echo "Verified AuthorWrite $latest_version-1. Review PKGBUILD and .SRCINFO before merging."
