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
# 示例（默认不改动 ZWRT 上游代码，保证 master 分支原生行为）：
# FIX "gnutls" "$FEEDS_PATH/packages/libs/gnutls/Makefile" \
#     sed -i '/package.mk/a CONFIGURE_ARGS += --without-tpm2' \
#     "$FEEDS_PATH/packages/libs/gnutls/Makefile"
# ------------------------------------------------------------
