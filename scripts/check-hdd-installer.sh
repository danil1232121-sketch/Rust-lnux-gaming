#!/usr/bin/env bash
set -Eeuo pipefail

DIR="${1:-dist/boot-from-hdd}"
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ -s "$DIR/vmlinuz" ]] || fail "hd-media kernel is missing: $DIR/vmlinuz"
[[ -s "$DIR/initrd.gz" ]] || fail "hd-media initrd is missing: $DIR/initrd.gz"
[[ -s "$DIR/grub.cfg" ]] || fail "GRUB2 entry is missing: $DIR/grub.cfg"
gzip -t "$DIR/initrd.gz" || fail "hd-media initrd.gz is corrupt."
grep -Fq 'search --no-floppy --file --set=root /RustLinux-E625-amd64.iso' "$DIR/grub.cfg" || fail 'GRUB2 config does not locate the ISO on the internal disk.'
grep -Fq 'linux /boot-from-hdd/vmlinuz' "$DIR/grub.cfg" || fail 'GRUB2 config does not load the hd-media kernel.'
grep -Fq 'initrd /boot-from-hdd/initrd.gz' "$DIR/grub.cfg" || fail 'GRUB2 config does not load the hd-media initrd.'
printf '%s\n' 'Internal-disk hd-media boot kit checks passed.'
