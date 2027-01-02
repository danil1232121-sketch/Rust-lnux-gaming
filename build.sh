#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
[[ "$(dpkg --print-architecture 2>/dev/null || true)" == amd64 ]] || fail 'Build must run on Debian/Ubuntu amd64.'
[[ $EUID -eq 0 ]] || fail 'Run with sudo: sudo ./build.sh'
[[ -f config/package-lists/rustlinux.list.chroot ]] || fail 'Run this script from the complete RustLinux project.'
[[ -f config/hooks/normal/0100-rustlinux-info.hook.chroot ]] || fail 'Rust utility build hook is missing.'
export DEBIAN_FRONTEND=noninteractive
apt-get update || fail 'apt-get update failed. Check internet access and APT repositories, then rerun.'
apt-get install -y live-build debootstrap squashfs-tools xorriso dosfstools mtools rsync curl ca-certificates build-essential cargo rustc zip syslinux-utils syslinux-common isolinux librsvg2-bin cpio || fail 'Could not install build dependencies.'

# live-build calls the legacy `rsvg` executable; Debian 13 ships rsvg-convert.
RSVG_CONVERT="$(command -v rsvg-convert || true)"
[[ -n "$RSVG_CONVERT" && -x "$RSVG_CONVERT" ]] || fail 'librsvg2-bin did not provide rsvg-convert.'
# live-build invokes rsvg through a restricted PATH that includes /usr/bin, not /usr/local/bin.
ln -sf "$RSVG_CONVERT" /usr/bin/rsvg
ln -sf "$RSVG_CONVERT" /usr/local/bin/rsvg
[[ -x /usr/bin/rsvg ]] || fail 'Could not create /usr/bin/rsvg compatibility command.'
PATH="/usr/bin:/bin:$PATH"
export PATH
command -v rsvg >/dev/null 2>&1 || fail 'Could not create the rsvg compatibility command.'
rsvg --version

# Patch Debian/Ubuntu live-build's legacy rsvg invocation.  The old command
# passes splash.png as a second input; modern rsvg-convert requires -o output.
python3 - <<'PY'
from pathlib import Path
import re
import subprocess

listed = subprocess.run(
    ["dpkg-query", "-L", "live-build"],
    check=True, capture_output=True, text=True
).stdout.splitlines()
roots = (Path("/usr/share/live/build"), Path("/usr/lib/live/build"))
paths = {Path(p) for p in listed if p}
for root in roots:
    if root.exists():
        paths.update(p for p in root.rglob("*") if p.is_file())

contents_patterns = (
    "/dists/${LB_PARENT_DISTRIBUTION}/Contents-",
    "/dists/${LB_DISTRIBUTION}/Contents-",
)
rsvg_patterns = {
    'rsvg --format png --height 480 --width 640 splash.svg splash.png':
    'rsvg-convert --format png --height 480 --width 640 splash.svg -o splash.png',
    'rsvg --format png --height 480 --width 640 "${_TARGET}/splash.svg" "${_TARGET}/splash.png"':
    'rsvg-convert --format png --height 480 --width 640 "${_TARGET}/splash.svg" -o "${_TARGET}/splash.png"',
}

contents_changed = 0
rsvg_changed = 0
grub_refs_changed = 0
kernel_refs_changed = 0

for path in sorted(paths):
    try:
        if not path.is_file():
            continue
        text = path.read_text()
    except (UnicodeDecodeError, OSError):
        continue

    original = text
    for before in contents_patterns:
        if before in text:
            text = text.replace(before, before.replace("/Contents-", "/main/Contents-"))
    if text != original:
        contents_changed += 1

    rsvg_before = text
    for before, after in rsvg_patterns.items():
        text = text.replace(before, after)
    if text != rsvg_before:
        rsvg_changed += 1

    text, grub_count = re.subn(
        r'(?m)(DI_REQ_PACKAGES\s*=\s*["\'])lilo\s+grub(["\'])',
        r'\1grub-pc grub-efi-amd64\2',
        text,
    )
    if grub_count == 0:
        text, grub_count = re.subn(r'\blilo\s+grub\b', 'grub-pc', text)
    grub_refs_changed += grub_count

    text, kernel_count = re.subn(r'\blinux-image-2\.6-amd64\b', 'linux-image-amd64', text)
    kernel_refs_changed += kernel_count

    if text != original:
        try:
            path.write_text(text)
        except OSError as exc:
            raise SystemExit(f"Could not patch live-build file {path}: {exc}")

if contents_changed == 0:
    raise SystemExit("Could not locate live-build Contents URL implementation; refusing to continue")
if rsvg_changed == 0:
    raise SystemExit("Could not patch legacy rsvg invocation in live-build; refusing to continue")
if grub_refs_changed == 0:
    raise SystemExit("Could not locate obsolete lilo/grub installer package reference; refusing to continue")
if kernel_refs_changed == 0:
    raise SystemExit("Could not locate obsolete 2.6 installer kernel package reference; refusing to continue")

print(
    f"Patched {contents_changed} Contents URL file(s), "
    f"{rsvg_changed} legacy rsvg command(s), "
    f"{grub_refs_changed} obsolete lilo/grub reference(s), and "
    f"{kernel_refs_changed} obsolete 2.6 kernel reference(s)"
)
PY

# Ubuntu's live-build package does not ship Debian 13 (trixie) installer metadata.
# Import the matching official Debian debian-cd data package, verify its digest,
# and place only its Trixie metadata where live-build expects it.
DEBIAN_CD_TMP="$(mktemp -d)"
DEBIAN_CD_DEB="$DEBIAN_CD_TMP/debian-cd_3.2.2_all.deb"
DEBIAN_CD_SHA256="95d7bd69692fe9a2f4c839ec70b0a5af107e46516b370dc7d72282df85d1fe23"
if ! curl -fL --retry 3 --retry-delay 2 \
  "https://deb.debian.org/debian/pool/main/d/debian-cd/debian-cd_3.2.2_all.deb" \
  -o "$DEBIAN_CD_DEB"; then
  rm -rf "$DEBIAN_CD_TMP"
  fail 'Could not download official Debian Trixie installer metadata.'
fi
if ! printf '%s  %s\n' "$DEBIAN_CD_SHA256" "$DEBIAN_CD_DEB" | sha256sum --check --status; then
  rm -rf "$DEBIAN_CD_TMP"
  fail 'Debian installer metadata checksum verification failed.'
fi
if ! dpkg-deb -x "$DEBIAN_CD_DEB" "$DEBIAN_CD_TMP/extracted"; then
  rm -rf "$DEBIAN_CD_TMP"
  fail 'Could not extract Debian installer metadata package.'
fi
DEBIAN_CD_SOURCE="$DEBIAN_CD_TMP/extracted/usr/share/debian-cd/data/trixie"
DEBIAN_CD_TARGET="/usr/share/live/build/data/debian-cd/trixie"
[[ -s "$DEBIAN_CD_SOURCE/amd64_netinst_udeb_include" ]] || {
  rm -rf "$DEBIAN_CD_TMP"
  fail 'Official Debian package is missing the Trixie amd64 installer include list.'
}
install -d "$DEBIAN_CD_TARGET"
cp -a "$DEBIAN_CD_SOURCE/." "$DEBIAN_CD_TARGET/"
[[ -s "$DEBIAN_CD_TARGET/amd64_netinst_udeb_include" ]] || {
  rm -rf "$DEBIAN_CD_TMP"
  fail 'Could not install Trixie installer metadata for live-build.'
}
rm -rf "$DEBIAN_CD_TMP"
printf 'Prepared verified Debian Trixie installer metadata for live-build.\n'

lb clean --purge || true
lb config --mode debian --distribution trixie --security false --initsystem systemd --architectures amd64 --binary-images iso-hybrid --bootloader syslinux --archive-areas 'main contrib non-free non-free-firmware' --debian-installer live --debian-installer-gui true --win32-loader false --bootappend-live 'boot=live components username=user hostname=rustlinux quiet' --iso-application 'RustLinux E625' --iso-volume 'RUSTLINUX_E625' --apt-recommends false

# Run live-build in explicit phases so the compatibility command exists in the
# target chroot before binary generation.
lb bootstrap
# GitHub's contents API stores hook files as 0644; live-build only executes
# executable chroot hooks. Set the required mode explicitly before lb chroot.
HOOK="$ROOT/config/hooks/normal/0100-rustlinux-info.hook.chroot"
[[ -f "$HOOK" ]] || fail 'RustLinux chroot hook is missing.'
chmod 0755 "$HOOK"
[[ -x "$HOOK" ]] || fail 'RustLinux chroot hook is not executable.'
lb chroot
# Debian live-build's binary hook copies these exact host template paths
# into chroot/root/isolinux. Populate the source directory it actually reads;
# config/bootloaders is not consulted by this legacy hook.
BOOTDIR="/usr/share/live/build/bootloaders/isolinux"
[[ -d "$BOOTDIR" ]] || fail 'live-build ISOLINUX template directory is missing.'
for f in isolinux.bin vesamenu.c32; do
  case "$f" in
    isolinux.bin) candidates=(/usr/lib/ISOLINUX/isolinux.bin) ;;
    vesamenu.c32) candidates=(/usr/lib/syslinux/modules/bios/vesamenu.c32) ;;
  esac
  src=""
  for candidate in "${candidates[@]}"; do
    if [[ -e "$candidate" ]]; then src="$(readlink -f "$candidate")"; break; fi
  done
  [[ -n "$src" && -s "$src" ]] || fail "Missing host ISOLINUX boot file: $f"
  install -m 0644 "$src" "$BOOTDIR/$f"
  [[ -s "$BOOTDIR/$f" && ! -L "$BOOTDIR/$f" ]] || fail "ISOLINUX source file is not regular: $BOOTDIR/$f"
done
# Debian-mode live-build still unconditionally extracts binary/isolinux/bootlogo,
# but only Ubuntu mode creates it. Supply a valid empty newc archive: the
# modern ISOLINUX menu does not use gfxboot assets.
( cd "$(mktemp -d)" && printf '' | cpio -o -H newc --quiet > "$BOOTDIR/bootlogo" )
[[ -s "$BOOTDIR/bootlogo" ]] || fail 'Could not create the required empty ISOLINUX bootlogo archive.'
cpio -it < "$BOOTDIR/bootlogo" >/dev/null 2>&1 || fail 'Generated ISOLINUX bootlogo is not a valid cpio archive.'
[[ -x chroot/usr/bin/rsvg-convert ]] || fail 'librsvg2-bin is missing from the target chroot.'
ln -sf /usr/bin/rsvg-convert chroot/usr/bin/rsvg
[[ -x chroot/usr/bin/rsvg ]] || fail 'Could not create rsvg inside the target chroot.'

# Build the Rust diagnostic utility explicitly in the prepared target chroot.
# Do not rely solely on live-build hook discovery, which can vary by live-build version.
[[ -f chroot/usr/local/src/rustlinux-info/Cargo.toml ]] || fail 'RustLinux utility sources are missing from the target chroot.'
chroot "$ROOT/chroot" /bin/sh -ec '
  command -v cargo >/dev/null 2>&1 || { echo "ERROR: cargo is missing inside target chroot" >&2; exit 127; }
  cd /usr/local/src/rustlinux-info
  cargo build --release --offline
  install -D -m 0755 target/release/rustlinux-info /usr/local/bin/rustlinux-info
  test -x /usr/local/bin/rustlinux-info
'
[[ -x chroot/usr/local/bin/rustlinux-info ]] || fail 'RustLinux diagnostic utility was not installed into the target chroot.'
lb binary
ISO="$(find "$ROOT" -maxdepth 1 -type f -name '*.iso' -print -quit)"
[[ -n "$ISO" ]] || fail 'live-build completed but did not produce an ISO.'
mkdir -p "$ROOT/dist/boot-from-hdd"
cp "$ISO" "$ROOT/dist/RustLinux-E625-amd64.iso"

# GRUB2 boots the Live ISO itself from the internal disk. findiso= tells
# live-boot where to locate the ISO and mount its live filesystem.
cat > "$ROOT/dist/boot-from-hdd/grub.cfg" <<'GRUBCFG'
menuentry 'Start RustLinux E625 Live from internal disk (no USB)' {
    insmod part_msdos
    insmod part_gpt
    insmod ntfs
    insmod fat
    insmod ext2
    insmod loopback
    insmod iso9660
    search --no-floppy --file --set=root /RustLinux-E625-amd64.iso
    loopback loop /RustLinux-E625-amd64.iso
    linux (loop)/live/vmlinuz boot=live components findiso=/RustLinux-E625-amd64.iso username=user hostname=rustlinux quiet
    initrd (loop)/live/initrd.img
}
GRUBCFG

[[ -s "$ROOT/dist/boot-from-hdd/grub.cfg" ]] || fail 'Could not create GRUB2 internal-disk entry.'
(
  cd "$ROOT/dist"
  sha256sum RustLinux-E625-amd64.iso > SHA256SUMS.txt
  zip -9 -r RustLinux-E625-amd64.zip RustLinux-E625-amd64.iso SHA256SUMS.txt boot-from-hdd
)
printf 'SUCCESS: %s\n' "$ROOT/dist/RustLinux-E625-amd64.zip"
