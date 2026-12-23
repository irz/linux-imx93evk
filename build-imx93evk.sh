#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Build the upstream arm64 configuration and the i.MX93 EVK device trees.
set -euo pipefail

source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
build_dir=${BUILD_DIR:-"$source_dir/build/imx93evk-7.4"}
mkdir -p -- "$build_dir"
build_dir=$(cd -- "$build_dir" && pwd)

export ARCH=arm64
export CROSS_COMPILE=${CROSS_COMPILE:-aarch64-linux-gnu-}
jobs=${JOBS:-$(nproc)}
cd -- "$source_dir"
# LLVM tools support compact RELR relocations with the GCC cross compiler.
make_args=(O="$build_dir" LD=ld.lld NM=llvm-nm OBJCOPY=llvm-objcopy)

if [[ ! -f "$build_dir/.config" ]]; then
	make "${make_args[@]}" defconfig imx93evk.config \
		2>&1 | tee "$build_dir/configure.log"
fi

build() {
	if (( $# )); then
		make "${make_args[@]}" -j"$jobs" "$@"
		return
	fi

	# Each DTB goal recurses independently; overlays share base DTB inputs.
	# Serialize the goals so concurrent sub-makes cannot overwrite inputs.
	local dtb
	for dtb in \
		imx93-11x11-evk \
		imx93-11x11-evk-i3c \
		imx93-11x11-evk-i3c-pure \
		imx93-11x11-evk-dy1212w-4856 \
		imx93-11x11-evk-mqs \
		imx93-14x14-evk \
		imx93-14x14-evk-mqs; do
		make "${make_args[@]}" -j"$jobs" "freescale/$dtb.dtb"
	done
	make "${make_args[@]}" -j"$jobs" Image modules
}

build "$@" 2>&1 | tee "$build_dir/build.log"
printf '\nBuild output: %s\n' "$build_dir"
