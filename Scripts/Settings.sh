#!/bin/bash
# SPDX-License-Identifier: MIT
# 在源码根目录执行：定制默认 IP / 主机名 / 版本标识 / 手动插件

set -u

WRT_IP="${WRT_IP:-192.168.10.1}"
WRT_NAME="${WRT_NAME:-ZWRT}"
WRT_THEME="${WRT_THEME:-design}"
WRT_MARK="${WRT_MARK:-ZWRT-CI}"
WRT_DATE="${WRT_DATE:-}"
WRT_PACKAGE="${WRT_PACKAGE:-}"
CI_ROOT="${GITHUB_WORKSPACE:-$PWD}"

CFG_FILE="./package/base-files/files/bin/config_generate"
if [ -f "$CFG_FILE" ]; then
	sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" "$CFG_FILE"
	sed -i "s/hostname='.*'/hostname='$WRT_NAME'/g" "$CFG_FILE"
fi

# 在 LuCI 状态页显示编译标识（文件不存在则跳过）
find ./feeds/luci/modules/luci-mod-status/ -type f -name "10_system.js" 2>/dev/null |
	while read -r FILE; do
		sed -i "s/(\(luciversion || ''\))/(\1) + (' \/ $WRT_MARK-$WRT_DATE')/g" "$FILE"
	done

# 默认语言（主题由 Config/GENERAL.txt 统一控制，避免覆盖其中的 -luci / 主题开关）
echo "CONFIG_LUCI_LANG_zh_Hans=y" >> ./.config

# 引入私有扩展配置
if [ -f "$CI_ROOT/Config/PRIVATE.txt" ]; then
	echo "Applying private configurations from Config/PRIVATE.txt ..."
	cat "$CI_ROOT/Config/PRIVATE.txt" >> ./.config
fi

# 手动调整的插件包（支持 \n 分隔的多行）
if [ -n "$WRT_PACKAGE" ]; then
	printf '%b\n' "$WRT_PACKAGE" >> ./.config
fi

echo "Settings applied: IP=$WRT_IP HOSTNAME=$WRT_NAME THEME=$WRT_THEME"
