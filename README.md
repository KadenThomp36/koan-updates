# Koan

A quiet web browser for Mac, Windows and Linux. This repository has its downloads and the lists its updates come from.

**Get it: [kadenthomp36.github.io/koan-updates](https://kadenthomp36.github.io/koan-updates/)**

| | |
|---|---|
| **Mac** (macOS 26 or newer) | The [latest disk image](https://github.com/KadenThomp36/koan-updates/releases/latest): open it and drag Koan into Applications |
| **Windows** (10 and 11, 64-bit) | The installer from the page above, or in PowerShell: `irm https://kadenthomp36.github.io/koan-updates/install.ps1 \| iex` |
| **Linux** (64-bit) | `curl -fsSL https://kadenthomp36.github.io/koan-updates/install.sh \| sh` |

Koan keeps itself up to date, or your Linux system does it with everything else. Every update is signed, and Koan or your package
manager checks the signature before anything is installed.

- `appcast.xml` is the Mac's list of releases, `desktop.txt` the one for Windows and AppImages, `rpm/` dnf's.
- The release [`linux`](https://github.com/KadenThomp36/koan-updates/releases/tag/linux) is for package managers (apt and pacman), not for people.
- `koan-packages.asc` is the public key Koan's packages are signed with.

Questions or problems: [open an issue](https://github.com/KadenThomp36/koan-updates/issues).
