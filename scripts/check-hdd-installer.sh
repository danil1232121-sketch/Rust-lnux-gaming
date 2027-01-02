#!/usr/bin/env bash
set -Eeuo pipefail

DIR="dist/boot-from-hdd"
if [[ $# -ge 1 ]]; then DIR="$1"; fi
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ -s "$DIR/grub.cfg" ]] || fail "GRUB2 entry is missing: $DIR/grub.cfg"
grep -Fq 'insmod loopback' "$DIR/grub.cfg" || fail 'GRUB2 config does not load loopback module.'
grep -Fq 'insmod iso9660' "$DIR/grub.cfg" || fail 'GRUB2 config does not load ISO9660 module.'
grep -Fq 'insmod ntfs' "$DIR/grub.cfg" || fail 'GRUB2 config does not load NTFS module.'
grep -Fq 'search --no-floppy --file --set=root /RustLinux-E625-amd64.iso' "$DIR/grub.cfg" || fail 'GRUB2 config does not locate the ISO on the internal disk.'
grep -Fq 'loopback loop /RustLinux-E625-amd64.iso' "$DIR/grub.cfg" || fail 'GRUB2 config does not loopback-mount the Live ISO.'
grep -Fq 'linux (loop)/live/vmlinuz boot=live components findiso=/RustLinux-E625-amd64.iso' "$DIR/grub.cfg" || fail 'GRUB2 config does not boot the Live kernel with findiso.'
grep -Fq 'initrd (loop)/live/initrd.img' "$DIR/grub.cfg" || fail 'GRUB2 config does not load the Live initrd.'
printf '%s\n' 'Internal-disk Live ISO GRUB2 boot entry checks passed.'
