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
apt-get install -y live-build debootstrap squashfs-tools xorriso dosfstools mtools rsync curl ca-certificates build-essential cargo rustc zip || fail 'Could not install build dependencies.'
# Debian live-build in Ubuntu's archive looks for Contents at the suite root,
# but Debian publishes it under the component directory (main/).
python3 - <<'PY'
from pathlib import Path
p = Path("/usr/lib/live/build/lb_chroot_linux-image")
if not p.is_file():
    raise SystemExit(f"live-build helper not found: {p}")
s = p.read_text()
changed = 0
for suite in ("LB_PARENT_DISTRIBUTION", "LB_DISTRIBUTION"):
    old = f"/dists/\u0024{{{suite}}}/Contents-"
    new = f"/dists/\u0024{{{suite}}}/main/Contents-"
    if old in s:
        s = s.replace(old, new)
        changed += 1
if changed == 0:
    raise SystemExit("Could not find expected Contents URL patterns; refusing an unsafe patch")
p.write_text(s)
print(f"Patched {changed} live-build Contents URL pattern(s)")
PY
lb clean --purge || true
# Debian 13 (trixie) uses the trixie-security suite, not the obsolete trixie/updates path.
lb config --mode debian --distribution trixie --security false --architectures amd64 --binary-images iso-hybrid --archive-areas 'main contrib non-free non-free-firmware' --debian-installer live --bootappend-live 'boot=live components username=user hostname=rustlinux quiet' --iso-application 'RustLinux E625' --iso-volume 'RUSTLINUX_E625' --apt-recommends false
lb build
ISO="$(find "$ROOT" -maxdepth 1 -type f -name '*.iso' -print -quit)"
[[ -n "$ISO" ]] || fail 'live-build completed but did not produce an ISO.'
mkdir -p "$ROOT/dist"
cp "$ISO" "$ROOT/dist/RustLinux-E625-amd64.iso"
(cd "$ROOT/dist" && sha256sum RustLinux-E625-amd64.iso > SHA256SUMS.txt && zip -9 -j RustLinux-E625-amd64.zip RustLinux-E625-amd64.iso SHA256SUMS.txt)
printf 'SUCCESS: %s\n' "$ROOT/dist/RustLinux-E625-amd64.zip"
