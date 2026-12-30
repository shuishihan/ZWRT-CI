#!/bin/bash
# SPDX-License-Identifier: MIT
# 收集构建诊断信息（失败时同样执行）

set -euo pipefail

REPORT_DIR="${GITHUB_WORKSPACE:-$PWD}/build-reports"
mkdir -p "$REPORT_DIR"

git rev-parse HEAD > "$REPORT_DIR/source-commit.txt" 2>/dev/null || true
[ -f .config ] && cp .config "$REPORT_DIR/config.txt"
./scripts/feeds list -fs > "$REPORT_DIR/feeds.buildinfo" 2>/dev/null || true

if command -v ccache >/dev/null 2>&1; then
	CCACHE_DIR="${CCACHE_DIR:-$PWD/.ccache}" ccache -s > "$REPORT_DIR/ccache.txt" 2>/dev/null || true
elif [ -x ./staging_dir/host/bin/ccache ]; then
	CCACHE_DIR="${CCACHE_DIR:-$PWD/.ccache}" ./staging_dir/host/bin/ccache -s > "$REPORT_DIR/ccache.txt" 2>/dev/null || true
fi

for TIME_LOG in "$REPORT_DIR"/*.tsv; do
	[ -f "$TIME_LOG" ] || continue
	if [ -f ./scripts/build-time-report.pl ]; then
		./scripts/build-time-report.pl -n 30 "$TIME_LOG" > "${TIME_LOG%.tsv}-report.txt" || true
	fi
done
