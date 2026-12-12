# Technical notes: DCS: Black Shark 1.0.2

This document records what was verified in the prepared game directory and
why the Linux setup looks the way it does. It deliberately does not reuse
the Lock On: Горячие скалы fixes: the two games share an engine lineage but
have different executables, runtimes, protection and configuration models.

## Layout

The tested directory is the Russian 1C release with the official 1.0.2
patch. The game root contains:

```text
bin/x86/stable/simulator.exe    main 32-bit executable
bin/x86/stable/launcher.exe     front-end that starts simulator.exe
bin/x86/stable/protect.*        StarForce protection layer
Bazar/                          terrain, models, textures
BlackShark/                     game scripts and data
Config/graphics_bs.cfg          graphics preset
Config/View/                    view and snap-view scripts
readme1.0.2_ru.txt              patch marker
```

`Config/main.lua` starts with:

```lua
dofile('BlackShark/data/scripts/options.lua')
```

so `options.lua` is the authoritative runtime settings file, not a legacy
copy.

## Verified run

The prepared directory was started under the pinned Wine build on the
reference host (AlmaLinux 10, KDE Plasma on Wayland, AMD RADV):

- Wine `9.21 (Staging)`, 64-bit wow64 prefix, Windows 7, DXVK 2.7.1.
- `launcher.exe` loaded its localization and opened the main menu
  (Кампания, Миссия, Обучение, Быстрый старт).
- A QuickStart mission started through `simulator.exe`
  (`--noreplay --trackfile`); the 3D scene with the helicopter, terrain and
  sky rendered, and the DXVK frame counter was visible.
- The Options screen opened without Lua errors and saved `options.lua` on
  exit once the input guard was applied.
- The frame limit and the present interval took effect through DXVK.

`simulator.exe` loads only when `d3dx9_38` and `d3dxof` resolve to the Wine
built-ins. These are the only copies present in the prefix; a `native`
override makes the loader look for a DirectX file that is not installed, and
the process stops at `import_dll Library d3dx9_38.dll ... not found`.
`run.sh` sets `WINEDLLOVERRIDES=d3dx9_38=b;d3dxof=b` and the installer
stores the same overrides in the prefix.

## Options screen and input enumeration

`me_options.lua` builds the key list from `NewInput.getDevices()`. For every
reported key it executes

```lua
supportedKeys[inputEventsStrings[DEJOYSTICKN(joystickNumber, key_val)]] = key_val;
```

If Wine reports a key code that `Scripts/Input/InputEvents.lua` does not
name, the table is indexed with `nil` and the screen aborts with
`me_options.lua:519: table index is nil`.

A diagnostic run reported 217 keyboard keys; 81 of them had no name in the
table (Japanese keys, `SysRQ`, `Power`, media and browser keys). The mouse
(5 buttons, 3 axes) was fine. Windows keyboard drivers report a smaller,
device-specific set, so the original code does not hit this case there.

`scripts/patch_input_options.py` wraps both lookups (`supportedKeys` and
`supportedAxes`) in a nil check, so unnamed keys are skipped. It edits
`BlackShark/modules/me_options.lua` as bytes, keeps CRLF and cp1251 intact,
saves the original as `me_options.lua.wine-orig` and is idempotent. The
installer applies the patch to the installed copy only; the `--game`
directory is never modified.

## Protection

`protect.dll`, `protect.exe` and `protect.x86` are UPX-compressed PE files
that contain the string `Protection Technology, Ltd.` — StarForce. The
retail package instructs the user to copy eight files from
`Файлы для активации игры.rar` into `bin/x86/stable`.

The repository cannot ship those files. `install.sh` only checks whether
`protect.dll` is present and reports it; activation remains a manual step.

The directory used for testing already contained a build without the
protection import: `simulator.exe` has no `protect.dll` entry in its import
table, and `simulator.exe`, `asyncnet.dll`, `cockpitbase.dll`, `fmbase.dll`,
`ka50.dll`, `view.dll`, `world.dll` and `worldgeneral.dll` are byte-identical
to the files in `Файлы для активации игры.rar`. The `protect.*` files are
present but unused. A pristine retail executable, which does import the
protection layer, has not been tested under Wine.

## Imported Windows components

The imports were read from every `.exe` and `.dll` in `bin/x86/stable`:

| Import | Imported by | Provided by |
|---|---|---|
| `d3d9.dll` | `DXRenderer.dll` | DXVK |
| `d3dx9_38.dll` | `DXRenderer.dll`, `edMath.dll`, `edTerrain.dll`, `Effects.dll`, `MitkaGraphics.dll`, `RenderEffects.dll` | Wine built-in |
| `d3dxof.dll` | `Effects.dll` | Wine built-in |
| `msvcr71.dll`, `msvcp71.dll` | most game modules | bundled in `bin/x86/stable` |
| `msvcr80.dll`, `msvcp80.dll` | `map.dll`, `lockon_blocks.dll` | winetricks `vcrun2005` |
| `dinput8.dll` | `NewInput.dll` | Wine built-in |
| `msvcrt.dll` | `libfftw3-3.dll`, `libsndfile-1.dll`, `pthreadvc2.dll` | Wine built-in |

`simulator.exe` itself imports `Common.dll`, `DXRenderer.dll`,
`GraphicsXP.dll`, `Options.dll`, `Ka50.dll`, `lua.dll` and the Visual C++
7.1 runtime. The 7.1 DLLs are next to the executable, so the game uses its
own copies.

The game is 32-bit (`pei-i386`) and uses Direct3D 9. DXVK is therefore
installed for `d3d9`; the other DXVK DLLs are copied as part of the normal
prefix setup but are not required by this game.

## Display settings

Unlike Lock On 1.1, Black Shark keeps the display aspect in
`BlackShark/data/scripts/options.lua` next to `width`, `height` and
`resolution`:

```lua
["fullScreen"] = false,
["aspect"] = 1.3333333333333,
["width"] = 1024,
["height"] = 768,
["resolution"] = "1024x768",
```

The in-game options UI is defined in
`BlackShark/data/scripts/bs/optionsdata.lua` (and the equivalent `lop`
file). It contains a resolution combo bound by `bindResolutionCombo` and an
aspect combo bound by `bindAspectCombo` with the values `4:3`, `3:2`,
`5:4`, `16:9` and `16:10`. The engine therefore reads and writes the
display aspect itself.

The official graphics note shipped with the game tells the user to replace
`options.lua` and `graphics_bs.cfg` with a performance preset and then
change the screen resolution in the in-game **Options** menu. It does not
describe editing the aspect or the snap-view angles by hand.

For that reason this project does not patch `options.lua`,
`graphics_bs.cfg`, `View.lua` or `SnapViewsDefault.lua`. The Lock On
widescreen editor, the `.widescreen.json` state file and the Hor+ view-angle
scaling were not carried over: they solve a Lock On 1.1 configuration
problem and were never verified against Black Shark.

## What was intentionally not reused from the Lock On project

| Lock On solution | Why it is not used here |
|---|---|
| `Config/Graphics.cfg` aspect editor | Black Shark stores and writes the aspect itself through its options; the file names and the active settings file differ |
| Hor+ snap-view scaling | no evidence that Black Shark needs it; the game has its own view-angle limits and stores them in `View.lua` |
| `fs_cache.so` with Lock On path rules | its heuristics (`.skins`, `.lom`, `.cmd`, `Bazar/world/Shapes`) were tuned for Lock On; Black Shark has not been profiled |
| `vcrun2003` | the game bundles `msvcr71.dll` and `msvcp71.dll`; only the 2005 runtime is missing |
| Windows XP prefix | the tested installation was prepared under Windows 7 |

## Open questions

- Whether a pristine retail executable with the StarForce import starts
  under the pinned Wine build; the tested directory has no such import.
- Whether Wine's built-in `dinput8` is sufficient for all input devices and
  force feedback.
- Whether later missions load as reliably as the QuickStart mission; the
  verified session covered the front-end, the mission start and the 3D
  scene, not a full flight.
