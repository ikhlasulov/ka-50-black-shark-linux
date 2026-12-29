<p align="center">
  <img src="assets/logo.png" alt="DCS: Black Shark" width="160"/>
</p>

<h1 align="center">DCS: Black Shark / Ka-50 on Linux</h1>

<p align="center">
  A reproducible Wine 9.21 + DXVK environment for<br>
  <strong>DCS: Чёрная акула / DCS: Black Shark 1.0.2</strong> (1C, 2010).
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-blue.svg" alt="License: GPL v3"/></a>
  <a href="https://www.winehq.org/"><img src="https://img.shields.io/badge/Wine-9.21-8B1A1A?logo=wine" alt="Wine 9.21"/></a>
  <a href="https://github.com/doitsujin/dxvk"><img src="https://img.shields.io/badge/DXVK-2.7.1-1f425f" alt="DXVK 2.7.1"/></a>
  <a href="https://www.linux.org/"><img src="https://img.shields.io/badge/Platform-Linux-FCC624?logo=linux&amp;logoColor=black" alt="Linux"/></a>
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.ru.md">Русский</a>
</p>

## Overview

This is a Linux compatibility layer, not a game installer. It takes an
already prepared DCS: Black Shark 1.0.2 directory and creates a private
Wine environment around it: a pinned Wine build, DXVK, the Windows runtime
libraries the game actually imports, the Russian locale and a desktop entry.

The game itself is not included. You need a directory that already contains
DCS: Black Shark 1.0.2 (1C), the official **1.0.2** patch and a working
activation if your copy needs one. Preparing that directory is a one-time
manual step.

This project covers the standalone **DCS: Black Shark 1.0.2** only. The
Ka-50 module for DCS World 1.2.3 has a different layout and is not covered
here.

## Game files

The repository contains no game data, patches, activation files or No-CD
executables.

A prepared directory looks like this:

```text
Ka-50/
├── bin/x86/stable/
│   ├── simulator.exe
│   ├── launcher.exe
│   ├── protect.dll        # StarForce protection layer
│   ├── protect.exe
│   └── protect.x86
├── Bazar/
├── BlackShark/
│   └── data/scripts/options.lua
├── Config/
│   ├── graphics_bs.cfg
│   ├── graphics.cfg
│   └── View/
│       ├── View.lua
│       └── SnapViewsDefault.lua
├── readme1.0.2_ru.txt      # marker of the official 1.0.2 patch
└── ...
```

The target configuration is the Russian 1C release with patch 1.0.2. This
layout was started under the pinned Wine build: the launcher, the main menu,
the QuickStart mission and the 3D scene work. `docs/TECHNICAL.md` lists what
was verified and what is still untested.

## What this game needs

These requirements come from the executables in the prepared directory,
not from a generic Wine preset:

| Component | Why |
|---|---|
| Wine 9.21 (Kron4ek wow64) | runs the 32-bit game without 32-bit host libraries |
| DXVK 2.7.1 | `DXRenderer.dll` uses Direct3D 9 |
| `d3dx9_38.dll` | imported by `DXRenderer.dll`, `edMath.dll`, `edTerrain.dll`, `Effects.dll`, `MitkaGraphics.dll`; provided by Wine's built-in implementation |
| `d3dxof.dll` | imported by `Effects.dll`; provided by Microsoft through winetricks `d3dxof` (Wine's built-in parser breaks the `.x` effects) |
| Visual C++ 2005 runtime | `map.dll` and `lockon_blocks.dll` import `msvcr80.dll` and `msvcp80.dll`, which are not bundled |
| Windows 7 prefix | the tested installation comes from Windows 7; the game supports XP, Vista and 7 |
| Russian locale, code page 1251 | the game data and configuration are Russian |

The game ships its own `msvcr71.dll` and `msvcp71.dll` next to the
executables, so the Visual C++ 2003 runtime is not installed by default.

## Requirements

- Linux x86_64 with a Vulkan-capable GPU driver (RADV, NVIDIA or Intel).
- `curl`, `tar`, `cabextract` and `python3`.
- About 8 GB of free space (game, Wine, prefix).
- The `ru_RU.UTF-8` locale for Russian text. The launcher warns and falls
  back if it is missing.

```bash
# Fedora / AlmaLinux
sudo dnf install -y curl tar cabextract python3 glibc-langpack-ru

# Debian / Ubuntu
sudo apt install -y curl tar cabextract python3 locales

# Arch
sudo pacman -S --needed curl tar cabextract python
```

Reference host: AlmaLinux 10, KDE Plasma on Wayland, AMD RADV GPU. The
launcher, the main menu, the Options screen, the mission start and 3D
rendering were verified there.

## Installation

```bash
git clone https://github.com/ikhlasulov/ka-50-black-shark-linux.git
cd ka-50-black-shark-linux
./install.sh --game /path/to/prepared/Ka-50
```

If `--game` is omitted, the installer asks for the path. The default
installation directory is `~/Games/Ka50`.

```bash
# Validate the game directory and print the plan without changing anything
./install.sh --game /path/to/Ka-50 --dry-run

# Choose another installation directory
./install.sh --game /path/to/Ka-50 --dest ~/Games/Ka50

# Replace an already copied game directory
./install.sh --game /path/to/Ka-50 --force

# Do not create the desktop entry
./install.sh --game /path/to/Ka-50 --no-shortcut
```

The installer checks that the directory contains
`bin/x86/stable/simulator.exe`, `BlackShark/data/scripts/options.lua`,
`Bazar/` and `Config/graphics_bs.cfg` (or `Config/graphics.cfg`). If the
`readme1.0.2_ru.txt` marker is missing, it warns that the official 1.0.2
patch was not detected.

### What the installer does

1. Downloads a pinned Wine 9.21 staging build (Kron4ek, wow64) and DXVK
   2.7.1, verifying their SHA-256 checksums.
2. Creates a Windows 7 Wine prefix and installs DXVK into it.
3. Copies the prepared game directory into the prefix.
4. Adds a nil check to `BlackShark/modules/me_options.lua` so the Options
   screen ignores keyboard keys Wine reports without a name; the original
   is kept as `me_options.lua.wine-orig`.
5. Installs the Visual C++ 2005 runtime and Microsoft's `d3dxof` through
   a pinned winetricks release.
6. Registers the VC++ 2005 runtime and `d3dxof` as native, `d3dx9_38` as a
   Wine built-in, and installs DXVK for Direct3D 9.
7. Sets the Russian locale and code page 1251.
8. Creates the desktop entry and the `~/.local/bin/dcs-black-shark`
   command.

It does not edit `options.lua`, `graphics_bs.cfg`, `View.lua` or
`SnapViewsDefault.lua`.

```text
~/Games/Ka50/
├── lib/wine/          Wine 9.21 staging (Kron4ek, wow64)
├── lib/dxvk/          DXVK 2.7.1
├── prefix/            Wine prefix (Windows 7)
│   └── drive_c/Games/Ka-50/   the game
├── run.sh             launcher
└── icon.png
```

## Running

Launch **DCS: Чёрная акула** from the application menu, run
`~/.local/bin/dcs-black-shark`, or use the launcher directly:

```bash
~/Games/Ka50/run.sh
```

### Display settings

Set the resolution, aspect, fullscreen mode and graphics quality in the
game's own **Options** menu. Black Shark stores them in
`BlackShark/data/scripts/options.lua` and `Config/graphics_bs.cfg`,
including the display aspect. The engine handles widescreen resolutions
itself; an external aspect or field-of-view patch is not needed and is not
applied by this project.

The launcher only controls Linux-side options:

| Variable | Default | Meaning |
|---|---|---|
| `KA50_D3D9` | `dxvk` | `wined3d` uses Wine's Direct3D 9 implementation |
| `KA50_FPS` | `2 × refresh rate` | DXVK frame limit; `0` disables it |
| `KA50_VSYNC` | automatic | `1` or `0` sets the DXVK present interval |
| `KA50_NETWORK` | off | `1` starts the multiplayer GUI |
| `KA50_EXE` | launcher | game executable relative to the game directory |
| `KA50_LOCALE` | `ru_RU.UTF-8` | launcher locale |

Example:

```bash
KA50_FPS=60 ~/Games/Ka50/run.sh
```

## Troubleshooting

- **The game does not start or asks for activation.** The retail copy is
  protected by StarForce. Copy the activation files from your disc package
  into the game's `bin/x86/stable` directory before running the installer.
  This project does not provide them.
- **`msvcr80.dll` or `msvcp80.dll` is missing.** Rerun
  `PATH=~/Games/Ka50/lib/wine/bin:$PATH WINEPREFIX=~/Games/Ka50/prefix ~/Games/Ka50/lib/winetricks -q vcrun2005`.
- **`d3dx9_38.dll` cannot be loaded.** It is a Wine built-in. The launcher
  and the installer set `WINEDLLOVERRIDES=d3dx9_38=b;d3dxof=n`; if you start
  `simulator.exe` yourself, set the same variable.
- **The picture freezes a moment after unpausing the mission, `Esc` still
  works and `Temp/DCS-*.crash` names `Effects.dll`.** Wine's built-in
  `d3dxof` misparses the `.x` effect files. Rerun `./install.sh --game PATH`
  or install the native DLL with
  `PATH=~/Games/Ka50/lib/wine/bin:$PATH WINEPREFIX=~/Games/Ka50/prefix ~/Games/Ka50/lib/winetricks -q d3dxof`.
- **The Options screen crashes with `me_options.lua: ... table index is
  nil`.** The input guard is missing. Rerun `./install.sh --game PATH`; it
  patches the installed copy and keeps the original as
  `me_options.lua.wine-orig`.
- **Russian text is garbled.** Install the `ru_RU.UTF-8` locale or set
  `KA50_LOCALE`.
- **The game starts but the screen is distorted.** Change the resolution in
  the in-game Options menu; do not edit the configuration files while the
  game is running.

If the game does not start, run the launcher from a terminal and include
the output in a bug report.

## Uninstall

Remove the menu entry and command but keep the installation:

```bash
./uninstall.sh
```

Remove everything, including the copied game and prefix:

```bash
./uninstall.sh --purge
```

The default installation directory is `~/Games/Ka50`. Use `--dest PATH` if
you installed elsewhere.

## Credits

- **Wine 9.21** — [Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds);
- **DXVK** — [doitsujin/dxvk](https://github.com/doitsujin/dxvk);
- **winetricks** — [Winetricks](https://github.com/Winetricks/winetricks);
- **DCS: Black Shark** — Eagle Dynamics and 1C.

The installer downloads Wine, DXVK and winetricks from their official
releases. Microsoft redistributable components are installed into the local
Wine prefix by winetricks.

## License

Copyright (C) 2026 Ikhlasulov.

The scripts and documentation are free software under the **GNU General
Public License, version 3 or later**. See [LICENSE](LICENSE) for the full
text.

## Author

**Ikhlasulov** — [github.com/ikhlasulov](https://github.com/ikhlasulov)
