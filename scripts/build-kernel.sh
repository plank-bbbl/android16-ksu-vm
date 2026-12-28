#!/usr/bin/env bash
# Build GKI kernel (android16-6.12) + real KernelSU built-in, for QEMU virt/aarch64.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${WORK:-$ROOT/work}"
KERNEL_BRANCH="${KERNEL_BRANCH:-android16-6.12}"
KSU_TAG="${KSU_TAG:-v3.3.2}"
JOBS="${JOBS:-$(nproc)}"
mkdir -p "$WORK" "$ROOT/out"

if [ ! -d "$WORK/common/.git" ]; then
  git clone --depth 1 --branch "$KERNEL_BRANCH" \
    https://android.googlesource.com/kernel/common "$WORK/common"
fi
cd "$WORK/common"
echo "kernel: $(git rev-parse --short HEAD) branch=$KERNEL_BRANCH"

# Integrate KernelSU pinned, same layout as upstream kernel/setup.sh
# (drivers/kernelsu symlink + Makefile/Kconfig entries), without curl|bash.
if [ ! -d "$WORK/KernelSU/.git" ]; then
  git clone --depth 1 --branch "$KSU_TAG" https://github.com/tiann/KernelSU "$WORK/KernelSU"
fi
ln -sfn ../../KernelSU/kernel drivers/kernelsu
grep -q 'kernelsu' drivers/Makefile || printf '\nobj-$(CONFIG_KSU) += kernelsu/\n' >> drivers/Makefile
grep -q 'drivers/kernelsu/Kconfig' drivers/Kconfig || \
  sed -i '/endmenu/i source "drivers/kernelsu/Kconfig"' drivers/Kconfig

export ARCH=arm64 SUBARCH=arm64
export LLVM=1 LLVM_IAS=1
export CLANG_TRIPLE=aarch64-linux-gnu-
export CROSS_COMPILE=aarch64-linux-gnu-
# KSU version stamp comes from its git history; shallow clone is fine.
make O=out gki_defconfig
scripts/kconfig/merge_config.sh -O out -m out/.config "$ROOT/config/ksu-vm.fragment"
make O=out olddefconfig
grep -E '^CONFIG_(KSU|KSU_DEBUG|KPROBES|VIRTIO_BLK|ANDROID_BINDER_IPC)=' out/.config
grep -qx 'CONFIG_KSU=y' out/.config || { echo 'CONFIG_KSU not enabled'; exit 1; }

# UAPI headers first so KernelSU preinit runner is built in.
make O=out headers_install >/dev/null
# KSU_KERNEL_DIR: with O=out, KSU's Kbuild derives a wrong relative
# include path from $(src); pin it to the real checkout.
make O=out -j"$JOBS" KSU_KERNEL_DIR="$WORK/KernelSU/kernel" Image Image.gz
cp out/arch/arm64/boot/Image "$ROOT/out/Image"
cp out/arch/arm64/boot/Image.gz "$ROOT/out/Image.gz"
cp out/.config "$ROOT/out/kernel.config"
cp out/System.map "$ROOT/out/System.map" 2>/dev/null || true
ls -lh "$ROOT/out"
sha256sum "$ROOT/out/Image" "$ROOT/out/Image.gz" | tee "$ROOT/out/SHA256SUMS"
strings "$ROOT/out/Image" | grep -m1 'welcome to KernelSU' || true
