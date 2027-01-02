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

# ---------- Wi-Fi 默认 SSID / 密码 ----------
# ZWRT（上游 fxfall/ZWRT）已改用 ucode 脚本 package/network/config/wifi-scripts/
# files/lib/wifi/mac80211.uc 生成默认无线配置（旧版 bash mac80211.sh 不存在，
# sed 改它的老办法无效）。boot 顺序是 /sbin/wifi config -> uci_apply_defaults，
# 因此在编译期生成一个 uci-defaults 脚本，首次开机时会覆盖默认值。
# 生成内容：files/etc/uci-defaults/99-custom-wifi（仅当 SSID 仍为出厂 ZWRT-* 时改写）
WRT_SSID="${WRT_SSID:-}"
WRT_WORD="${WRT_WORD:-}"
if [ -n "$WRT_SSID" ]; then
	# 单引号安全转义（' -> '\''）
	esc() { printf '%s' "$1" | sed "s/'/'\\\\''/g"; }
	mkdir -p ./files/etc/uci-defaults
	cat > ./files/etc/uci-defaults/99-custom-wifi <<EOF
#!/bin/sh
# CI 生成的默认 Wi-Fi 设置：SSID=$(esc "$WRT_SSID")
SSID='$(esc "$WRT_SSID")'
KEY='$(esc "$WRT_WORD")'

[ -s /etc/config/wireless ] || exit 0

# 仅当仍是出厂默认 SSID（ZWRT-*）时才改写，避免覆盖用户自己改过的配置
DEFAULT_SSID=\$(uci -q get wireless.@wifi-iface[0].ssid 2>/dev/null || true)
case "\$DEFAULT_SSID" in
	ZWRT-*) ;;
	*) exit 0 ;;
esac

for sec in \$(uci show wireless 2>/dev/null | sed -n 's/^wireless\.\([^.=]*\)=wifi-iface$/\1/p'); do
	uci set wireless."\$sec".ssid="\$SSID"
	if [ -n "\$KEY" ]; then
		uci set wireless."\$sec".encryption='psk2'
		uci set wireless."\$sec".key="\$KEY"
	fi
done
uci commit wireless
EOF
	chmod +x ./files/etc/uci-defaults/99-custom-wifi
	echo "Wi-Fi defaults applied: SSID=$WRT_SSID KEY=$([ -n "$WRT_WORD" ] && echo '***' || echo '(open)')"
else
	echo "WRT_SSID not set, keep upstream default SSID (ZWRT-2G/ZWRT-5G, open)"
fi

echo "Settings applied: IP=$WRT_IP HOSTNAME=$WRT_NAME THEME=$WRT_THEME"
