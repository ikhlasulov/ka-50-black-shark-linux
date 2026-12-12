# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for scripts/patch_input_options.py.

The tests do not need the game: they recreate the relevant fragment of
me_options.lua with the original CRLF line endings.
"""
from __future__ import annotations

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATCH = ROOT / "scripts" / "patch_input_options.py"

ORIGINAL = (
    b"        for key_ind,key_val in base.ipairs(keys) do\r\n"
    b"            local keyId = DEJOYSTICKN(joystickNumber, key_val);\r\n"
    b"            processedKeys[key_val] = inputEventsStrings[keyId];\r\n"
    b"            supportedKeys[inputEventsStrings[keyId]] = key_val;\r\n"
    b"        end;\r\n"
    b"        for axes_ind,axes_val in base.ipairs(axes) do\r\n"
    b"            local keyId = DEJOYSTICKN(joystickNumber, axes_val);\r\n"
    b"            processedAxes[axes_val] = inputEventsStrings[keyId];\r\n"
    b"            supportedAxes[inputEventsStrings[keyId]] = axes_val;\r\n"
    b"        end;\r\n"
)


def make_game(root: Path) -> tuple[Path, Path]:
    game = root / "Ka-50"
    modules = game / "BlackShark" / "modules"
    modules.mkdir(parents=True)
    module = modules / "me_options.lua"
    module.write_bytes(ORIGINAL)
    return game, module


class InputPatchTest(unittest.TestCase):
    def run_patch(
        self, game: Path, *args: str
    ) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, str(PATCH), str(game), *args],
            text=True,
            capture_output=True,
            check=False,
        )

    def test_patch_guards_both_lookups(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game, module = make_game(Path(tmp))
            result = self.run_patch(game)
            self.assertEqual(result.returncode, 0, result.stderr)
            data = module.read_bytes()
            self.assertEqual(data.count(b"wine-input-guard"), 2)
            self.assertIn(
                b"if inputEventsStrings[keyId] ~= nil then "
                b"supportedKeys[inputEventsStrings[keyId]] = key_val; end;",
                data,
            )
            self.assertIn(
                b"if inputEventsStrings[keyId] ~= nil then "
                b"supportedAxes[inputEventsStrings[keyId]] = axes_val; end;",
                data,
            )

    def test_line_endings_are_preserved(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game, module = make_game(Path(tmp))
            self.assertEqual(self.run_patch(game).returncode, 0)
            data = module.read_bytes()
            self.assertEqual(data.replace(b"\r\n", b"").count(b"\n"), 0)

    def test_backup_keeps_the_original(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game, module = make_game(Path(tmp))
            self.assertEqual(self.run_patch(game).returncode, 0)
            backup = module.with_name(module.name + ".wine-orig")
            self.assertTrue(backup.is_file())
            self.assertEqual(backup.read_bytes(), ORIGINAL)

    def test_patch_is_idempotent(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game, module = make_game(Path(tmp))
            self.assertEqual(self.run_patch(game).returncode, 0)
            first = module.read_bytes()
            result = self.run_patch(game)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("already patched", result.stdout)
            self.assertEqual(module.read_bytes(), first)
            self.assertEqual(first.count(b"wine-input-guard"), 2)

    def test_check_mode_does_not_modify(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game, module = make_game(Path(tmp))
            result = self.run_patch(game, "--check")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("needs patch", result.stdout)
            self.assertEqual(module.read_bytes(), ORIGINAL)
            self.assertFalse(
                module.with_name(module.name + ".wine-orig").exists()
            )

    def test_missing_module_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game = Path(tmp) / "Ka-50"
            game.mkdir()
            result = self.run_patch(game)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("me_options.lua not found", result.stderr)


if __name__ == "__main__":
    unittest.main()
