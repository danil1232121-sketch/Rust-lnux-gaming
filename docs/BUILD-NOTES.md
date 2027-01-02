# Build and test notes

- Base: Debian 13 Trixie Live, amd64, with Debian Installer live mode.
- Desktop: LXDE / Openbox / LightDM.
- Kernel: Debian kernel and firmware packages.
- Memory target: 4 GB; ZRAM is configured as compressed swap.
- Installer: debian-installer-launcher is included to start the embedded live installer from the desktop.
- No-USB startup: GRUB2 loopback loads the Live ISO from a preserved internal-disk partition, passing findiso= to live-boot.
- Gaming: DOSBox, ScummVM, Wine and Winetricks; no guarantee every title works.

The ISO must contain the Live kernel/initrd and embedded Debian Installer files, and must be boot-tested in QEMU before a hardware install is recommended.
The source partition containing the ISO must remain available during startup and installation.
LiberNT's native boot path is not documented for third-party Linux kernels and remains unverified.

The build script patches legacy Ubuntu live-build installer package names (lilo/grub/linux-image-2.6-amd64) to Debian 13 package names before the installer image stage. CI must verify this patch and the resulting installer payload.
