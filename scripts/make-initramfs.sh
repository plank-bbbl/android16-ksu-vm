#!/usr/bin/env bash
# Tiny busybox initramfs: proves kernel boot + KernelSU init on QEMU virt.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/out/initramfs.cpio.gz}"
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
mkdir -p "$DIR"/{bin,proc,sys,dev,tmp,data}
if [ -n "${BUSYBOX:-}" ]; then cp "$BUSYBOX" "$DIR/bin/busybox";
else curl -fsSL -o "$DIR/bin/busybox" \
  https://busybox.net/downloads/binaries/1.31.0-defconfig-multiarch-musl/busybox-armv8l; fi
chmod +x "$DIR/bin/busybox"
for a in sh mount umount echo cat grep ls uname dmesg zcat poweroff sleep id; do
  ln -s busybox "$DIR/bin/$a"; done
cat > "$DIR/init" <<'INIT'
#!/bin/sh
export PATH=/bin
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev 2>/dev/null
echo "ANDROID16_KSU_VM_INIT"
uname -a
cat /proc/cmdline
echo "--- KernelSU dmesg ---"
dmesg | grep -i kernelsu || echo "NO_KERNELSU_IN_DMESG"
echo "--- config ---"
zcat /proc/config.gz 2>/dev/null | grep -E '^CONFIG_(KSU|KSU_DEBUG)=' || echo "NO_CONFIG_GZ"
ls -l /dev/binder* /dev/ashmem 2>&1
id
echo "KSU_VM_TEST_DONE"
poweroff -f
INIT
chmod +x "$DIR/init"
mkdir -p "$(dirname "$OUT")"
(cd "$DIR" && find . | cpio -o -H newc 2>/dev/null | gzip -9 > "$OUT")
ls -lh "$OUT"
