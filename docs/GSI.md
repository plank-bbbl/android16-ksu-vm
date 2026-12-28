# Android 16 GSI on QEMU virt: honest status

This repo builds a **real GKI kernel with real KernelSU built in**
(`CONFIG_KSU=y`, tiann/KernelSU pinned, kprobe hooks, manager package
`me.weishu.kernelsu`). That part is verified by booting the kernel on
QEMU `virt`/aarch64 and grepping the serial log for
`welcome to KernelSU version ...`.

A GSI `system.img` alone does **not** boot to the Android desktop on
bare QEMU virt. Android also needs, from a vendor/device build:

- first-stage init ramdisk (`init` + `fstab` + kernel modules),
- vendor partition / vendor ramdisk with HALs (graphics, audio, sensors),
- vbmeta / AVB chain, `bootconfig`, device tree overlays.

That is what Cuttlefish / Android Emulator (ranchu/goldfish) images ship.
So `scripts/fetch-gsi.sh` + `SYSTEM_IMG=... scripts/run-qemu.sh` is the
wiring for experimenting (system on virtio-blk, data on virtio-blk,
virtio-gpu/tablet/keyboard/net), not a verified desktop boot.

Practical next steps to a desktop, in order:

1. Boot an Android Emulator arm64 system image (google_apis) or a
   Cuttlefish image set with this kernel replacing `kernel-ranchu`,
   on `-machine virt` with virtio devices instead of goldfish ones.
2. Or build a minimal AOSP `generic_arm64` / `aosp_arm64` product with
   this kernel and a virtio vendor ramdisk.
3. Then install the KernelSU manager APK inside the guest; with
   `CONFIG_KSU_DEBUG=y` (this VM build) `allow_shell` is on, so
   `adb shell su` is expected to work once adbd is up. Debug mode is
   for the VM only, do not flash this kernel on a daily phone.

Speed: on an x86 host this is TCG emulation of aarch64, expect minutes
to boot Android userspace. On an arm64 host/phone use `KVM=1` where
available; most phones do not expose /dev/kvm to apps, so on-phone
full-system Android 16 will be slow. That is the price of a real
kernel + real KernelSU versus userspace emulation (AEmulator).
