#!/usr/bin/env bash
set -euo pipefail
ISO="${1:-dist/RustLinux-E625-amd64.iso}"
[[ -f "$ISO" ]] || { echo "ISO not found: $ISO" >&2; exit 1; }
command -v xorriso >/dev/null || { echo 'Install xorriso to inspect the ISO.' >&2; exit 1; }
command -v sha256sum >/dev/null || { echo 'sha256sum is required.' >&2; exit 1; }
stat -c 'Size: %s bytes' "$ISO"
sha256sum "$ISO"
xorriso -indev "$ISO" -toc
