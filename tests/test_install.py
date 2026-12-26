# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for installer validation.

The tests do not need the actual game files: they create a temporary
directory with the same required layout.
"""
from __future__ import annotations

import hashlib
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
INSTALL = ROOT / "install.sh"
RUN = ROOT / "run.sh"

OPTIONS_LUA = (
    b"options = \r\n"
    b"{\r\n"
    b'    ["graphics"] = \r\n'
    b"    {\r\n"
    b'        ["fullScreen"] = false,\r\n'
    b'        ["aspect"] = 1.3333333333333,\r\n'
    b'        ["width"] = 1024,\r\n'
    b'        ["height"] = 768,\r\n'
    b'        ["resolution"] = "1024x768",\r\n'
    b"    }, -- end of [\"graphics\"]\r\n"
    b"} -- end of options\r\n"
)

CONFIG = (
    b"DisplayMode\r\n"
    b"{\r\n"
    b"    resolution = {1024, 768};\r\n"
    b"    bpp = 32;\r\n"
    b"    fullscreen = 0;\r\n"
    b"    aspect = 1.333333373;\r\n"
    b"    Interface\r\n"
    b"    {\r\n"
    b"        resolution = {1024, 768};\r\n"
    b"        bpp = 32;\r\n"
    b"        fullscreen = 0;\r\n"
    b"    }\r\n"
    b"    Simulation\r\n"
    b"    {\r\n"
    b"        resolution = {1024, 768};\r\n"
    b"        bpp = 32;\r\n"
    b"        fullscreen = 1;\r\n"
    b"        aspect = 1.333333373;\r\n"
    b"    }\r\n"
    b"    AVI\r\n"
    b"    {\r\n"
    b"        resolution = {640, 480};\r\n"
    b"        fullscreen = 0;\r\n"
    b"        aspect = 1.3333;\r\n"
    b"    }\r\n"
    b"}\r\n"
)


def make_game(root: Path) -> Path:
    game = root / "Ka-50"
    (game / "bin" / "x86" / "stable").mkdir(parents=True)
    (game / "Bazar").mkdir(parents=True)
    (game / "Config" / "View").mkdir(parents=True)
    (game / "BlackShark" / "data" / "scripts").mkdir(parents=True)
    (game / "bin" / "x86" / "stable" / "simulator.exe").write_bytes(b"MZ")
    (game / "bin" / "x86" / "stable" / "launcher.exe").write_bytes(b"MZ")
    (game / "bin" / "x86" / "stable" / "protect.dll").write_bytes(b"MZ")
    (game / "readme1.0.2_ru.txt").write_text("patch", encoding="utf-8")
    (game / "BlackShark" / "data" / "scripts" / "options.lua").write_bytes(
        OPTIONS_LUA
    )
    (game / "Config" / "graphics.cfg").write_bytes(CONFIG)
    (game / "Config" / "graphics_bs.cfg").write_bytes(CONFIG)
    return game


def digest_tree(path: Path) -> dict[str, str]:
    result = {}
    for entry in sorted(path.rglob("*")):
        if entry.is_file():
            result[str(entry.relative_to(path))] = hashlib.sha256(
                entry.read_bytes()
            ).hexdigest()
    return result


class InstallValidationTest(unittest.TestCase):
    def run_install(
        self, *args: str, env: dict[str, str] | None = None
    ) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            ["bash", str(INSTALL), *args],
            cwd=ROOT,
            text=True,
            capture_output=True,
            check=False,
            env=env,
        )

    def test_help(self) -> None:
        result = self.run_install("--help")
        self.assertEqual(result.returncode, 0)
        self.assertIn("--game PATH", result.stdout)

    def test_dry_run_accepts_prepared_directory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game = make_game(Path(tmp))
            dest = Path(tmp) / "dest"
            result = self.run_install(
                "--game", str(game), "--dest", str(dest), "--dry-run"
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("simulator.exe", result.stdout)
            self.assertIn("options.lua", result.stdout)
            self.assertIn("patch 1.0.2      yes", result.stdout)
            self.assertIn("protection       yes", result.stdout)
            self.assertIn("Validation passed", result.stdout)
            self.assertFalse(dest.exists())

    def test_dry_run_does_not_modify_game_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game = make_game(Path(tmp))
            before = digest_tree(game)
            result = self.run_install(
                "--game", str(game), "--dest", str(Path(tmp) / "dest"),
                "--dry-run",
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(before, digest_tree(game))

    def test_dry_run_rejects_unprepared_directory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            result = self.run_install("--game", tmp, "--dry-run")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("not a prepared DCS: Black Shark", result.stderr)

    def test_dry_run_with_install_deps_does_not_install_packages(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game = make_game(Path(tmp))
            fakebin = Path(tmp) / "fakebin"
            fakebin.mkdir()
            marker = Path(tmp) / "dnf-called"
            sudo = fakebin / "sudo"
            sudo.write_text('#!/bin/sh\nexec "$@"\n', encoding="utf-8")
            sudo.chmod(0o755)
            dnf = fakebin / "dnf"
            dnf.write_text(
                f'#!/bin/sh\ntouch "{marker}"\n', encoding="utf-8"
            )
            dnf.chmod(0o755)
            env = dict(os.environ)
            env["PATH"] = f"{fakebin}:{env['PATH']}"
            result = self.run_install(
                "--game", str(game), "--dest", str(Path(tmp) / "dest"),
                "--dry-run", "--install-deps", env=env,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Validation passed", result.stdout)
            self.assertFalse(marker.exists())

    def test_missing_game_path(self) -> None:
        result = self.run_install("--game", "/nonexistent/ka50", "--dry-run")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("No such directory", result.stderr)
        self.assertIn("/nonexistent/ka50", result.stderr)

    def test_rejects_destination_inside_game(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            game = make_game(Path(tmp))
            result = self.run_install(
                "--game", str(game), "--dest", str(game / "install"), "--dry-run"
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("inside --game", result.stderr)

    def test_installer_does_not_write_graphics_settings(self) -> None:
        script = INSTALL.read_text(encoding="utf-8")
        for marker in ("fix_graphics", "--fov", "viewAngle", "widescreen"):
            self.assertNotIn(marker, script)

    def test_installer_uses_native_d3dxof(self) -> None:
        script = INSTALL.read_text(encoding="utf-8")
        self.assertIn("-q d3dxof", script)
        self.assertIn("for dll in msvcr80 msvcp80 d3dxof", script)
        self.assertIn("d3dx9_38 /d builtin", script)
        self.assertNotIn("for dll in d3dx9_38 d3dxof", script)


class LauncherTest(unittest.TestCase):
    def test_help(self) -> None:
        result = subprocess.run(
            ["bash", str(RUN), "--help"],
            text=True,
            capture_output=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Options menu", result.stdout)
        self.assertNotIn("KA50_VIRTUAL_DESKTOP", result.stdout)
        for marker in ("fix_graphics", "--fov", "viewAngle"):
            self.assertNotIn(marker, result.stdout)

    def test_launcher_uses_builtin_d3dx9_and_native_d3dxof(self) -> None:
        script = RUN.read_text(encoding="utf-8")
        self.assertIn("d3dx9_38=b", script)
        self.assertIn("d3dxof=n", script)
        self.assertNotIn("--desktop=", script)

    def test_launcher_does_not_rewrite_configs(self) -> None:
        script = RUN.read_text(encoding="utf-8")
        for marker in ("fix_graphics", "--fov", "viewAngle", "sed -i"):
            self.assertNotIn(marker, script)


if __name__ == "__main__":
    unittest.main()
