#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

current_version="$(sed -nE 's/^pkgver=([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' PKGBUILD | head -n1)"

if [[ -z "$current_version" ]]; then
    echo "ERROR: Cannot read current PKGBUILD version." >&2
    exit 1
fi

app_key="linux_X64-deb"
ts="$(date +%s)"
timestamp_ms="$(date +%s%3N)"
sign="$(printf '%s' "${ts}${app_key}" | md5sum | awk '{print $1}')"

api="https://write.qq.com/ccauthorweb/desk/author/getApk"
tmp_json="$(mktemp)"
trap 'rm -f "$tmp_json"' EXIT

echo "Checking official Yuewen API..." >&2

curl -fsS --retry 2 \
    --connect-timeout 15 \
    --max-time 45 \
    -H "timestamp: ${timestamp_ms}" \
    -H 'ptform: authorwrite' \
    -H 'Referer: https://zuojia.write.qq.com/' \
    -H 'Origin: https://zuojia.write.qq.com' \
    --get \
    --data-urlencode "downType=${app_key}" \
    --data-urlencode "sign=${sign}" \
    --data-urlencode "timestamp=${ts}" \
    "$api" -o "$tmp_json"

return_code="$(jq -r '.returnCode // empty' "$tmp_json")"

if [[ "$return_code" != "2000" ]]; then
    message="$(jq -r '.returnMsg // "Unknown API error"' "$tmp_json")"
    echo "ERROR: Official API failed: $message" >&2
    exit 1
fi

down_url="$(jq -er '.result.downUrl | strings' "$tmp_json")"

if [[ "$down_url" != https://author-appapkcdn.yuewen.com/authorappapk/* ]]; then
    echo "ERROR: Unexpected download host." >&2
    exit 1
fi

down_path="${down_url%%\?*}"
down_filename="${down_path##*/}"

if [[ ! "$down_filename" =~ ^authorwrite_([0-9]+\.[0-9]+\.[0-9]+)_amd64\.deb$ ]]; then
    echo "ERROR: Cannot parse official version." >&2
    exit 1
fi

latest_version="${BASH_REMATCH[1]}"

echo "Current version: $current_version" >&2
echo "Official version: $latest_version" >&2

if python3 - "$latest_version" "$current_version" <<'PY'
import sys

latest = tuple(map(int, sys.argv[1].split(".")))
current = tuple(map(int, sys.argv[2].split(".")))

raise SystemExit(0 if latest > current else 1)
PY
then
    echo "New upstream version detected." >&2
    printf 'updated=true\nlatest_version=%s\n' "$latest_version"
else
    echo "No update required." >&2
    printf 'updated=false\nlatest_version=%s\n' "$latest_version"
fi
