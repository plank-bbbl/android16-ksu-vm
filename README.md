# Android16 KSU VM

真 KernelSU，不是用户空间 shim。

GKI 内核 `android16-6.12`（kernel/common）集成
[tiann/KernelSU](https://github.com/tiann/KernelSU) `v3.3.2`，
`CONFIG_KSU=y` 内置进内核（不是 LKM、不是 su 脚本），
配 QEMU 全系统虚拟化 `-machine virt` / aarch64 跑 Android 16 GSI 方向。

## 和 AEmulator 版的区别

| | AEmulator 改版 | 本项目 |
|---|---|---|
| guest 内核 | 无，用户空间模拟 | 真 GKI 6.12 内核 |
| KSU | su shim 兼容 | 真 KernelSU，kprobe hook，管理器可识别 |
| 速度 | 快（原生 arm64） | 慢（QEMU TCG 全系统模拟） |
| KSU 模块 | 加载不了 | 内核层支持（需 guest 里装管理器+ksud） |

## 构建

GitHub Actions 自动编译（`.github/workflows/build.yml`）：

- 拉 `kernel/common` 分支 `android16-6.12`
- 固定版本集成 KernelSU（`drivers/kernelsu` 软链 + Makefile/Kconfig，
  与上游 `kernel/setup.sh` 相同布局，不用 `curl | bash`）
- `gki_defconfig` + `config/ksu-vm.fragment`
  （virtio-blk/net/gpu/input、PL011 串口、binder/binderfs、erofs/f2fs；
  Rust/KASAN/UBSAN 关掉以便普通 clang+lld 能编）
- clang 19 + lld，`make Image Image.gz`
- QEMU 冒烟测试：initramfs 启动，串口日志 grep
  `welcome to KernelSU` 和 `KSU_VM_TEST_DONE`，不过不发版
- 附带骨架 APK（导入内核 + 启动 QEMU 的壳，不含 QEMU 本体）

本地构建：

```sh
bash scripts/build-kernel.sh
bash scripts/make-initramfs.sh
bash scripts/run-qemu.sh          # 内核+initramfs 冒烟
```

## 跑 Android 16 GSI

```sh
GSI_URL=<Android 16 arm64 GSI zip 直链> bash scripts/fetch-gsi.sh
SYSTEM_IMG=images/system.img DATA_IMG=images/data.img bash scripts/run-qemu.sh
```

如实说明：GSI 的 `system.img` 单独在裸 QEMU virt 上进不了桌面，
还缺 vendor / first-stage init ramdisk / HAL（Cuttlefish、模拟器镜像
才有那套）。本仓库验证的是**真内核 + 真 KSU 在 QEMU virt 启动**；
GSI 桌面未验证，细节和下一步见 [docs/GSI.md](docs/GSI.md)。

`CONFIG_KSU_DEBUG=y` 是给虚拟机测试开的（`allow_shell` 开，
guest 里 `adb shell su` 预期可用），不要把这个内核刷到日常手机。

## Release 内容

- `Image` / `Image.gz`：GKI 6.12 + KernelSU 内核
- `kernel.config`：实际编译配置（查 `CONFIG_KSU=y`）
- `initramfs.cpio.gz`：busybox 冒烟 initramfs
- `android16-ksu-vm.apk`：启动器骨架（没真机实测）
- `qemu-smoke.log`：CI 里 QEMU 启动串口日志
- `SHA256SUMS`

## License

GPL-3.0。内核来自 AOSP kernel/common，KernelSU 来自 tiann/KernelSU，
各自版权归上游。© 2026 鈴木（本仓库脚本与配置）。
