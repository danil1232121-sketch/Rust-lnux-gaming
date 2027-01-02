#!/usr/bin/env bash
set -Eeuo pipefail

ISO="${1:-dist/RustLinux-E625-amd64.iso}"
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ -s "$ISO" ]] || fail "ISO is missing or empty: $ISO"
command -v xorriso >/dev/null 2>&1 || fail 'xorriso is required.'
command -v sha256sum >/dev/null 2>&1 || fail 'sha256sum is required.'

printf '%s\n' '=== ISO file ==='
stat -c 'Size: %s bytes' "$ISO"
sha256sum "$ISO"

printf '%s\n' '=== El Torito boot catalog ==='
REPORT="$(xorriso -indev "$ISO" -report_el_torito plain 2>&1)" || {
  printf '%s\n' "$REPORT" >&2
  fail 'xorriso could not read the El Torito boot catalog.'
}
printf '%s\n' "$REPORT"
printf '%s\n' "$REPORT" | grep -Eiq 'BIOS' || fail 'No BIOS El Torito boot entry was found.'

find_iso_path() {
  local name="$1" output
  # xorriso's -find uses -exec actions; -print is not a supported action.
  output="$(xorriso -indev "$ISO" -find / -name "$name" -exec lsdl 2>&1)" || {
    printf '%s\n' "$output" >&2
    fail "Could not inspect ISO for $name."
  }
  printf '%s\n' "$output"
  printf '%s\n' "$output" | grep -Fq "/$name" || fail "Required live-boot file is missing: $name"
}

printf '%s\n' '=== Live system payload ==='
find_iso_path filesystem.squashfs
find_iso_path vmlinuz
find_iso_path initrd.img

find_iso_exact_path() {
  local expected="$1" parent name output
  parent="${expected%/*}"
  name="${expected##*/}"
  output="$(xorriso -indev "$ISO" -find "$parent" -name "$name" -exec lsdl 2>&1)" || {
    printf '%s\n' "$output" >&2
    fail "Could not inspect ISO for $expected."
  }
  printf '%s\n' "$output"
  printf '%s\n' "$output" | grep -Fq "$expected" || fail "Required Debian installer file is missing: $expected"
}

printf '%s\n' '=== Debian Live Installer ==='
find_iso_exact_path /live/vmlinuz
find_iso_exact_path /live/initrd.img
find_iso_exact_path /install/vmlinuz
find_iso_exact_path /install/initrd.gz
find_iso_exact_path /install/gtk/vmlinuz
find_iso_exact_path /install/gtk/initrd.gz

printf '%s\n' 'ISO structural and installer checks passed.'
