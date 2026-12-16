#!/usr/bin/env bash
# Compare the official Linux download with the checked-out recipe without sourcing it.
set -euo pipefail
if [[ -v REPO_SIGNING_KEY || -v REPO_SIGNING_PASSPHRASE || -v REPO_SIGNING_FINGERPRINT ]]; then
    echo 'ERROR: Do not run the monitor with signing credentials.' >&2
    exit 1
fi
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

current_version="$(sed -nE 's/^pkgver=([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' PKGBUILD)"
[[ "$current_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "ERROR: Cannot read the current PKGBUILD version." >&2
    exit 1
}
latest_version="$(bash download.sh --latest)"
[[ "$latest_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "ERROR: Invalid official version." >&2
    exit 1
}

echo "Recipe version: $current_version" >&2
echo "Official version: $latest_version" >&2
# The monitor also runs on Ubuntu, where pacman's vercmp is not installed.
updated="$(python3 -I - "$latest_version" "$current_version" <<'PY'
import sys

latest, current = (tuple(map(int, value.split("."))) for value in sys.argv[1:])
if latest < current:
    sys.exit("ERROR: Official version is older than the recipe. Check upstream before proceeding.")
print("true" if latest > current else "false")
PY
)"
printf 'updated=%s\nlatest_version=%s\n' "$updated" "$latest_version"
