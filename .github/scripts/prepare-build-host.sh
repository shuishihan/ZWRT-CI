#!/bin/bash
# SPDX-License-Identifier: MIT
# 复用宿主机 Go / LLVM 工具链，减少 toolchain 构建耗时；缺失时安全跳过

set -euo pipefail

if [ ! -f .config ]; then
	echo ".config not found, skip host toolchain preparation"
	exit 0
fi

REPORT_DIR="${GITHUB_WORKSPACE:-$PWD}/build-reports"
mkdir -p "$REPORT_DIR"

if command -v go >/dev/null 2>&1; then
	GO_ROOT=$(go env GOROOT)
	if [ -x "$GO_ROOT/bin/go" ]; then
		sed -i '/^CONFIG_GOLANG_BUILD_BOOTSTRAP=/d; /^# CONFIG_GOLANG_BUILD_BOOTSTRAP is not set$/d; /^CONFIG_GOLANG_EXTERNAL_BOOTSTRAP_ROOT=/d' .config
		printf '# CONFIG_GOLANG_BUILD_BOOTSTRAP is not set\nCONFIG_GOLANG_EXTERNAL_BOOTSTRAP_ROOT="%s"\n' "$GO_ROOT" >> .config
		"$GO_ROOT/bin/go" version > "$REPORT_DIR/host-go.txt"
	fi
fi

if command -v llvm-config >/dev/null 2>&1; then
	LLVM_ROOT=$(llvm-config --prefix)
	if [ -x "$LLVM_ROOT/bin/clang" ]; then
		sed -i '/^CONFIG_BPF_TOOLCHAIN_/d; /^# CONFIG_BPF_TOOLCHAIN_.* is not set$/d' .config
		printf 'CONFIG_BPF_TOOLCHAIN_HOST=y\nCONFIG_BPF_TOOLCHAIN_HOST_PATH="%s"\n' "$LLVM_ROOT" >> .config
		"$LLVM_ROOT/bin/clang" --version > "$REPORT_DIR/host-llvm.txt"
	fi
fi
