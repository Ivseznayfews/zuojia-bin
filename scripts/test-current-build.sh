#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "===== 1. Verify .SRCINFO ====="

generated_srcinfo="$(mktemp)"
trap 'rm -f "$generated_srcinfo"' EXIT

makepkg --printsrcinfo > "$generated_srcinfo"
diff -u .SRCINFO "$generated_srcinfo"

echo ".SRCINFO verification passed."

echo
echo "===== 2. Build current package ====="

pkg_file="$(makepkg --packagelist)"

makepkg --cleanbuild --noconfirm --nodeps

if [[ ! -f "$pkg_file" ]]; then
    echo "ERROR: Package not generated: $pkg_file" >&2
    exit 1
fi

echo "Built: $pkg_file"

echo
echo "===== 3. Verify package metadata ====="

pacman -Qip "$pkg_file"

echo
echo "===== 4. Verify package contents ====="

archive_entries="$(bsdtar -tf "$pkg_file")"

for required in \
    'usr/bin/authorwrite' \
    'usr/bin/authorwrite-compat' \
    'opt/作家助手/authorwrite'; do

    if ! grep -Fx "$required" <<< "$archive_entries" >/dev/null; then
        echo "ERROR: Missing: $required" >&2
        exit 1
    fi

    echo "OK: $required"
done

echo
echo "===== 5. Verify desktop launcher ====="

desktop_entries="$(
    printf '%s\n' "$archive_entries" |
    awk '/^usr\/share\/applications\/[^/]+\.desktop$/'
)"

if [[ -z "$desktop_entries" ]]; then
    echo "ERROR: No desktop entry found." >&2
    exit 1
fi

desktop_ok=0

while IFS= read -r desktop; do
    if bsdtar -xOf "$pkg_file" "$desktop" |
        grep -F 'Exec=/usr/bin/authorwrite-compat %U' >/dev/null; then
        echo "OK: $desktop"
        desktop_ok=1
        break
    fi
done <<< "$desktop_entries"

if (( desktop_ok != 1 )); then
    echo "ERROR: Desktop launcher verification failed." >&2
    exit 1
fi

echo
echo "=================================="
echo "PACKAGE BUILD TEST SUCCESS"
echo "Version: $(grep '^pkgver=' PKGBUILD | cut -d= -f2)"
echo "Package: $pkg_file"
echo "All checks passed."
echo "=================================="
