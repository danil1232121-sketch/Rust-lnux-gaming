#!/usr/bin/env bash
set -Eeuo pipefail

ISO="${1:-dist/RustLinux-E625-amd64.iso}"
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ -s "$ISO" ]] || fail "ISO is missing or empty: $ISO"
command -v unsquashfs >/dev/null 2>&1 || fail 'unsquashfs is required (install squashfs-tools).'
command -v xorriso >/dev/null 2>&1 || fail 'xorriso is required to extract the live filesystem from the ISO.'

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
ROOTFS="$tmp/filesystem.squashfs"

printf '%s\n' '=== Extracting live filesystem from ISO ==='
if ! xorriso -osirrox on -indev "$ISO" -extract /live/filesystem.squashfs "$ROOTFS" >"$tmp/xorriso.log" 2>&1; then
  cat "$tmp/xorriso.log" >&2
  fail 'Could not extract /live/filesystem.squashfs from the ISO.'
fi
[[ -s "$ROOTFS" ]] || fail 'Extracted filesystem.squashfs is missing or empty.'

printf '%s\n' '=== Inspecting installed packages inside live filesystem ==='
unsquashfs -cat "$ROOTFS" /var/lib/dpkg/status > "$tmp/status" || fail 'Could not read /var/lib/dpkg/status from the extracted live filesystem.'

required=(
  live-boot
  lxde-core
  lightdm
  network-manager
  zram-tools
  dosbox
  scummvm
  wine
  winetricks
)
for package in "${required[@]}"; do
  if ! awk -v package="$package" '
    BEGIN { RS=""; FS="\n"; found=0 }
    {
      name=""; status=""
      for (i=1; i<=NF; i++) {
        if ($i ~ /^Package: /) { name=substr($i,10) }
        if ($i ~ /^Status: /) { status=substr($i,9) }
      }
      if (name == package && status == "install ok installed") found=1
    }
    END { exit(found ? 0 : 1) }
  ' "$tmp/status"; then
    fail "Required package is not installed in the ISO: $package"
  fi
  printf 'OK: %s\n' "$package"
done

printf '%s\n' '=== RustLinux diagnostic utility ==='
FILES="$(unsquashfs -ll "$ROOTFS" 2>/dev/null)" || fail 'Could not list extracted live filesystem contents.'
printf '%s\n' "$FILES" | grep -Fq 'usr/local/bin/rustlinux-info' || fail 'rustlinux-info executable is missing from the ISO.'
printf '%s\n' 'OK: /usr/local/bin/rustlinux-info'
printf '%s\n' 'Live filesystem checks passed.'
