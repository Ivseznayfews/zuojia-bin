#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

latest_version="${1:?Usage: update-upstream.sh VERSION}"

if [[ ! "$latest_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "ERROR: Invalid version." >&2
    exit 1
fi

current_version="$(sed -nE 's/^pkgver=([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' PKGBUILD | head -n1)"

comparison="$(vercmp "$latest_version" "$current_version")"

if (( comparison <= 0 )); then
    echo "No update required."
    exit 0
fi

deb_name="authorwrite_${latest_version}_amd64.deb"
deb_path="$ROOT_DIR/$deb_name"

trap 'rm -f "$deb_path"' EXIT

echo "Downloading official package: $deb_name"

bash "$ROOT_DIR/download.sh" \
    "authorwrite://$deb_name" \
    "$deb_path"

# Verify Debian archive structure.
ar t "$deb_path" | grep -Fx 'data.tar.xz' >/dev/null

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

if len(hashes) != 2:
    raise SystemExit(
        f"ERROR: Expected two SHA-256 entries, found {len(hashes)}."
    )

target = hashes[1]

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

# Build package.
echo "Building Arch Linux package..."
makepkg --noconfirm --nodeps

# Verify generated package.
pkg_file="./authorwrite-bin-${latest_version}-1-x86_64.pkg.tar.zst"

if [[ ! -f "$pkg_file" ]]; then
    echo "ERROR: Expected package was not generated." >&2
    exit 1
fi

pacman -Qip "$pkg_file" >/dev/null

bsdtar -tf "$pkg_file" | grep -Fx 'usr/bin/authorwrite' >/dev/null
bsdtar -tf "$pkg_file" | grep -Fx 'usr/bin/authorwrite-compat' >/dev/null

desktop_entries="$(bsdtar -tf "$pkg_file" | awk '/^usr\/share\/applications\/[^/]+\.desktop$/ { print }')"

if [[ -z "$desktop_entries" ]]; then
    echo "ERROR: No desktop entry found in package." >&2
    exit 1
fi

desktop_ok=0
while IFS= read -r desktop; do
    if bsdtar -xOf "$pkg_file" "$desktop" \
        | grep -F 'Exec=/usr/bin/authorwrite-compat %U' >/dev/null; then
        desktop_ok=1
        break
    fi
done <<< "$desktop_entries"

if (( desktop_ok != 1 )); then
    echo "ERROR: No desktop entry points to the compatibility launcher." >&2
    exit 1
fi

grep -Fq "pkgver = $latest_version" .SRCINFO
grep -Fq "pkgrel = 1" .SRCINFO

echo "=================================="
echo "BUILD SUCCESS"
echo "AuthorWrite version: $latest_version"
echo "Package: $pkg_file"
echo "PKGBUILD and .SRCINFO verified."
echo "=================================="
