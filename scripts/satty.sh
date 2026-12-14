#!/usr/bin/env bash
# 安装 Satty 最新 release 到 /usr/bin
#
# 不走 api.github.com + jq：未认证 REST API 限速 60 次/小时/IP，超限时返回
# {"message":"API rate limit exceeded ..."}（对象而非数组），jq 的 ".[0].name"
# 会报 "Cannot index object with number"。改用 releases/latest 的 HTTP 重定向，
# 无限速、无需解析，天然不会因 GitHub 限速/改版而再报错。

set -euo pipefail

repo="Satty-org/Satty"   # 原 gabm/Satty，仓库已迁移，旧地址仍会自动重定向
asset="satty-x86_64-unknown-linux-gnu.tar.gz"

# 版本号：releases/latest 最终重定向到 .../releases/tag/vX.Y.Z
version=$(basename "$(curl -fsSL -o /dev/null -w '%{url_effective}' \
    "https://github.com/${repo}/releases/latest")")
echo "latest release: ${version}"

# latest/download/<asset> 永久指向最新正式版的资产文件
download_url="https://github.com/${repo}/releases/latest/download/${asset}"
echo "download url: ${download_url}"

workdir=$(mktemp -d)
trap 'rm -rf "${workdir}"' EXIT

wget -q --show-progress -O "${workdir}/${asset}" "${download_url}"
tar -xzf "${workdir}/${asset}" -C "${workdir}"

sudo install -m 0755 "${workdir}/satty" /usr/bin/satty
echo "installed /usr/bin/satty (${version})"
