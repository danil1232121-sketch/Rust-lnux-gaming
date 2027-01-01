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
apt-get install -y live-build debootstrap squashfs-tools xorriso dosfstools mtools rsync curl ca-certificates build-essential cargo rustc zip isolinux syslinux-common || fail 'Could not install build dependencies.'
# Debian live-build in Ubuntu's archive looks for Contents at the suite root,
# but Debian publishes it under the component directory (main/). Patch the
# implementation script, not the thin /usr/lib/live/build wrapper.
python3 - <<'PY'
from pathlib import Path
roots = (Path("/usr/share/live/build"), Path("/usr/lib/live/build"))
patterns = (
    "/dists/${LB_PARENT_DISTRIBUTION}/Contents-",
    "/dists/${LB_DISTRIBUTION}/Contents-",
)
changed = 0
for root in roots:
    if not root.exists():
        continue
    for p in root.rglob("*"):
        if not p.is_file():
            continue
        try:
            s = p.read_text()
        except (UnicodeDecodeError, OSError):
            continue
        original = s
        for pattern in patterns:
            s = s.replace(pattern, pattern.replace("/Contents-", "/main/Contents-"))
        if s != original:
            p.write_text(s)
            changed += 1
if changed == 0:
    raise SystemExit("Could not locate live-build Contents URL implementation; refusing to continue")
print(f"Patched {changed} live-build implementation file(s)")
PY
lb clean --purge || true
# Debian 13 (trixie) uses the trixie-security suite, not the obsolete trixie/updates path.
lb config --mode debian --distribution trixie --security false --initsystem systemd --architectures amd64 --binary-images iso-hybrid --archive-areas 'main contrib non-free non-free-firmware' --debian-installer false --bootappend-live 'boot=live components username=user hostname=rustlinux quiet' --iso-application 'RustLinux E625' --iso-volume 'RUSTLINUX_E625' --apt-recommends false
# Build a local ISOLINUX theme from dereferenced package files. The packaged
# theme contains absolute symlinks which break when live-build copies it into
# the chroot; local regular files avoid the host-path resolution failure.
ISOLINUX_BIN="$(dpkg -L isolinux | grep -m1 'isolinux.bin' || true)"
[[ -n "$ISOLINUX_BIN" && -r "$ISOLINUX_BIN" ]] || fail 'isolinux package did not provide isolinux.bin.'
[[ -n "$VESAMENU" && -r "$VESAMENU" ]] || fail 'syslinux-common package did not provide vesamenu.c32.'
THEME_SOURCE="/usr/share/live/build/bootloaders/isolinux"
[[ -d "$THEME_SOURCE" ]] || fail "live-build ISOLINUX theme is missing: $THEME_SOURCE"
mkdir -p config/bootloaders/isolinux
cp -aL "$THEME_SOURCE/." config/bootloaders/isolinux/
cp -L "$ISOLINUX_BIN" config/bootloaders/isolinux/isolinux.bin
cp -L "$VESAMENU" config/bootloaders/isolinux/vesamenu.c32
[[ -s config/bootloaders/isolinux/isolinux.bin ]] || fail 'ISOLINUX boot sector file is empty.'
[[ -s config/bootloaders/isolinux/vesamenu.c32 ]] || fail 'ISOLINUX menu module is empty.'
lb build
ISO="$(find "$ROOT" -maxdepth 1 -type f -name '*.iso' -print -quit)"
[[ -n "$ISO" ]] || fail 'live-build completed but did not produce an ISO.'
mkdir -p "$ROOT/dist"
cp "$ISO" "$ROOT/dist/RustLinux-E625-amd64.iso"
(cd "$ROOT/dist" && sha256sum RustLinux-E625-amd64.iso > SHA256SUMS.txt && zip -9 -j RustLinux-E625-amd64.zip RustLinux-E625-amd64.iso SHA256SUMS.txt)
printf 'SUCCESS: %s\n' "$ROOT/dist/RustLinux-E625-amd64.zip"
 || true)"
VESAMENU="$(dpkg -L syslinux-common | grep -m1 'vesamenu.c32' || true)"
[[ -n "$ISOLINUX_BIN" && -r "$ISOLINUX_BIN" ]] || fail 'isolinux package did not provide isolinux.bin.'
[[ -n "$VESAMENU" && -r "$VESAMENU" ]] || fail 'syslinux-common package did not provide vesamenu.c32.'
THEME_SOURCE="/usr/share/live/build/bootloaders/isolinux"
[[ -d "$THEME_SOURCE" ]] || fail "live-build ISOLINUX theme is missing: $THEME_SOURCE"
mkdir -p config/bootloaders/isolinux
cp -aL "$THEME_SOURCE/." config/bootloaders/isolinux/
cp -L "$ISOLINUX_BIN" config/bootloaders/isolinux/isolinux.bin
cp -L "$VESAMENU" config/bootloaders/isolinux/vesamenu.c32
[[ -s config/bootloaders/isolinux/isolinux.bin ]] || fail 'ISOLINUX boot sector file is empty.'
[[ -s config/bootloaders/isolinux/vesamenu.c32 ]] || fail 'ISOLINUX menu module is empty.'
lb build
ISO="$(find "$ROOT" -maxdepth 1 -type f -name '*.iso' -print -quit)"
[[ -n "$ISO" ]] || fail 'live-build completed but did not produce an ISO.'
mkdir -p "$ROOT/dist"
cp "$ISO" "$ROOT/dist/RustLinux-E625-amd64.iso"
(cd "$ROOT/dist" && sha256sum RustLinux-E625-amd64.iso > SHA256SUMS.txt && zip -9 -j RustLinux-E625-amd64.zip RustLinux-E625-amd64.iso SHA256SUMS.txt)
printf 'SUCCESS: %s\n' "$ROOT/dist/RustLinux-E625-amd64.zip"
 || true)"
[[ -n "$ISOLINUX_BIN" && -r "$ISOLINUX_BIN" ]] || fail 'isolinux package did not provide isolinux.bin.'
[[ -n "$VESAMENU" && -r "$VESAMENU" ]] || fail 'syslinux-common package did not provide vesamenu.c32.'
THEME_SOURCE="/usr/share/live/build/bootloaders/isolinux"
[[ -d "$THEME_SOURCE" ]] || fail "live-build ISOLINUX theme is missing: $THEME_SOURCE"
mkdir -p config/bootloaders/isolinux
cp -aL "$THEME_SOURCE/." config/bootloaders/isolinux/
cp -L "$ISOLINUX_BIN" config/bootloaders/isolinux/isolinux.bin
cp -L "$VESAMENU" config/bootloaders/isolinux/vesamenu.c32
[[ -s config/bootloaders/isolinux/isolinux.bin ]] || fail 'ISOLINUX boot sector file is empty.'
[[ -s config/bootloaders/isolinux/vesamenu.c32 ]] || fail 'ISOLINUX menu module is empty.'
lb build
ISO="$(find "$ROOT" -maxdepth 1 -type f -name '*.iso' -print -quit)"
[[ -n "$ISO" ]] || fail 'live-build completed but did not produce an ISO.'
mkdir -p "$ROOT/dist"
cp "$ISO" "$ROOT/dist/RustLinux-E625-amd64.iso"
(cd "$ROOT/dist" && sha256sum RustLinux-E625-amd64.iso > SHA256SUMS.txt && zip -9 -j RustLinux-E625-amd64.zip RustLinux-E625-amd64.iso SHA256SUMS.txt)
printf 'SUCCESS: %s\n' "$ROOT/dist/RustLinux-E625-amd64.zip"
