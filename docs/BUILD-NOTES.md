# Build and test notes

- Base: Debian 13 Trixie Live, amd64, with Debian Installer live mode.
- Desktop: LXDE / Openbox / LightDM.
- Kernel: Debian kernel and firmware packages.
- Memory target: 4 GB; ZRAM is configured as compressed swap.
- Gaming: DOSBox, ScummVM, Wine and Winetricks; no guarantee every title works.
- Build prerequisites: Debian/Ubuntu amd64, root access, internet, and at least 25 GB free disk space.

The ISO must contain the Debian live installer files and boot-test in QEMU before a hardware install is recommended.
No-USB HDD boot uses Debian hd-media kernel/initrd plus an existing GRUB2 installation. The source partition containing the ISO must remain available to the installer.
LiberNT's native boot path is not documented for third-party Linux kernels and remains unverified.
