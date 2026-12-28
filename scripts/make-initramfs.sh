#!/usr/bin/env bash
# Tiny busybox initramfs: proves kernel boot + KernelSU init on QEMU virt.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/out/initramfs.cpio.gz}"
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
mkdir -p "$DIR"/{bin,proc,sys,dev,tmp,data}
if [ -n "${BUSYBOX:-}" ]; then
  cp "$BUSYBOX" "$DIR/bin/busybox"
else
  # Debian busybox-static arm64 (aarch64, static). Pinned version.
  DEB=busybox-static_1.37.0-6+b10_arm64.deb
  curl -fsSL -o "$DIR/bb.deb" "https://deb.debian.org/debian/pool/main/b/busybox/$DEB"
  mkdir -p "$DIR/bb" && dpkg-deb -x "$DIR/bb.deb" "$DIR/bb"
  cp "$DIR/bb/usr/bin/busybox" "$DIR/bin/busybox"
  rm -rf "$DIR/bb" "$DIR/bb.deb"
fi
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
if command -v cpio >/dev/null; then
  (cd "$DIR" && find . | cpio -o -H newc 2>/dev/null | gzip -9 > "$OUT")
else
  # Minimal newc cpio writer fallback (no cpio package needed)
  python3 - "$DIR" "$OUT" <<'PY'
import gzip, os, sys
root, out = sys.argv[1], sys.argv[2]
def entry(name, mode, data=b"", ino=[1]):
    ino[0] += 1
    fields = [ino[0], mode, 0, 0, 1, 0, len(data), 0, 0, 0, 0, len(name)+1, 0]
    hdr = b"070701" + b"".join(b"%08x" % f for f in fields)
    blob = hdr + name.encode() + b"\0"
    blob += b"\0" * ((4 - len(blob) % 4) % 4)
    blob += data
    blob += b"\0" * ((4 - len(data) % 4) % 4)
    return blob
chunks = []
for dirpath, dirnames, filenames in os.walk(root):
    for n in sorted(dirnames + filenames):
        p = os.path.join(dirpath, n)
        rel = os.path.relpath(p, root)
        st = os.lstat(p)
        if os.path.islink(p):
            chunks.append(entry(rel, 0o120777, os.readlink(p).encode()))
        elif os.path.isdir(p):
            chunks.append(entry(rel, 0o040755))
        else:
            mode = 0o100755 if st.st_mode & 0o111 else 0o100644
            chunks.append(entry(rel, mode, open(p, "rb").read()))
chunks.append(entry("TRAILER!!!", 0))
with gzip.open(out, "wb", compresslevel=9) as f:
    f.write(b"".join(chunks))
PY
fi
SIZE=$(stat -c%s "$OUT")
echo "initramfs: $OUT $SIZE bytes"
[ "$SIZE" -gt 100000 ] || { echo "initramfs too small, busybox missing?"; exit 1; }
