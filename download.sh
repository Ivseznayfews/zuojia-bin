#!/usr/bin/bash
set -euo pipefail

source_uri="${1:?缺少 source URL}"
output="${2:?缺少输出路径}"

# 从 source 文件名提取预期版本
filename="${source_uri#*://}"
filename="${filename%%\?*}"
filename="${filename##*/}"

if [[ ! "$filename" =~ ^authorwrite_([0-9]+\.[0-9]+\.[0-9]+)_amd64\.deb$ ]]; then
    echo "错误：无法识别安装包文件名：$filename" >&2
    exit 1
fi

expected_version="${BASH_REMATCH[1]}"

# 阅文官方签名参数
app_key="linux_X64-deb"
ts="$(date +%s)"
timestamp_ms="$(date +%s%3N)"
sign="$(printf '%s' "${ts}${app_key}" | md5sum | cut -d' ' -f1)"

api="https://write.qq.com/ccauthorweb/desk/author/getApk"

tmp_json="$(mktemp)"
trap 'rm -f "$tmp_json"' EXIT

echo "正在请求阅文官方下载接口……"

curl -fsS --retry 2 --connect-timeout 15 --max-time 45 \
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
    echo "官方 API 请求失败：$(jq -r '.returnMsg // "未知错误"' "$tmp_json")" >&2
    exit 1
fi

down_url="$(jq -er '.result.downUrl | strings' "$tmp_json")"
down_path="${down_url%%\?*}"
down_filename="${down_path##*/}"

expected_filename="authorwrite_${expected_version}_amd64.deb"

if [[ "$down_filename" != "$expected_filename" ]]; then
    echo "版本不匹配！" >&2
    echo "PKGBUILD 版本：$expected_version" >&2
    echo "官方最新版本文件：$down_filename" >&2
    exit 1
fi

if [[ "$down_url" != https://author-appapkcdn.yuewen.com/authorappapk/* ]]; then
    echo "错误：官方下载域名不匹配" >&2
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

curl -fLsS --retry 2 \
    --connect-timeout 15 \
    --max-time 900 \
    --proto '=https' --proto-redir '=https' \
    -e 'https://zuojia.write.qq.com/' \
    "$down_url" -o "$output"

echo "下载完成：$output"
