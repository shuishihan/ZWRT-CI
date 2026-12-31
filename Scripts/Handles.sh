#!/bin/bash
# SPDX-License-Identifier: MIT
# 在源码根目录执行：针对特定上游版本的补丁修正

set -u

FEEDS_PATH="./feeds"
PACKAGE_PATH="./package"

# 统一修补入口：守卫不存在时直接跳过，避免 bash -e 下中断
FIX() {
	local NAME=$1
	local GUARD=$2
	shift 2

	[ -d "$GUARD" ] || [ -f "$GUARD" ] || return 0

	echo " "
	if "$@"; then
		echo "$NAME has been fixed!"
	else
		echo "$NAME fix failed; continuing!"
	fi
}

# ------------------------------------------------------------
# 修复 OpenAppFilter 内核模块在 Linux 7.x 下的编译错误：
#   1) 多个源文件缺少 <linux/string.h>（implicit declaration）
#   2) 内核 6.8+ 已移除 strncpy 实现，用等价的 oaf_strncpy
#      （strnlen + memcpy + memset 填零，语义与 strncpy 完全一致）替代
# 由 OpenWrt 构建流程在解压源码后自动应用 patches/ 下的补丁
OAF_PKG_DIR="$FEEDS_PATH/packages/net/open-app-filter"
if [ -d "$OAF_PKG_DIR" ]; then
	CI_ROOT="${GITHUB_WORKSPACE:-$PWD/..}"
	mkdir -p "$OAF_PKG_DIR/patches"
	cp -f "$CI_ROOT/Scripts/patches/open-app-filter-001-linux-string.patch" \
		"$OAF_PKG_DIR/patches/001-linux-string.patch"
	echo "OpenAppFilter Linux 7.x string.h patch installed!"
fi

# ------------------------------------------------------------
# 升级 Go 工具链（与 shuishihan/ZWRT-Build 一致）：
# feed 锁定的 golang1.27 补丁版本可能落后，低于目标时升到 1.27.5
# （hash 已验证为 go1.27.5.src.tar.gz 的 sha256）
GOMK="$FEEDS_PATH/packages/lang/golang/golang1.27/Makefile"
GO_TARGET_PATCH="5"
GO_TARGET_HASH="72b8bac669666b1a72706f0703babf8936f316183afd4cdc479adb2a59b34779"
if [ -f "$GOMK" ]; then
	cur_patch=$(grep -E '^GO_VERSION_PATCH:=' "$GOMK" | head -1 | awk -F':=' '{print $2}' | tr -d ' ')
	echo "[i] 当前 golang1.27 补丁版本: ${cur_patch:-未知}，目标: $GO_TARGET_PATCH"
	need_update=0
	if [ -z "$cur_patch" ]; then
		need_update=1
	elif [ "$cur_patch" -lt "$GO_TARGET_PATCH" ] 2>/dev/null; then
		need_update=1
	fi
	if [ "$need_update" -eq 1 ]; then
		sed -i -E "s/^GO_VERSION_PATCH:=.*/GO_VERSION_PATCH:=${GO_TARGET_PATCH}/" "$GOMK"
		sed -i -E "s/^PKG_HASH:=.*/PKG_HASH:=${GO_TARGET_HASH}/" "$GOMK"
		echo "[OK] golang1.27 已升级到 1.27.${GO_TARGET_PATCH}"
	else
		echo "[i] golang1.27 已 >= 1.27.${GO_TARGET_PATCH}，无需升级"
	fi
else
	echo "[i] 未找到 golang1.27 feed，跳过 Go 工具链升级"
fi

# ------------------------------------------------------------
# 修复 tailscale（与 shuishihan/ZWRT-Build 一致）：
# feed 锁死的 1.104.1 缺少 ts_omit_flashappliance 编译标签，会拉
# web-client-prebuilt / coder-websocket-internal-bpool 等不存在的
# Go 依赖导致编译失败。官方 1.106.4 已加上该标签，但其 go.mod 要求
# Go >= 1.27.4，因此把 Go 依赖指回升级后的 golang1.27 (1.27.5)
TSMK="$FEEDS_PATH/packages/net/tailscale/Makefile"
if [ -f "$TSMK" ]; then
	cur_ver=$(grep -E '^PKG_VERSION:=' "$TSMK" | head -1 | awk -F':=' '{print $2}' | tr -d ' ')
	echo "[i] 当前 tailscale 版本: ${cur_ver:-未知}"
	if [ "$cur_ver" != "1.106.4" ]; then
		OFFICIAL_RAW="https://raw.githubusercontent.com/immortalwrt/packages/bff6d6593f/net/tailscale/Makefile"
		if curl -fsSL --retry 3 "$OFFICIAL_RAW" -o "${TSMK}.new" \
			&& grep -q '^PKG_VERSION:=1.106.4' "${TSMK}.new" \
			&& grep -q 'ts_omit_flashappliance' "${TSMK}.new"; then
			mv "${TSMK}.new" "$TSMK"
			sed -i -E 's|^PKG_BUILD_DEPENDS:=.*|PKG_BUILD_DEPENDS:=golang1.27/host|' "$TSMK"
			echo "[OK] tailscale 已升级到 1.106.4，Go 依赖锁定为 golang1.27"
		else
			rm -f "${TSMK}.new"
			echo "tailscale fix skipped (download/verify failed); continuing!"
		fi
	else
		echo "[i] tailscale 已是 1.106.4，无需替换"
	fi

	# 共享 dl 缓存可能存有旧版本的不完整 go-mod-cache，Go 检测到目录
	# 存在就不重新下载，导致 "no required module provides package" 失败
	if [ -d "./dl/go-mod-cache" ]; then
		echo "[i] 清理旧的不完整 Go 模块缓存: ./dl/go-mod-cache"
		rm -rf "./dl/go-mod-cache"
	fi
	# 让 Go 从代理完整拉取 tailscale 依赖
	if [ -n "${GITHUB_ENV:-}" ]; then
		echo "GOPROXY=https://proxy.golang.org,direct" >> "$GITHUB_ENV"
		echo "[OK] 已设置 GOPROXY"
	fi
else
	echo "[i] 未找到 tailscale feed，跳过 tailscale 修复"
fi

# ------------------------------------------------------------
# 示例（默认不改动 ZWRT 上游代码，保证 master 分支原生行为）：
# FIX "gnutls" "$FEEDS_PATH/packages/libs/gnutls/Makefile" \
#     sed -i '/package.mk/a CONFIGURE_ARGS += --without-tpm2' \
#     "$FEEDS_PATH/packages/libs/gnutls/Makefile"
# ------------------------------------------------------------
