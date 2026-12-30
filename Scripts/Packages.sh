#!/bin/bash
# SPDX-License-Identifier: MIT
# 在源码根目录执行：按需追加第三方插件 / Feed

set -u

# 追加单个第三方插件包：UPDATE_PACKAGE <包名> <owner/repo> [分支] [pkg]
# 分支留空则使用仓库默认分支
UPDATE_PACKAGE() {
	local PKG_NAME=$1
	local PKG_REPO=$2
	local PKG_BRANCH=${3:-}
	local PKG_SPECIAL=${4:-}
	local REPO_NAME=${PKG_REPO#*/}
	local REPO_PATH="./package/$REPO_NAME"

	if [ -n "$PKG_BRANCH" ]; then
		git clone --depth=1 --single-branch --branch "$PKG_BRANCH" \
			"https://github.com/$PKG_REPO.git" "$REPO_PATH"
	else
		git clone --depth=1 --single-branch \
			"https://github.com/$PKG_REPO.git" "$REPO_PATH"
	fi

	if [[ "$PKG_SPECIAL" == "pkg" ]]; then
		find "$REPO_PATH"/*/ -maxdepth 3 -type d -iname "*$PKG_NAME*" -prune -exec cp -rf {} ./package \;
		rm -rf "$REPO_PATH"
	fi
}

# 追加整仓第三方 Feed：UPDATE_FEED <名称> <git-url>
UPDATE_FEED() {
	local FEED_NAME=$1
	local FEED_URL=$2
	if ! grep -Fq "src-git $FEED_NAME " ./feeds.conf.default; then
		echo "src-git $FEED_NAME $FEED_URL" >> ./feeds.conf.default
	fi
}

# ------------------------------------------------------------
# 与 ZWRT-Build packages.extra.conf 对齐：GENERAL.txt 中启用的
# luci-theme-lusion 源码不在上游树内，需要在此拉取
# ------------------------------------------------------------
UPDATE_PACKAGE "luci-theme-lusion" "cheneylaw/luci-theme-lusion"

# 其他外部包（与 ZWRT-Build packages.extra.conf 一致，按需取消注释，
# 并同步在 Config/GENERAL.txt 中开启对应 CONFIG_PACKAGE_）：
# UPDATE_PACKAGE "luci-theme-vantage" "anothaDev/luci-theme-vantage"
# UPDATE_PACKAGE "luci-app-vantage" "anothaDev/luci-theme-vantage"
# UPDATE_PACKAGE "luci-theme-maofan" "huladabang/luci-theme-maofan"
# UPDATE_PACKAGE "luci-app-zwrt-update" "cheneylaw/luci-app-zwrt-update"
# UPDATE_FEED "extra" "https://github.com/<owner>/<repo>.git"
# ------------------------------------------------------------

# 引入私有扩展脚本
if [ -f "${GITHUB_WORKSPACE:-$PWD}/Scripts/PRIVATE.sh" ]; then
	# shellcheck disable=SC1091
	source "${GITHUB_WORKSPACE:-$PWD}/Scripts/PRIVATE.sh"
fi
