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
apt-get install -y live-build debootstrap squashfs-tools xorriso dosfstools mtools rsync curl ca-certificates build-essential cargo rustc zip isolinux syslinux-common librsvg2-bin || fail 'Could not install build dependencies.'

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
roots = (Path("/usr/share/live/build"), Path("/usr/lib/live/build"))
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
        for pattern in contents_patterns:
            s = s.replace(pattern, pattern.replace("/Contents-", "/main/Contents-"))
        if s != original:
            contents_changed += 1
        for before, after in rsvg_patterns.items():
            if before in s:
                s = s.replace(before, after)
                rsvg_changed += 1
        if s != original:
            p.write_text(s)
if contents_changed == 0:
    raise SystemExit("Could not locate live-build Contents URL implementation; refusing to continue")
if rsvg_changed == 0:
    raise SystemExit("Could not patch legacy rsvg invocation in live-build; refusing to continue")
print(f"Patched {contents_changed} Contents URL file(s) and {rsvg_changed} legacy rsvg command(s)")
PY


# Debian 13 live-build opens binary/isolinux/bootlogo from inside its
# syslinux helper. Create the parent at the exact point of redirection,
# using the helper's current working directory (not the caller's directory).
python3 - <<'PY'
from pathlib import Path
p = Path("/usr/lib/live/build/lb_binary_syslinux")
if not p.is_file():
    raise SystemExit(f"live-build syslinux helper not found: {p}")
lines = p.read_text().splitlines()
hits = [i for i, line in enumerate(lines) if "bootlogo" in line and ">" in line]
if not hits:
    raise SystemExit("Could not locate bootlogo output redirection in lb_binary_syslinux")
for i in reversed(hits):
    if i == 0 or "mkdir -p binary/isolinux" not in lines[i-1]:
        lines.insert(i, 'mkdir -p binary/isolinux')
p.write_text("\\n".join(lines) + "\\n")
print(f"Patched {len(hits)} bootlogo redirection(s) in {p}")
PY

lb clean --purge || true
lb config --mode debian --distribution trixie --security false --initsystem systemd --architectures amd64 --binary-images iso-hybrid --archive-areas 'main contrib non-free non-free-firmware' --debian-installer false --bootappend-live 'boot=live components username=user hostname=rustlinux quiet' --iso-application 'RustLinux E625' --iso-volume 'RUSTLINUX_E625' --apt-recommends false

# Resolve both bootloader files before copying the theme.
ISOLINUX_BIN="$(dpkg -L isolinux | grep -m1 'isolinux.bin' || true)"
VESAMENU="$(dpkg -L syslinux-common | grep -m1 'vesamenu.c32' || true)"
[[ -n "$ISOLINUX_BIN" && -r "$ISOLINUX_BIN" ]] || fail 'isolinux package did not provide isolinux.bin.'
[[ -n "$VESAMENU" && -r "$VESAMENU" ]] || fail 'syslinux-common package did not provide vesamenu.c32.'
THEME_SOURCE="/usr/share/live/build/bootloaders/isolinux"
[[ -d "$THEME_SOURCE" ]] || fail "live-build ISOLINUX theme is missing: $THEME_SOURCE"
mkdir -p config/bootloaders/isolinux
cp -a "$THEME_SOURCE/." config/bootloaders/isolinux/
# Replace theme symlinks with real files from the installed packages.
rm -f config/bootloaders/isolinux/isolinux.bin config/bootloaders/isolinux/vesamenu.c32
cp -L "$ISOLINUX_BIN" config/bootloaders/isolinux/isolinux.bin
cp -L "$VESAMENU" config/bootloaders/isolinux/vesamenu.c32
[[ -s config/bootloaders/isolinux/isolinux.bin ]] || fail 'ISOLINUX boot sector file is empty.'
[[ -s config/bootloaders/isolinux/vesamenu.c32 ]] || fail 'ISOLINUX menu module is empty.'

# Run live-build in explicit phases so the compatibility command exists in the
# target chroot before the binary/syslinux stage invokes it.
lb bootstrap
lb chroot
[[ -x chroot/usr/bin/rsvg-convert ]] || fail 'librsvg2-bin is missing from the target chroot.'
ln -sf /usr/bin/rsvg-convert chroot/usr/bin/rsvg
[[ -x chroot/usr/bin/rsvg ]] || fail 'Could not create rsvg inside the target chroot.'
# live-build's syslinux stage redirects bootlogo before ensuring its parent exists.
# Create the output directory explicitly so the shell redirection cannot fail.
mkdir -p binary/isolinux
[[ -d binary/isolinux ]] || fail 'Could not create binary/isolinux for the syslinux stage.'
lb binary
ISO="$(find "$ROOT" -maxdepth 1 -type f -name '*.iso' -print -quit)"
[[ -n "$ISO" ]] || fail 'live-build completed but did not produce an ISO.'
mkdir -p "$ROOT/dist"
cp "$ISO" "$ROOT/dist/RustLinux-E625-amd64.iso"
(cd "$ROOT/dist" && sha256sum RustLinux-E625-amd64.iso > SHA256SUMS.txt && zip -9 -j RustLinux-E625-amd64.zip RustLinux-E625-amd64.iso SHA256SUMS.txt)
printf 'SUCCESS: %s\n' "$ROOT/dist/RustLinux-E625-amd64.zip"
