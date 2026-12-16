#!/usr/bin/env bash
# Check the public route used by pacman without local trust changes or a GitHub token.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
official="${1:?Usage: check-repository.sh OFFICIAL_VERSION}"
version="$(awk '$1=="pkgver" {print $3}' .SRCINFO)-$(awk '$1=="pkgrel" {print $3}' .SRCINFO)"
[[ "$official" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+-[1-9][0-9]*$ ]] ||
    { echo 'ERROR: Invalid upstream or recipe version.' >&2; exit 1; }
base=https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download
request=(curl -qsSL --proto '=https' --retry 2 --connect-timeout 15 --max-time 60)
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

echo "Official Linux version: $official"
echo "Recipe: $version"
code="$("${request[@]}" --max-filesize 1048576 -o "$work/repo.db" -w '%{http_code}' "$base/authorwrite.db")"
if [[ "$code" == 404 && "${ENABLE_PACMAN_REPO:-}" != true ]]; then
    echo "No public pacman database found. ENABLE_PACMAN_REPO is unset or disabled for this check."
    exit 0
fi
[[ "$code" == 200 ]] || { echo "ERROR: authorwrite.db returned HTTP $code." >&2; exit 1; }

# This reports availability, not authenticity. The client enforces both signatures.
desc="$(tar -xOf "$work/repo.db" --wildcards 'authorwrite-bin-*/desc')"
field() { awk -v name="%$1%" '$0 == name {getline; print}' <<< "$desc"; }
published="$(field VERSION)"
pkg="authorwrite-bin-$published-x86_64.pkg.tar.zst"
[[ "$published" =~ ^[0-9]+\.[0-9]+\.[0-9]+-[1-9][0-9]*$ && "$(field NAME)" == authorwrite-bin &&
   "$(field FILENAME)" == "$pkg" && "$(field ARCH)" == x86_64 &&
   "$(field SHA256SUM)" =~ ^[0-9a-f]{64}$ && -n "$(field PGPSIG)" ]] ||
    { echo 'ERROR: Invalid authorwrite database entry.' >&2; exit 1; }
for name in authorwrite.db.sig "$pkg" "$pkg.sig"; do
    code="$("${request[@]}" --head -o /dev/null -w '%{http_code}' "$base/$name")"
    [[ "$code" == 200 ]] || { echo "ERROR: $name returned HTTP $code." >&2; exit 1; }
done
echo "Public pacman database: $published"
if [[ "$published" != "$version" ]]; then
    echo "::warning::Pacman lists $published but main has $version. Check approval, release logs and Latest."
elif [[ "${published%-*}" != "$official" ]]; then
    echo "An upstream update is pending review. Pacman still offers $published."
else
    echo 'Official version, main and public database agree.'
fi
