# Build and test notes

- Base: Debian 13 Trixie Live, amd64.
- Desktop: LXDE / Openbox / LightDM.
- Kernel: Debian kernel and firmware packages.
- Memory target: 4 GB; ZRAM is configured as compressed swap.
- Gaming: DOSBox, ScummVM, Wine and Winetricks; no guarantee every title works.
- Build prerequisites: Debian/Ubuntu amd64, root access, internet, and at least
  20 GB free disk space.

The ISO must be boot-tested in QEMU and then on the actual laptop in Live mode.
Verify Wi-Fi, graphics, audio, suspend and battery behavior. Do not repartition
or install until a backup exists and the installation target is explicitly chosen.

GitHub Actions builds on an Ubuntu 24.04 runner and uploads the ISO, ZIP and
checksum as an artifact. An artifact exists only after a successful workflow run.
