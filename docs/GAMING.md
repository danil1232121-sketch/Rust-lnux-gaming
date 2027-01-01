# Gaming on RustLinux E625

This image targets older x86-64 laptops with 4 GB RAM. Prefer native Linux
versions of games when available. The image includes DOSBox and ScummVM for
classic games, plus Wine/Winetricks as an optional compatibility layer.

GTA III, Vice City and San Andreas may work with suitable ports or Wine
configurations, but results depend on the exact GPU, driver and game build.
GTA IV/V and newer 3D games are not promised. Steam is not preinstalled to
keep the default image smaller. Some Windows games require i386 Wine libraries;
the default image is amd64-only, so 32-bit compatibility may need extra setup.

Use 720p or lower resolution and modest graphics settings. ZRAM reduces memory
pressure but cannot replace physical RAM or fix GPU limitations.
