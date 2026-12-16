#!/usr/bin/env bash
# Exercise the monitor against controlled API replies and a real local repository bundle.
set -euo pipefail
DIST="$(realpath -- "${1:?Usage: test-monitor.sh TEST_RELEASE_DIRECTORY}")"
export DIST
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/bin" "$work/scripts"
cp PKGBUILD .SRCINFO download.sh "$work/"
cp scripts/{check-upstream,check-repository}.sh "$work/scripts/"
cd "$work"

cat > bin/curl <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
out=
url=
while (( $# )); do
    case "$1" in
        -o) out=$2; shift ;;
        https://*) url=$1 ;;
    esac
    shift
done
case "$url" in
    https://write.qq.com/ccauthorweb/desk/author/getApk)
        [[ "$CASE" != network ]] || exit 6
        jq -n --arg url "$URL" --argjson code "${CODE:-2000}" \
            '{returnCode:$code,result:{downUrl:$url}}' > "$out"
        ;;
    https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download/authorwrite.db)
        if [[ "$CASE" == absent ]]; then echo 404; exit 0; fi
        cp "$DIST/authorwrite.db" "$out"
        echo 200
        ;;
    https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download/*)
        if [[ "$CASE" == missing && "$url" == */authorwrite.db.sig ]]; then echo 404; exit 0; fi
        [[ -f "$DIST/${url##*/}" ]]
        echo 200
        ;;
    *) exit 99 ;;
esac
MOCK
chmod +x bin/curl
export PATH="$work/bin:$PATH" CASE=normal CODE=2000 URL
[[ "$(command -v curl)" == "$work/bin/curl" ]]
reject() {
    if "$@" > result 2>&1; then
        echo 'ERROR: Invalid response unexpectedly accepted.' >&2
        exit 1
    fi
    if grep -q 'temporary-query' result; then exit 1; fi
}

sed -i 's/^pkgver=.*/pkgver=5.9.9/' PKGBUILD
api=https://author-appapkcdn.yuewen.com/authorappapk
URL="$api/authorwrite_5.10.0_amd64.deb?temporary-query"
[[ "$(bash scripts/check-upstream.sh)" == $'updated=true\nlatest_version=5.10.0' ]]
AUTHORWRITE_DRY_RUN=1 bash download.sh authorwrite://authorwrite_5.10.0_amd64.deb unused
[[ ! -e unused ]]
reject bash download.sh authorwrite://authorwrite_5.9.9_amd64.deb unused
CASE=network reject bash scripts/check-upstream.sh
CODE=500 reject bash scripts/check-upstream.sh
for URL in "$api/authorwrite_5.9.8_amd64.deb" "$api/authorwrite_5.10.0_arm64.deb" \
    "https://author-appapkcdn.yuewen.com.invalid/authorappapk/authorwrite_5.10.0_amd64.deb" \
    "http://author-appapkcdn.yuewen.com/authorappapk/authorwrite_5.10.0_amd64.deb" \
    "$api/bad path/authorwrite_5.10.0_amd64.deb" ""; do
    reject bash scripts/check-upstream.sh
done
URL="$api/authorwrite_5.9.9_amd64.deb"
[[ "$(bash scripts/check-upstream.sh)" == $'updated=false\nlatest_version=5.9.9' ]]
echo 'PASS: upstream comparison, URL checks and version drift'

version="$(awk '$1=="pkgver" {print $3}' .SRCINFO)"
bash scripts/check-repository.sh "$version" | grep -F 'public database agree'
bash scripts/check-repository.sh 999.0.0 | grep -F 'pending review'
CASE=absent ENABLE_PACMAN_REPO=false bash scripts/check-repository.sh "$version" | grep -F 'disabled'
CASE=absent ENABLE_PACMAN_REPO=true reject bash scripts/check-repository.sh "$version"
CASE=missing reject bash scripts/check-repository.sh "$version"
sed -i 's/pkgrel = .*/pkgrel = 999999/' .SRCINFO
bash scripts/check-repository.sh "$version" | grep -F '::warning::Pacman lists' >/dev/null
echo 'PASS: repository state and missing assets'
