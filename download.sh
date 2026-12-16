#!/usr/bin/bash
set -euo pipefail

source_uri="${1:?缺少 source URL 或 --latest}"
if [[ "$source_uri" != --latest ]]; then
    output="${2:?缺少输出路径}"
    if [[ ! "$source_uri" =~ ^authorwrite://authorwrite_([0-9]+\.[0-9]+\.[0-9]+)_amd64\.deb$ ]]; then
        echo "错误：无法识别安装包文件名" >&2
        exit 1
    fi
    expected_version="${BASH_REMATCH[1]}"
fi

# 阅文官方签名参数
app_key="linux_X64-deb"
ts="$(date +%s)"
timestamp_ms="$(date +%s%3N)"
sign="$(printf '%s' "${ts}${app_key}" | md5sum | cut -d' ' -f1)"

api="https://write.qq.com/ccauthorweb/desk/author/getApk"

tmp_json="$(mktemp)"
trap 'rm -f "$tmp_json"' EXIT

echo "正在请求阅文官方下载接口……" >&2

curl -qfsSL --max-redirs 0 --proto '=https' --retry 2 --connect-timeout 15 --max-time 45 \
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
    echo "官方 API 请求失败，未返回成功状态码 2000。" >&2
    exit 1
fi

down_url="$(jq -er '.result.downUrl | strings | select(length > 0 and (test("[[:space:][:cntrl:]]") | not))' "$tmp_json")" || {
    echo "ERROR: Official API returned no download URL." >&2
    exit 1
}
if [[ "$down_url" != https://author-appapkcdn.yuewen.com/authorappapk/* ||
      "$down_url" == *[[:space:][:cntrl:]]* ]]; then
    echo "错误：官方下载域名不匹配" >&2
    exit 1
fi
down_path="${down_url%%\?*}"
down_filename="${down_path##*/}"
if [[ ! "$down_filename" =~ ^authorwrite_([0-9]+\.[0-9]+\.[0-9]+)_amd64\.deb$ ]]; then
    echo "错误：官方安装包文件名或架构异常" >&2
    exit 1
fi
latest_version="${BASH_REMATCH[1]}"
if [[ "$source_uri" == --latest ]]; then
    # The monitor gets the same validation as the downloader, without the signed URL.
    printf '%s\n' "$latest_version"
    exit 0
fi
if [[ "$latest_version" != "$expected_version" ]]; then
    echo "版本不匹配！" >&2
    echo "PKGBUILD 版本：$expected_version" >&2
    echo "官方最新版本文件：$down_filename" >&2
    exit 1
fi

echo "官方 API 验证成功"
echo "目标版本：$expected_version"
echo "下载文件：$down_filename"

if [[ "${AUTHORWRITE_DRY_RUN:-0}" == 1 ]]; then
    echo "测试模式：不执行实际下载"
    exit 0
fi

mkdir -p "$(dirname "$output")"

echo "开始下载官方 DEB……"

# Reject redirects before sending a request to an unreviewed host.
curl -qfgLsS --max-redirs 0 --retry 2 \
    --connect-timeout 15 \
    --max-time 900 \
    --proto '=https' --proto-redir '=https' \
    -e 'https://zuojia.write.qq.com/' \
    "$down_url" -o "$output"

echo "下载完成：$output"
