#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Keep the Ka-50 options screen from crashing on unnamed input keys.

Wine's DirectInput enumerates a generic keyboard with more key codes than
Windows drivers report.  ``InputEvents.lua`` does not name all of them, so
``updateDevices()`` indexes a table with a nil name and Lua aborts with
``me_options.lua:519: table index is nil``.  This script adds a nil check
around the two lookups.  Unnamed keys are simply not listed.

The file is edited as bytes so that the CRLF line endings and the cp1251
encoding survive.  The original is kept next to it as
``me_options.lua.wine-orig``.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

MARKER = b"wine-input-guard"

KEYS_OLD = b"            supportedKeys[inputEventsStrings[keyId]] = key_val;\r\n"
KEYS_NEW = (
    b"            if inputEventsStrings[keyId] ~= nil then "
    b"supportedKeys[inputEventsStrings[keyId]] = key_val; end; -- " + MARKER + b"\r\n"
)

AXES_OLD = b"            supportedAxes[inputEventsStrings[keyId]] = axes_val;\r\n"
AXES_NEW = (
    b"            if inputEventsStrings[keyId] ~= nil then "
    b"supportedAxes[inputEventsStrings[keyId]] = axes_val; end; -- " + MARKER + b"\r\n"
)


def find_options_module(game_dir: Path) -> Path | None:
    modules = game_dir / "BlackShark" / "modules"
    try:
        entries = list(modules.iterdir())
    except OSError:
        return None
    for entry in entries:
        if entry.is_file() and entry.name.lower() == "me_options.lua":
            return entry
    return None


def apply(path: Path, check_only: bool = False) -> int:
    data = path.read_bytes()
    if MARKER in data:
        print(f"already patched: {path}")
        return 0
    if check_only:
        print(f"needs patch: {path}")
        return 0
    missing = [
        name
        for name, old in (("keys", KEYS_OLD), ("axes", AXES_OLD))
        if data.count(old) != 1
    ]
    if missing:
        print(
            f"cannot patch {path}: expected exactly one {', '.join(missing)} block",
            file=sys.stderr,
        )
        return 1

    backup = path.with_name(path.name + ".wine-orig")
    if not backup.exists():
        backup.write_bytes(data)

    patched = data.replace(KEYS_OLD, KEYS_NEW).replace(AXES_OLD, AXES_NEW)
    path.write_bytes(patched)
    print(f"patched: {path}")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("game", help="prepared Ka-50 directory")
    parser.add_argument(
        "--check",
        action="store_true",
        help="only report whether the patch is applied",
    )
    args = parser.parse_args(argv)

    game_dir = Path(args.game)
    if not game_dir.is_dir():
        print(f"not a directory: {game_dir}", file=sys.stderr)
        return 1
    module = find_options_module(game_dir)
    if module is None:
        print(f"me_options.lua not found under {game_dir}/BlackShark/modules", file=sys.stderr)
        return 1
    return apply(module, check_only=args.check)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
