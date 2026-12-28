#!/usr/bin/env bash
# QEMU full-system virt/aarch64. No KVM needed (TCG); on arm64 host add KVM=1.
# Usage:
#   scripts/run-qemu.sh                 # kernel + initramfs smoke test
#   SYSTEM_IMG=system.img DATA_IMG=data.img scripts/run-qemu.sh   # GSI attempt
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KERNEL="${KERNEL:-$ROOT/out/Image}"
INITRD="${INITRD:-$ROOT/out/initramfs.cpio.gz}"
MEM="${MEM:-4096}"; SMP="${SMP:-4}"
QEMU="${QEMU:-qemu-system-aarch64}"
ARGS=(-machine virt -cpu cortex-a72 -m "$MEM" -smp "$SMP"
      -kernel "$KERNEL" -nographic
      -append "console=ttyAMA0 earlycon=pl011,0x09000000 androidboot.hardware=ranchu androidboot.selinux=permissive loglevel=7"
      -netdev user,id=net0,hostfwd=tcp::5555-:5555
      -device virtio-net-pci,netdev=net0,romfile=
      -device virtio-rng-pci
      -device virtio-gpu-pci
      -device virtio-tablet-pci -device virtio-keyboard-pci)
[ "${KVM:-0}" = 1 ] && ARGS=(-machine virt,accel=kvm -cpu host "${ARGS[@]:2}")
if [ -n "${SYSTEM_IMG:-}" ]; then
  ARGS+=(-drive file="$SYSTEM_IMG",format=raw,if=none,id=system,readonly=on
         -device virtio-blk-pci,drive=system)
  # GSI needs an Android init ramdisk/vendor to reach desktop; see docs/GSI.md.
  [ -n "${VENDOR_RAMDISK:-}" ] && INITRD="$VENDOR_RAMDISK"
fi
if [ -n "${DATA_IMG:-}" ]; then
  [ -f "$DATA_IMG" ] || qemu-img create -f raw "$DATA_IMG" 8G
  ARGS+=(-drive file="$DATA_IMG",format=raw,if=none,id=data
         -device virtio-blk-pci,drive=data)
fi
[ -f "$INITRD" ] && ARGS+=(-initrd "$INITRD")
exec "$QEMU" "${ARGS[@]}"
