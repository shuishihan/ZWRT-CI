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
# 示例（默认不改动 ZWRT 上游代码，保证 master 分支原生行为）：
# FIX "gnutls" "$FEEDS_PATH/packages/libs/gnutls/Makefile" \
#     sed -i '/package.mk/a CONFIGURE_ARGS += --without-tpm2' \
#     "$FEEDS_PATH/packages/libs/gnutls/Makefile"
# ------------------------------------------------------------
