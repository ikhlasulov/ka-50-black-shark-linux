#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# DCS: Black Shark / Ka-50 1.0.2 — Linux/Wine adapter.
#
# The installer does not install the game, unpack discs, apply the 1.0.2
# patch or copy activation/No-CD files.  It expects a prepared game
# directory and only sets up the Linux side: a private Wine build, DXVK,
# the Wine prefix, the Windows components the game actually imports and
# the desktop shortcut.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${HOME}/Games/Ka50"
GAME_SRC=""
DRY_RUN=0
NO_SHORTCUT=0
FORCE=0
INSTALL_DEPS=0

WINE_VERSION="9.21"
WINE_SHA256="4e4697611a50b3b982609ed9f22f112f9e6dd3918f8acccb186f14172651c234"
WINE_URL="https://github.com/Kron4ek/Wine-Builds/releases/download/${WINE_VERSION}/wine-${WINE_VERSION}-staging-amd64-wow64.tar.xz"

DXVK_VERSION="2.7.1"
DXVK_SHA256="d85ce7c79f57ecd765aaa1b9e7007cb875e6fde9f6d331df799bce73d513ce87"
DXVK_URL="https://github.com/doitsujin/dxvk/releases/download/v${DXVK_VERSION}/dxvk-${DXVK_VERSION}.tar.gz"

WINETRICKS_VERSION="20260125"
WINETRICKS_SHA256="431f82fc74000e6c864409f1d8fb495d696c03928808e3e8acffc45179312a7b"
WINETRICKS_URL="https://raw.githubusercontent.com/Winetricks/winetricks/${WINETRICKS_VERSION}/src/winetricks"

info()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn()  { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
die()   { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<EOF
DCS: Black Shark / Ka-50 1.0.2 — Linux/Wine adapter

Usage:
  ./install.sh --game PATH [options]

The game directory must already contain DCS: Black Shark / Ka-50 1.0.2
(1C), the official 1.0.2 patch and the activation files that match your
installation.  The installer does not unpack discs, run the 1C setup,
apply the patch or copy activation/No-CD files.

Options:
  --game PATH     prepared game directory (contains bin/x86/stable/simulator.exe,
                  BlackShark/data/scripts/options.lua and Bazar/)
  --dest PATH     installation directory (default: ${HOME}/Games/Ka50)
  --dry-run       validate the game directory and print the plan
  --force         replace an already copied game directory
  --no-shortcut   do not create the desktop menu entry
  --install-deps  install missing system packages with the system package manager
  -h, --help      show this help

Examples:
  ./install.sh --game ~/Games/Ka-50-Windows
  ./install.sh --game /mnt/games/Ka-50 --dest ~/Games/Ka50
  ./install.sh --game /mnt/games/Ka-50 --dry-run

Result:
  <dest>/lib/wine/          Wine ${WINE_VERSION} staging (Kron4ek, wow64)
  <dest>/lib/dxvk/          DXVK ${DXVK_VERSION}
  <dest>/prefix/            Wine prefix (Windows 7)
  <dest>/run.sh             launcher
  <dest>/icon.png           application icon
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --game)         [[ $# -ge 2 ]] || die "Missing value for --game"; GAME_SRC="$2"; shift 2 ;;
        --dest)         [[ $# -ge 2 ]] || die "Missing value for --dest"; DEST="$2"; shift 2 ;;
        --dry-run)      DRY_RUN=1; shift ;;
        --force)        FORCE=1; shift ;;
        --no-shortcut)  NO_SHORTCUT=1; shift ;;
        --install-deps) INSTALL_DEPS=1; shift ;;
        -h|--help)      usage; exit 0 ;;
        *) die "Unknown argument: $1 (see --help)" ;;
    esac
done

if [[ -z "$GAME_SRC" ]]; then
    [[ -t 0 ]] || die "Use --game PATH (see --help)"
    printf 'Path to the prepared Ka-50 directory: '
    read -r GAME_SRC
fi
[[ -n "$GAME_SRC" ]] || die "Empty game path"
GAME_SRC_INPUT="$GAME_SRC"
GAME_SRC="$(realpath -e "$GAME_SRC_INPUT" 2>/dev/null)" || die "No such directory: $GAME_SRC_INPUT"
[[ -d "$GAME_SRC" ]] || die "Not a directory: $GAME_SRC"

find_ci() {
    local dir="$1" name="$2" kind="${3:-any}"
    local expr=(-maxdepth 1)
    case "$kind" in
        f) expr+=(-type f) ;;
        d) expr+=(-type d) ;;
    esac
    find "$dir" "${expr[@]}" -iname "$name" -print -quit 2>/dev/null || true
}

find_game_file() {
    local dir="$1" pattern="$2"
    find "$dir" -maxdepth 6 -ipath "$pattern" -print -quit 2>/dev/null || true
}

validate_game() {
    local dir="$1" exe launcher bazar config options marker protect missing=0
    exe="$(find_game_file "$dir" '*/bin/x86/stable/simulator.exe')"
    launcher="$(find_game_file "$dir" '*/bin/x86/stable/launcher.exe')"
    bazar="$(find_ci "$dir" 'bazar' d)"
    config="$(find "$dir" -maxdepth 3 \( -ipath '*/config/graphics_bs.cfg' -o -ipath '*/config/graphics.cfg' \) -print -quit 2>/dev/null || true)"
    options="$(find_game_file "$dir" '*/blackshark/data/scripts/options.lua')"
    marker="$(find_ci "$dir" 'readme1.0.2_ru.txt' f)"
    protect="$(find_game_file "$dir" '*/bin/x86/stable/protect.dll')"

    info "Game directory: $dir"
    if [[ -n "$exe" ]]; then
        echo "    simulator.exe    yes  ($(basename "$exe"))"
    else
        echo "    simulator.exe    MISSING"
        missing=1
    fi
    if [[ -n "$launcher" ]]; then
        echo "    launcher.exe     yes"
    else
        echo "    launcher.exe     no (simulator.exe will be used directly)"
    fi
    if [[ -n "$bazar" ]]; then
        echo "    Bazar/           yes  ($(basename "$bazar"))"
    else
        echo "    Bazar/           MISSING"
        missing=1
    fi
    if [[ -n "$config" ]]; then
        echo "    Config/          yes  ($(basename "$config"))"
    else
        echo "    Config/          MISSING (Config/graphics_bs.cfg)"
        missing=1
    fi
    if [[ -n "$options" ]]; then
        echo "    options.lua      yes"
    else
        echo "    options.lua      MISSING (BlackShark/data/scripts/options.lua)"
        missing=1
    fi

    if [[ "$missing" == 1 ]]; then
        die "This is not a prepared DCS: Black Shark directory. Point --game at the folder that contains bin/x86/stable/simulator.exe, BlackShark/ and Bazar/."
    fi

    if [[ -n "$marker" ]]; then
        echo "    patch 1.0.2      yes  ($(basename "$marker"))"
    else
        warn "1.0.2 patch marker not found. The Linux setup is tested with the official 1.0.2 patch."
    fi

    if [[ -n "$protect" ]]; then
        echo "    protection       yes  (StarForce files present)"
    else
        warn "protect.dll not found. The retail game is StarForce-protected; a copy without the protection layer may still work, but activation cannot be checked by the installer."
    fi
}

install_deps() {
    local packages=(curl tar cabextract python3)
    if command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y "${packages[@]}"
    elif command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update -qq
        sudo apt-get install -y "${packages[@]}"
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -S --noconfirm curl tar cabextract python
    elif command -v zypper >/dev/null 2>&1; then
        sudo zypper install -y curl tar cabextract python3
    else
        die "Unsupported package manager. Install curl, tar, cabextract and python3 manually."
    fi
}

missing_deps() {
    local missing=()
    for cmd in curl tar python3; do
        command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
    done
    command -v cabextract >/dev/null 2>&1 || missing+=("cabextract")
    printf '%s\n' "${missing[@]:-}"
}

if [[ "$INSTALL_DEPS" == 1 ]]; then
    if [[ "$DRY_RUN" == 1 ]]; then
        warn "--dry-run: skipping --install-deps"
    else
        install_deps
    fi
fi

MISSING="$(missing_deps)"
if [[ -n "$MISSING" ]]; then
    if [[ "$DRY_RUN" == 1 ]]; then
        warn "Missing packages: $(echo "$MISSING" | tr '\n' ' ')"
    else
        die "Missing packages: $(echo "$MISSING" | tr '\n' ' ')
Install them with your package manager, or rerun with --install-deps."
    fi
fi

validate_game "$GAME_SRC"

[[ -n "$DEST" ]] || die "Empty --dest"
DEST="$(realpath -m "$DEST")"
case "$DEST" in
    /|/home|"$HOME") die "Refusing to install into $DEST" ;;
esac
GAME_DIR="$DEST/prefix/drive_c/Games/Ka-50"
SRC_REAL="$(realpath -e "$GAME_SRC")"
GAME_REAL="$(realpath -m "$GAME_DIR")"

if [[ "$SRC_REAL" == "$GAME_REAL" ]]; then
    COPY_GAME=0
elif [[ "$SRC_REAL" == "$GAME_REAL"/* ]]; then
    die "The source directory is inside the target game directory. Point --game at the original game folder."
elif [[ "$GAME_REAL" == "$SRC_REAL"/* ]]; then
    die "The target game directory is inside --game. Choose another --dest."
else
    COPY_GAME=1
fi

if [[ "$DRY_RUN" == 1 ]]; then
    info "Plan"
    echo "    install to:   $DEST"
    echo "    copy game:    $([[ "$COPY_GAME" == 1 ]] && echo yes || echo 'not needed (already in place)')"
    echo "    Wine:         $WINE_VERSION (Kron4ek staging, wow64)"
    echo "    DXVK:         $DXVK_VERSION"
    echo "    prefix:       Windows 7"
    echo "    input guard:  me_options.lua (nil check for unnamed Wine keys)"
    echo "    d3dxof:       native (Microsoft, effects parser)"
    echo "    shortcut:     $([[ "$NO_SHORTCUT" == 1 ]] && echo no || echo yes)"
    echo "    force copy:   $([[ "$FORCE" == 1 ]] && echo yes || echo no)"
    info "Validation passed (--dry-run). Nothing was changed."
    exit 0
fi

info "Installing to $DEST"
mkdir -p "$DEST/lib"

fetch() {
    local url="$1" out="$2" sha="$3"
    info "Downloading $(basename "$out")"
    curl -fL --retry 3 --progress-bar "$url" -o "$out"
    if [[ -n "$sha" ]]; then
        printf '%s  %s\n' "$sha" "$out" | sha256sum -c - >/dev/null \
            || die "Checksum mismatch for $(basename "$out")"
    fi
}

# --- Wine -------------------------------------------------------------------
if [[ ! -x "$DEST/lib/wine/bin/wine" ]]; then
    fetch "$WINE_URL" "$DEST/lib/wine.tar.xz" "$WINE_SHA256"
    tar -xf "$DEST/lib/wine.tar.xz" -C "$DEST/lib"
    rm -f "$DEST/lib/wine.tar.xz"
    wine_dir="$(find "$DEST/lib" -maxdepth 1 -type d -name 'wine-*-amd64-wow64' -print -quit)"
    [[ -n "$wine_dir" ]] || die "Unexpected Wine archive layout"
    rm -rf "$DEST/lib/wine"
    mv "$wine_dir" "$DEST/lib/wine"
else
    info "Wine already present: $DEST/lib/wine"
fi
WINE="$DEST/lib/wine/bin/wine"
"$WINE" --version >/dev/null || die "Wine does not start"

# --- DXVK -------------------------------------------------------------------
if [[ ! -f "$DEST/lib/dxvk/.installed" ]]; then
    fetch "$DXVK_URL" "$DEST/lib/dxvk.tar.gz" "$DXVK_SHA256"
    mkdir -p "$DEST/lib/dxvk"
    tar -xzf "$DEST/lib/dxvk.tar.gz" -C "$DEST/lib/dxvk" --strip-components=1
    rm -f "$DEST/lib/dxvk.tar.gz"
    touch "$DEST/lib/dxvk/.installed"
fi

# --- Wine prefix ------------------------------------------------------------
export WINEPREFIX="$DEST/prefix"
if [[ ! -d "$WINEPREFIX/drive_c" ]]; then
    info "Creating Wine prefix (Windows 7)"
    "$WINE" wineboot -i >/dev/null 2>&1 || true
fi
"$WINE" reg add 'HKCU\Software\Wine' /v Version /d win7 /f >/dev/null

info "Installing DXVK into the prefix"
for pair in "x64:system32" "x32:syswow64"; do
    arch="${pair%%:*}"
    sysdir="${pair##*:}"
    for dll in d3d8 d3d9 dxgi d3d11; do
        rm -f "$WINEPREFIX/drive_c/windows/$sysdir/$dll.dll"
        cp -f "$DEST/lib/dxvk/$arch/$dll.dll" "$WINEPREFIX/drive_c/windows/$sysdir/$dll.dll"
    done
done
for dll in d3d8 d3d9 dxgi d3d11; do
    "$WINE" reg add 'HKCU\Software\Wine\DllOverrides' /v "$dll" /d native /f >/dev/null
done

# --- Game -------------------------------------------------------------------
if [[ "$COPY_GAME" == 1 ]]; then
    if [[ -e "$GAME_DIR/bin/x86/stable/simulator.exe" ]]; then
        if [[ "$FORCE" == 1 ]]; then
            info "Replacing the game directory (--force)"
            rm -rf "$GAME_DIR"
        else
            info "Game already copied: $GAME_DIR (use --force to replace)"
        fi
    fi
    if [[ ! -e "$GAME_DIR/bin/x86/stable/simulator.exe" ]]; then
        info "Copying the prepared game directory"
        mkdir -p "$GAME_DIR"
        cp -a "$GAME_SRC/." "$GAME_DIR/"
    fi
else
    info "Game is already in the target directory"
fi

# --- Wine input workaround --------------------------------------------------
# Wine's DirectInput enumerates a generic keyboard.  Some of the reported key
# codes are not named in InputEvents.lua; the options screen indexes a table
# with that nil name and Lua aborts with "table index is nil".  The patch adds
# a nil check, keeps a backup and is idempotent.  Only the installed copy is
# touched; --game is never modified.
info "Guarding the options module against unnamed input keys"
if ! python3 "$REPO_DIR/scripts/patch_input_options.py" "$GAME_DIR"; then
    warn "Could not patch me_options.lua; the Options screen may fail on some keyboards."
fi

# --- Native Windows components ---------------------------------------------
# The game ships msvcr71/msvcp71 next to its executables, but map.dll and
# lockon_blocks.dll import the Visual C++ 2005 runtime (msvcr80/msvcp80),
# which is not bundled.  d3dxof must be Microsoft's: Wine's built-in .x parser
# leaves effect references unresolved, and effects.dll then crashes on the
# first effect after unpausing (see docs/TECHNICAL.md).
if [[ -f "$DEST/lib/winetricks" ]] && \
   printf '%s  %s\n' "$WINETRICKS_SHA256" "$DEST/lib/winetricks" | sha256sum -c - >/dev/null 2>&1; then
    info "winetricks already present and verified"
else
    fetch "$WINETRICKS_URL" "$DEST/lib/winetricks" "$WINETRICKS_SHA256"
    chmod +x "$DEST/lib/winetricks"
fi

info "Installing the Visual C++ 2005 runtime (winetricks)"
PATH="$DEST/lib/wine/bin:$PATH" "$DEST/lib/winetricks" -q vcrun2005 >/dev/null 2>&1 || \
    warn "vcrun2005 returned an error. Check: PATH=\"$DEST/lib/wine/bin:\$PATH\" WINEPREFIX=\"$WINEPREFIX\" \"$DEST/lib/winetricks\" -q vcrun2005"

info "Installing Microsoft's d3dxof (winetricks)"
PATH="$DEST/lib/wine/bin:$PATH" "$DEST/lib/winetricks" -q d3dxof >/dev/null 2>&1 || \
    warn "d3dxof returned an error. Effects may crash; check: PATH=\"$DEST/lib/wine/bin:\$PATH\" WINEPREFIX=\"$WINEPREFIX\" \"$DEST/lib/winetricks\" -q d3dxof"

info "Registering DLL overrides"
for dll in msvcr80 msvcp80 d3dxof; do
    "$WINE" reg add 'HKCU\Software\Wine\DllOverrides' /v "$dll" /d native /f >/dev/null
done

# d3dx9_38 is provided by Wine.  A "native" override makes the loader look for
# a DirectX file that is not installed and stops the game at import time, so it
# is pinned to the built-in implementation.
"$WINE" reg add 'HKCU\Software\Wine\DllOverrides' /v d3dx9_38 /d builtin /f >/dev/null

# The game is Russian and stores its configuration as code page 1251.
"$WINE" reg add 'HKCU\Control Panel\International' /v sLanguage /d RUS /f >/dev/null
"$WINE" reg add 'HKCU\Control Panel\International' /v Locale /d 00000419 /f >/dev/null
"$WINE" reg add 'HKLM\System\CurrentControlSet\Control\Nls\CodePage' /v ACP /d 1251 /f >/dev/null

# --- Launcher and desktop entry --------------------------------------------
cp -f "$REPO_DIR/run.sh" "$DEST/run.sh"
chmod +x "$DEST/run.sh"
if [[ "$NO_SHORTCUT" == 1 ]]; then
    warn "Desktop entry not created (--no-shortcut)."
else
    bash "$REPO_DIR/scripts/make_shortcut.sh" "$DEST" "$REPO_DIR/assets/logo.png"
fi

info "Done"
echo
echo "  Run:     $DEST/run.sh"
echo "  Menu:    DCS: Чёрная акула"
echo "  Folder:  $DEST"
echo
echo "Display mode and resolution are set in the game's own Options menu."
