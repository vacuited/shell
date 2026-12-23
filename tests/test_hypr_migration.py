"""Unit tests for non-destructive Hyprland v1 -> v2 CLI config migration."""
from __future__ import annotations

import argparse
import contextlib
import importlib.util
import io
import json
import os
import shutil
import stat
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SHELL_ROOT = Path(__file__).resolve().parent.parent
UPDATER_PATH = SHELL_ROOT / "assets" / "scripts" / "vacuited_updater.py"


def load_updater_module():
    spec = importlib.util.spec_from_file_location("vacuited_updater_test", UPDATER_PATH)
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod
    spec.loader.exec_module(mod)
    return mod


class TestHyprMigration(unittest.TestCase):
    def setUp(self) -> None:
        self.mod = load_updater_module()
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self.home = self.root / "home"
        self.config_home = self.home / ".config"
        self.cache_dir = self.home / ".cache" / "vacuited" / "updater"
        self.state_dir = self.home / ".local" / "state" / "vacuited"
        self.hypr_dir = self.config_home / "hypr"
        self.hypr_dir.mkdir(parents=True, exist_ok=True)
        (self.home / ".local" / "bin").mkdir(parents=True, exist_ok=True)

        self._patches = [
            mock.patch.object(self.mod, "_HOME", self.home),
            mock.patch.object(self.mod, "CONFIG_HOME", self.config_home),
            mock.patch.object(self.mod, "CACHE_DIR", self.cache_dir),
            mock.patch.object(self.mod, "UPDATE_LOCK_PATH", self.cache_dir / "update.lock"),
            mock.patch.object(self.mod, "UPDATE_PID_PATH", self.cache_dir / "update.pid"),
            mock.patch.object(self.mod, "STATE_DIR", self.state_dir),
            mock.patch.object(self.mod, "META_PATH", self.state_dir / "install-meta.json"),
            mock.patch.object(self.mod, "META_LOCK_PATH", self.state_dir / ".meta.lock"),
            mock.patch.object(self.mod, "QS_DEST", self.config_home / "quickshell" / "caelestia"),
            mock.patch.object(self.mod, "SHELL_CACHE", self.cache_dir / "shell"),
            mock.patch.object(self.mod, "ABI_CHECK_BIN", self.root / "nonexistent-abi-check"),
            mock.patch.object(self.mod, "ABI_HOOK_FILE", self.root / "nonexistent-abi-hook"),
            mock.patch.object(self.mod, "CAELESTIA_SHIM_BIN", self.root / "nonexistent-shim"),
        ]
        for p in self._patches:
            p.start()

    def tearDown(self) -> None:
        for p in reversed(self._patches):
            p.stop()
        self._tmp.cleanup()

    def _assert_idempotent(self, text: str, is_lua: bool) -> tuple[str, list[str]]:
        once, changes = self.mod.transform_hypr_config_text(text, is_lua=is_lua)
        twice, changes2 = self.mod.transform_hypr_config_text(once, is_lua=is_lua)
        self.assertEqual(once, twice, f"Non-idempotent transform:\n1: {once!r}\n2: {twice!r}")
        self.assertEqual(changes2, [], f"Second pass reported changes: {changes2}")
        return once, changes

    def test_lua_real_dotfile_patterns(self) -> None:
        src = (
            'hl.on("hyprland.start", function()\n'
            '    hl.exec_cmd("caelestia shell -d")\n'
            'end)\n'
            'hl.bind("CTRL + ALT + R", hl.dsp.exec_cmd("qs -c caelestia kill; sleep .1; caelestia shell -d"))\n'
            'hl.bind("SUPER + R", hl.dsp.exec_cmd("caelestia shell -r"))\n'
            'hl.bind("SUPER + K", hl.dsp.exec_cmd("caelestia shell -k"))\n'
            'hl.bind("SUPER + T1", hl.dsp.exec_cmd("caelestia shell -r -d"))\n'
            'hl.bind("SUPER + T2", hl.dsp.exec_cmd("caelestia shell -d -r"))\n'
            'hl.bind("SUPER + T3", hl.dsp.exec_cmd("caelestia shell -rd"))\n'
            'hl.bind("SUPER + T4", hl.dsp.exec_cmd("caelestia shell -dr"))\n'
            'hl.bind("SUPER + S1", hl.dsp.global("caelestia:screenshotFreezeClip"))\n'
            "hl.bind('SUPER + S2', hl.dsp.global('caelestia:screenshotFreeze'))\n"
            'hl.bind("SUPER + S3", hl.dsp.global("caelestia:screenshotClip"))\n'
            "hl.bind('SUPER + S4', hl.dsp.global('caelestia:screenshot'))\n"
            'hl.bind("SUPER + F1", hl.dsp.exec_cmd("caelestia screenshot -rf"))\n'
            'hl.bind("SUPER + F2", hl.dsp.exec_cmd("caelestia screenshot -fr"))\n'
            'hl.bind("SUPER + F3", hl.dsp.exec_cmd("caelestia screenshot -r -f"))\n'
            'hl.bind("SUPER + F4", hl.dsp.exec_cmd("caelestia screenshot -f -r"))\n'
            'hl.bind("SUPER + F5", hl.dsp.exec_cmd("caelestia screenshot -r"))\n'
            'hl.bind("SUPER + V1", hl.dsp.exec_cmd("caelestia record"))\n'
            'hl.bind("SUPER + V2", hl.dsp.exec_cmd("caelestia record -s"))\n'
            'hl.bind("SUPER + V3", hl.dsp.exec_cmd("caelestia record -r"))\n'
            'hl.bind("SUPER + V4", hl.dsp.exec_cmd("caelestia record -rs"))\n'
            'hl.bind("SUPER + V5", hl.dsp.exec_cmd("caelestia record -sr"))\n'
            'hl.bind("SUPER + V6", hl.dsp.exec_cmd("caelestia record -r -s"))\n'
            'hl.bind("SUPER + V7", hl.dsp.exec_cmd("caelestia record -s -r"))\n'
            'hl.bind("SUPER + C1", hl.dsp.exec_cmd("pkill fuzzel ||caelestia clipboard"))\n'
            'hl.bind("SUPER + C2", hl.dsp.exec_cmd("pkill fuzzel ||caelestia clipboard -d"))\n'
            'hl.bind("SUPER + C3", hl.dsp.exec_cmd("pkill fuzzel ||caelestia emoji -p"))\n'
            'hl.bind("SUPER + C4", hl.dsp.exec_cmd("caelestia clipboard"))\n'
            'hl.bind("SUPER + C5", hl.dsp.exec_cmd("caelestia clipboard -d"))\n'
            'hl.bind("SUPER + C6", hl.dsp.exec_cmd("caelestia emoji -p"))\n'
            'hl.exec_cmd("caelestia shell toaster error " .. msg)\n'
            'hl.exec_cmd("caelestia shell drawers toggle launcher")\n'
            'hl.exec_cmd("caelestia shell ipc notifs clear")\n'
        )
        expected = (
            'hl.on("hyprland.start", function()\n'
            '    hl.exec_cmd("caelestia shell start -d")\n'
            'end)\n'
            'hl.bind("CTRL + ALT + R", hl.dsp.exec_cmd("caelestia shell restart -d"))\n'
            'hl.bind("SUPER + R", hl.dsp.exec_cmd("caelestia shell restart"))\n'
            'hl.bind("SUPER + K", hl.dsp.exec_cmd("caelestia shell stop"))\n'
            'hl.bind("SUPER + T1", hl.dsp.exec_cmd("caelestia shell restart -d"))\n'
            'hl.bind("SUPER + T2", hl.dsp.exec_cmd("caelestia shell restart -d"))\n'
            'hl.bind("SUPER + T3", hl.dsp.exec_cmd("caelestia shell restart -d"))\n'
            'hl.bind("SUPER + T4", hl.dsp.exec_cmd("caelestia shell restart -d"))\n'
            'hl.bind("SUPER + S1", hl.dsp.exec_cmd("caelestia screenshot region -e -c"))\n'
            "hl.bind('SUPER + S2', hl.dsp.exec_cmd('caelestia screenshot region -e'))\n"
            'hl.bind("SUPER + S3", hl.dsp.exec_cmd("caelestia screenshot region -c"))\n'
            "hl.bind('SUPER + S4', hl.dsp.exec_cmd('caelestia screenshot region'))\n"
            'hl.bind("SUPER + F1", hl.dsp.exec_cmd("caelestia screenshot region -e"))\n'
            'hl.bind("SUPER + F2", hl.dsp.exec_cmd("caelestia screenshot region -e"))\n'
            'hl.bind("SUPER + F3", hl.dsp.exec_cmd("caelestia screenshot region -e"))\n'
            'hl.bind("SUPER + F4", hl.dsp.exec_cmd("caelestia screenshot region -e"))\n'
            'hl.bind("SUPER + F5", hl.dsp.exec_cmd("caelestia screenshot region"))\n'
            'hl.bind("SUPER + V1", hl.dsp.exec_cmd("caelestia record toggle"))\n'
            'hl.bind("SUPER + V2", hl.dsp.exec_cmd("caelestia record toggle -s"))\n'
            'hl.bind("SUPER + V3", hl.dsp.exec_cmd("caelestia record toggle region"))\n'
            'hl.bind("SUPER + V4", hl.dsp.exec_cmd("caelestia record toggle region -s"))\n'
            'hl.bind("SUPER + V5", hl.dsp.exec_cmd("caelestia record toggle region -s"))\n'
            'hl.bind("SUPER + V6", hl.dsp.exec_cmd("caelestia record toggle region -s"))\n'
            'hl.bind("SUPER + V7", hl.dsp.exec_cmd("caelestia record toggle region -s"))\n'
            'hl.bind("SUPER + C1", hl.dsp.exec_cmd("pkill fuzzel || caelestia clipboard pick"))\n'
            'hl.bind("SUPER + C2", hl.dsp.exec_cmd("pkill fuzzel || caelestia clipboard delete"))\n'
            'hl.bind("SUPER + C3", hl.dsp.exec_cmd("pkill fuzzel || caelestia emoji pick"))\n'
            'hl.bind("SUPER + C4", hl.dsp.exec_cmd("caelestia clipboard pick"))\n'
            'hl.bind("SUPER + C5", hl.dsp.exec_cmd("caelestia clipboard delete"))\n'
            'hl.bind("SUPER + C6", hl.dsp.exec_cmd("caelestia emoji pick"))\n'
            'hl.exec_cmd("caelestia shell ipc toaster error " .. msg)\n'
            'hl.exec_cmd("caelestia shell ipc drawers toggle launcher")\n'
            'hl.exec_cmd("caelestia shell ipc notifs clear")\n'
        )
        out, changes = self._assert_idempotent(src, is_lua=True)
        self.assertEqual(out, expected)
        self.assertIn("shell start/stop/restart", changes)
        self.assertIn("screenshot region", changes)
        self.assertIn("record toggle", changes)
        self.assertIn("clipboard/emoji", changes)
        self.assertIn("shell ipc", changes)

    def test_legacy_conf_patterns(self) -> None:
        src = (
            "exec-once = caelestia shell -d\r\n"
            "bind = SUPER SHIFT, S, global, caelestia:screenshotFreeze\r\n"
            "bind = SUPER SHIFT ALT, S, global, caelestia:screenshotFreezeClip\r\n"
            "bind = SUPER ALT, S, global, caelestia:screenshotClip\r\n"
            "bind = SUPER, Print, global, caelestia:screenshot\r\n"
            "bind = SUPER, R, exec, caelestia record\r\n"
            "bind = SUPER, V, exec, pkill fuzzel || caelestia clipboard"
        )
        expected = (
            "exec-once = caelestia shell start -d\r\n"
            "bind = SUPER SHIFT, S, exec, caelestia screenshot region -e\r\n"
            "bind = SUPER SHIFT ALT, S, exec, caelestia screenshot region -e -c\r\n"
            "bind = SUPER ALT, S, exec, caelestia screenshot region -c\r\n"
            "bind = SUPER, Print, exec, caelestia screenshot region\r\n"
            "bind = SUPER, R, exec, caelestia record toggle\r\n"
            "bind = SUPER, V, exec, pkill fuzzel || caelestia clipboard pick"
        )
        out, changes = self._assert_idempotent(src, is_lua=False)
        self.assertEqual(out, expected)
        self.assertTrue(changes)

    def test_comments_are_untouched(self) -> None:
        lua_src = (
            "-- caelestia shell -d\n"
            "   -- hl.dsp.global('caelestia:screenshotFreeze')\n"
            "-- caelestia record\n"
            "hl.exec_cmd('caelestia shell start -d')\n"
        )
        out, changes = self._assert_idempotent(lua_src, is_lua=True)
        self.assertEqual(out, lua_src)
        self.assertEqual(changes, [])

        conf_src = (
            "# caelestia shell -d\n"
            "  # bind = SUPER SHIFT, S, global, caelestia:screenshotFreeze\n"
            "# caelestia clipboard -d\n"
            "exec-once = caelestia shell start -d\n"
        )
        out_c, changes_c = self._assert_idempotent(conf_src, is_lua=False)
        self.assertEqual(out_c, conf_src)
        self.assertEqual(changes_c, [])

    def test_ignored_backup_and_git_files_and_case_suffix(self) -> None:
        sub = self.hypr_dir / "hyprland"
        sub.mkdir()
        git_dir = self.hypr_dir / ".git"
        git_dir.mkdir()

        stale = 'hl.exec_cmd("caelestia shell -d")\n'
        ignored_paths = [
            sub / "keybinds.lua.bak",
            sub / "keybinds.lua.v1.bak",
            sub / "keybinds.lua.new",
            sub / "keybinds.lua.orig",
            sub / "keybinds.lua.old",
            sub / "keybinds.lua.swp",
            sub / "keybinds.lua.tmp",
            sub / "keybinds.bak.lua",
            sub / "keybinds.LUA",
            sub / "keybinds.CONF",
            git_dir / "hook.lua",
        ]
        for p in ignored_paths:
            p.write_text(stale, encoding="utf-8")

        active_lua = sub / "execs.lua"
        active_lua.write_text(stale, encoding="utf-8")
        hypr_user = self.config_home / "caelestia" / "hypr-user.lua"
        hypr_user.parent.mkdir(parents=True, exist_ok=True)
        hypr_user.write_text(stale, encoding="utf-8")

        found = {p.resolve() for p in self.mod.iter_hypr_config_files()}
        self.assertEqual(found, {active_lua.resolve(), hypr_user.resolve()})

        migrated = self.mod.migrate_hypr_configs(dry_run=False, emit_events=False, reload_hypr=False)
        self.assertEqual(len(migrated), 2)
        for p in ignored_paths:
            self.assertEqual(p.read_text(encoding="utf-8"), stale, f"{p} should not be modified")
        self.assertEqual(self.mod.detect_stale_hypr_configs(), [])

    def test_symlink_preservation_dedup_cycle_guard_and_single_backup(self) -> None:
        real_dir = self.root / "dotfiles" / "hypr"
        real_dir.mkdir(parents=True)
        real_file = real_dir / "keybinds.lua"
        original = 'hl.exec_cmd("caelestia shell -d")\n'
        real_file.write_text(original, encoding="utf-8")
        os.chmod(real_file, 0o640)

        link_a = self.hypr_dir / "keybinds.lua"
        link_b = self.hypr_dir / "keybinds_alias.lua"
        link_a.symlink_to(real_file)
        link_b.symlink_to(real_file)
        # Directory symlink cycle back to hypr_dir
        (self.hypr_dir / "loop").symlink_to(self.hypr_dir)

        found = self.mod.iter_hypr_config_files()
        self.assertEqual(len(found), 1)

        # Dry run must not write or create backup
        dry = self.mod.migrate_hypr_configs(dry_run=True, emit_events=False, reload_hypr=False)
        self.assertEqual(len(dry), 1)
        self.assertEqual(real_file.read_text(encoding="utf-8"), original)
        bak = real_file.with_name("keybinds.lua.v1.bak")
        self.assertFalse(bak.exists())

        # Actual migration preserves symlink, mode, and creates .v1.bak once
        with mock.patch.dict(os.environ, {"HYPRLAND_INSTANCE_SIGNATURE": ""}, clear=False):
            migrated = self.mod.migrate_hypr_configs(dry_run=False, emit_events=False, reload_hypr=True)
        self.assertEqual(len(migrated), 1)
        self.assertTrue(link_a.is_symlink())
        self.assertEqual(link_a.resolve(), real_file.resolve())
        self.assertEqual(real_file.read_text(encoding="utf-8"), 'hl.exec_cmd("caelestia shell start -d")\n')
        self.assertEqual(stat.S_IMODE(os.stat(real_file).st_mode), 0o640)
        self.assertTrue(bak.is_file())
        self.assertEqual(bak.read_text(encoding="utf-8"), original)

        # Re-introduce v1 content and migrate again: existing .v1.bak must NOT be overwritten
        real_file.write_text('hl.exec_cmd("caelestia shell -k")\n', encoding="utf-8")
        self.mod.migrate_hypr_configs(dry_run=False, emit_events=False, reload_hypr=False)
        self.assertEqual(real_file.read_text(encoding="utf-8"), 'hl.exec_cmd("caelestia shell stop")\n')
        self.assertEqual(bak.read_text(encoding="utf-8"), original)

    def test_crlf_preserved_on_disk(self) -> None:
        p = self.hypr_dir / "execs.conf"
        p.write_bytes(b"exec-once = caelestia shell -d\r\n")
        self.mod.migrate_hypr_configs(dry_run=False, emit_events=False, reload_hypr=False)
        self.assertEqual(p.read_bytes(), b"exec-once = caelestia shell start -d\r\n")

    def test_detect_system_sync_and_cmd_sync_system_without_pkexec(self) -> None:
        stale_file = self.hypr_dir / "execs.lua"
        stale_file.write_text('hl.exec_cmd("caelestia shell -d")\n', encoding="utf-8")

        def fake_which(name: str):
            if name == "pacman":
                return None
            if name == "pkexec":
                raise AssertionError("pkexec must not be looked up or invoked for Hyprland-only migration")
            if name == "hyprctl":
                return None
            return shutil.which(name)

        buf = io.StringIO()
        with (
            mock.patch.object(self.mod.shutil, "which", side_effect=fake_which),
            mock.patch.object(self.mod, "run_streamed", side_effect=AssertionError("run_streamed must not be called")),
        ):
            sync_info = self.mod.detect_system_sync()
            self.assertTrue(sync_info["needed"])
            self.assertFalse(sync_info["needAbiHook"])
            self.assertFalse(sync_info["needCliShim"])
            self.assertTrue(sync_info["needHyprMigration"])
            self.assertEqual(sync_info["hyprMigrationFiles"], [str(stale_file)])
            self.assertIn("Hyprland v1 keybinds/autostart", sync_info["reasons"])

            with contextlib.redirect_stdout(buf):
                rc = self.mod.cmd_sync_system(argparse.Namespace())

        self.assertEqual(rc, 0)
        events = [json.loads(line) for line in buf.getvalue().splitlines() if line.strip()]
        done = [e for e in events if e.get("type") == "done"]
        self.assertEqual(len(done), 1)
        self.assertTrue(done[0]["ok"])
        self.assertFalse(done[0]["systemSync"]["needHyprMigration"])
        self.assertFalse(done[0]["systemSync"]["needed"])
        self.assertEqual(stale_file.read_text(encoding="utf-8"), 'hl.exec_cmd("caelestia shell start -d")\n')

    def test_cmd_migrate_hypr_cli(self) -> None:
        stale_file = self.hypr_dir / "keybinds.lua"
        stale_file.write_text('hl.exec_cmd("caelestia record -r")\n', encoding="utf-8")

        dry_buf = io.StringIO()
        with contextlib.redirect_stdout(dry_buf):
            rc = self.mod.cmd_migrate_hypr(argparse.Namespace(dry_run=True, no_reload=True))
        self.assertEqual(rc, 0)
        self.assertIn("[dry-run]", dry_buf.getvalue())
        self.assertIn("record toggle", dry_buf.getvalue())
        self.assertEqual(stale_file.read_text(encoding="utf-8"), 'hl.exec_cmd("caelestia record -r")\n')

        run_buf = io.StringIO()
        with contextlib.redirect_stdout(run_buf):
            rc = self.mod.cmd_migrate_hypr(argparse.Namespace(dry_run=False, no_reload=True))
        self.assertEqual(rc, 0)
        self.assertIn("Migrated", run_buf.getvalue())
        self.assertEqual(stale_file.read_text(encoding="utf-8"), 'hl.exec_cmd("caelestia record toggle region")\n')

        # Second pass produces zero output
        empty_buf = io.StringIO()
        with contextlib.redirect_stdout(empty_buf):
            rc = self.mod.cmd_migrate_hypr(argparse.Namespace(dry_run=False, no_reload=True))
        self.assertEqual(rc, 0)
        self.assertEqual(empty_buf.getvalue(), "")


if __name__ == "__main__":
    unittest.main(verbosity=2)
