# Build and test notes

- Base: Debian 13 Trixie Live, amd64.
- Desktop: LXDE / Openbox / LightDM.
- Kernel: Debian kernel and firmware packages.
- Memory target: 4 GB; ZRAM is configured as compressed swap.
- Gaming: DOSBox, ScummVM, Wine and Winetricks; no guarantee every title works.
- Build prerequisites: Debian/Ubuntu amd64, root access, internet, and at least
  25 GB free disk space.

The ISO includes Debian Installer in live mode and must be checked for installer files, then boot-tested in QEMU and on the actual laptop. No-USB HDD boot uses Debian hd-media kernel/initrd and an existing GRUB2 installation; LiberNT's native boot path remains unverified.
Verify Wi-Fi, graphics, audio, suspend and battery behavior. Do not repartition
or install until a backup exists and the installation target is explicitly chosen.

GitHub Actions builds on an Ubuntu 24.04 runner and uploads the ISO, ZIP and
checksum as an artifact. An artifact exists only after a successful workflow run.
