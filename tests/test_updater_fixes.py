"""Regression tests for vacuited_updater.py and shell/install.sh fixes."""
from __future__ import annotations

import argparse
import contextlib
import importlib.util
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SHELL_ROOT = Path(__file__).resolve().parent.parent
UPDATER_PATH = SHELL_ROOT / "assets" / "scripts" / "vacuited_updater.py"
INSTALL_SH = SHELL_ROOT / "install.sh"


def load_updater_module():
    spec = importlib.util.spec_from_file_location("vacuited_updater_fixes_test", UPDATER_PATH)
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod
    spec.loader.exec_module(mod)
    return mod


def parse_ndjson(text: str) -> list[dict]:
    events: list[dict] = []
    for line in text.splitlines():
        line = line.strip()
        if not line:
            continue
        events.append(json.loads(line))
    return events


class TestResetCmakeBuildCache(unittest.TestCase):
    def setUp(self) -> None:
        self.mod = load_updater_module()
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self.src = self.root / "src"
        self.src.mkdir()
        self.build = self.root / "build"
        self.build.mkdir()

    def tearDown(self) -> None:
        self._tmp.cleanup()

    def _write_cache(
        self,
        *,
        home: str | None = None,
        generator: str = "Ninja",
        prefix: str = "/usr",
        qmldir: str = "/usr/lib/qt6/qml",
    ) -> None:
        self.build.mkdir(parents=True, exist_ok=True)
        lines = [
            f"CMAKE_HOME_DIRECTORY:INTERNAL={home if home is not None else self.src.resolve()}",
            f"CMAKE_GENERATOR:INTERNAL={generator}",
            f"CMAKE_INSTALL_PREFIX:PATH={prefix}",
            f"INSTALL_QMLDIR:STRING={qmldir}",
        ]
        (self.build / "CMakeCache.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")

    def test_preserves_matching_cache(self) -> None:
        self._write_cache()
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            self.mod.reset_cmake_build_if_mismatched(
                self.build,
                self.src,
                component="shell",
                install_prefix="/usr",
                qt_qml_dir="/usr/lib/qt6/qml",
            )
        self.assertTrue((self.build / "CMakeCache.txt").is_file())
        self.assertEqual(buf.getvalue(), "")

    def test_resets_on_mismatched_home(self) -> None:
        self._write_cache(home=str(self.root / "other-src"))
        with contextlib.redirect_stdout(io.StringIO()):
            self.mod.reset_cmake_build_if_mismatched(
                self.build, self.src, component="shell", install_prefix="/usr", qt_qml_dir="/usr/lib/qt6/qml"
            )
        self.assertFalse(self.build.exists())

    def test_resets_on_mismatched_generator(self) -> None:
        self._write_cache(generator="Unix Makefiles")
        with contextlib.redirect_stdout(io.StringIO()):
            self.mod.reset_cmake_build_if_mismatched(
                self.build, self.src, component="shell", install_prefix="/usr", qt_qml_dir="/usr/lib/qt6/qml"
            )
        self.assertFalse(self.build.exists())

    def test_resets_on_mismatched_prefix(self) -> None:
        self._write_cache(prefix="/usr/local")
        with contextlib.redirect_stdout(io.StringIO()):
            self.mod.reset_cmake_build_if_mismatched(
                self.build, self.src, component="shell", install_prefix="/usr", qt_qml_dir="/usr/lib/qt6/qml"
            )
        self.assertFalse(self.build.exists())

    def test_resets_on_mismatched_qmldir(self) -> None:
        self._write_cache(qmldir="/usr/lib64/qt6/qml")
        with contextlib.redirect_stdout(io.StringIO()):
            self.mod.reset_cmake_build_if_mismatched(
                self.build, self.src, component="shell", install_prefix="/usr", qt_qml_dir="/usr/lib/qt6/qml"
            )
        self.assertFalse(self.build.exists())

    def test_resets_cli_on_missing_ftxui_ref(self) -> None:
        local_prefix = str(self.root / ".local")
        self._write_cache(prefix=local_prefix)
        missing_lib = "/usr/lib/libftxui-does-not-exist-test.so"
        (self.build / "build.ninja").write_text(f"LINK_LIBRARIES = {missing_lib}\n", encoding="utf-8")
        with contextlib.redirect_stdout(io.StringIO()):
            self.mod.reset_cmake_build_if_mismatched(
                self.build, self.src, component="cli", install_prefix=local_prefix
            )
        self.assertFalse(self.build.exists())


class TestExtractCmakeErrorDetail(unittest.TestCase):
    def setUp(self) -> None:
        self.mod = load_updater_module()

    def test_multiline_cmake_error_skips_noise(self) -> None:
        lines = [
            "-- Configuring incomplete, errors occurred!",
            "Call Stack (most recent call first):",
            "  CMakeLists.txt:20 (add_subdirectory)",
            "CMake Error at plugin/CMakeLists.txt:13 (find_package):",
            '  Could not find a package configuration file provided by "Protobuf" with any',
            "  of the following names:",
            'See also "/tmp/CMakeOutput.log".',
            "Configuring incomplete, errors occurred!",
        ]
        detail = self.mod._extract_cmake_error_detail(lines)
        self.assertIn("CMake Error at plugin/CMakeLists.txt:13 (find_package):", detail)
        self.assertIn('Could not find a package configuration file provided by "Protobuf"', detail)

    def test_pkg_check_modules_missing(self) -> None:
        lines = [
            "-- Checking for module 'libqalculate'",
            "--   No package 'libqalculate' found",
            "-- Configuring incomplete, errors occurred!",
        ]
        detail = self.mod._extract_cmake_error_detail(lines)
        self.assertEqual(detail, "-- No package 'libqalculate' found")

    def test_qt_version_error(self) -> None:
        lines = [
            "Qt6Core requires at least version 6.10",
            "Configuring incomplete, errors occurred!",
        ]
        detail = self.mod._extract_cmake_error_detail(lines)
        self.assertEqual(detail, "Qt6Core requires at least version 6.10")

    def test_compiler_fatal_error(self) -> None:
        lines = [
            "[3/10] Building CXX object foo.cpp.o",
            "/tmp/src/foo.cpp:12:10: fatal error: missing.hpp: No such file or directory",
            "compilation terminated.",
        ]
        detail = self.mod._extract_cmake_error_detail(lines)
        self.assertIn("fatal error: missing.hpp", detail)

    def test_noise_only_returns_empty(self) -> None:
        lines = [
            "Call Stack (most recent call first):",
            "-- Configuring incomplete, errors occurred!",
            'See also "/tmp/CMakeOutput.log".',
        ]
        self.assertEqual(self.mod._extract_cmake_error_detail(lines), "")


class TestCmdUpdateFlows(unittest.TestCase):
    def setUp(self) -> None:
        self.mod = load_updater_module()
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self.home = self.root / "home"
        self.cache_dir = self.home / ".cache" / "vacuited" / "updater"
        self.shell_cache = self.cache_dir / "shell"
        self.cli_cache = self.cache_dir / "cli"
        self.build_dir = self.home / ".cache" / "vacuited" / "shell-build"
        self.state_dir = self.home / ".local" / "state" / "vacuited"
        self.fake_caelestia_cfg = self.root / "caelestiaConfig.cmake"
        self.fake_caelestia_cfg.write_text("# dummy\n", encoding="utf-8")

        for d in (self.shell_cache / ".git", self.cli_cache / ".git", self.build_dir, self.state_dir):
            d.mkdir(parents=True, exist_ok=True)

        self._orig_path_is_file = Path.is_file

        def patched_is_file(path_obj: Path) -> bool:
            if str(path_obj) == "/usr/lib/cmake/caelestia/caelestiaConfig.cmake":
                return True
            return self._orig_path_is_file(path_obj)

        self._patches = [
            mock.patch.object(self.mod, "_HOME", self.home),
            mock.patch.object(self.mod, "CACHE_DIR", self.cache_dir),
            mock.patch.object(self.mod, "SHELL_CACHE", self.shell_cache),
            mock.patch.object(self.mod, "CLI_CACHE", self.cli_cache),
            mock.patch.object(self.mod, "BUILD_DIR", self.build_dir),
            mock.patch.object(self.mod, "STATE_DIR", self.state_dir),
            mock.patch.object(self.mod, "META_PATH", self.state_dir / "install-meta.json"),
            mock.patch.object(self.mod, "META_LOCK_PATH", self.state_dir / ".meta.lock"),
            mock.patch.object(self.mod, "UPDATE_LOCK_PATH", self.cache_dir / "update.lock"),
            mock.patch.object(self.mod, "UPDATE_PID_PATH", self.cache_dir / "update.pid"),
            mock.patch.object(self.mod, "CHECK_CACHE_PATH", self.cache_dir / "check-cache.json"),
            mock.patch.object(self.mod, "detect_active_tape_name", return_value=""),
            mock.patch.object(Path, "is_file", patched_is_file),
        ]
        for p in self._patches:
            p.start()

    def tearDown(self) -> None:
        for p in reversed(self._patches):
            p.stop()
        self._tmp.cleanup()

    def _run_update(self, target: str, *, force_rebuild: bool = False) -> tuple[int, list[dict]]:
        args = argparse.Namespace(
            target=target,
            plugin_rebuild="yes" if target == "shell" else "auto",
            force_rebuild=force_rebuild,
            no_restart=True,
        )
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            rc = self.mod.cmd_update(args)
        return rc, parse_ndjson(buf.getvalue())

    def test_cli_only_ftxui_rejects_stale_cache_without_aur_ftxui(self) -> None:
        (self.cli_cache / "install.sh").write_text("ftxui_broken_static_lib() { :; }\n", encoding="utf-8")
        with (
            mock.patch.object(self.mod, "inspect_ftxui_health", return_value=("broken_static", "/usr/lib/libftxui-component.a")),
            mock.patch.object(self.mod, "sync_git_cache", side_effect=RuntimeError("offline")),
        ):
            rc, events = self._run_update("cli")
        self.assertEqual(rc, 1)
        err = next(e for e in events if e.get("type") == "error")
        self.assertTrue(err["canTerminalFallback"])
        self.assertIn("/tmp/vacuited-cli", err["terminalCommand"])
        self.assertIn("aur/ftxui", err["message"])

    def test_cli_only_ftxui_uses_cache_when_aur_ftxui_present(self) -> None:
        (self.cli_cache / "install.sh").write_text(
            "ftxui_broken_static_lib() { :; }\naur_targets+=(\"aur/ftxui\")\n",
            encoding="utf-8",
        )
        with (
            mock.patch.object(self.mod, "inspect_ftxui_health", return_value=("broken_static", "/usr/lib/libftxui-component.a")),
            mock.patch.object(self.mod, "sync_git_cache", return_value="9f60dda") as sync_mock,
        ):
            rc, events = self._run_update("cli")
        sync_mock.assert_called_once()
        self.assertEqual(rc, 1)
        err = next(e for e in events if e.get("type") == "error")
        self.assertTrue(err["canTerminalFallback"])
        self.assertIn(str(self.cli_cache), err["terminalCommand"])
        self.assertNotIn("/tmp/vacuited-cli", err["terminalCommand"])

    def test_shell_plus_cli_ftxui_rejects_stale_shell_cache(self) -> None:
        (self.shell_cache / "install.sh").write_text("# caelestia-lib --update-cli\n", encoding="utf-8")
        with (
            mock.patch.dict(os.environ, {"VACUITED_UPDATER_REEXEC": "1", "VACUITED_SHELL_CACHE_SYNCED": "1"}),
            mock.patch.object(self.mod, "read_repo_meta", return_value=("7d7c8034", "2.6.0")),
            mock.patch.object(self.mod, "inspect_ftxui_health", return_value=("broken_static", "/usr/lib/libftxui-component.a")),
        ):
            rc, events = self._run_update("all")
        self.assertEqual(rc, 1)
        err = next(e for e in events if e.get("type") == "error")
        self.assertTrue(err["canTerminalFallback"])
        self.assertIn("/tmp/vacuited-shell", err["terminalCommand"])
        self.assertNotIn("v1 → v2", err["message"])
        self.assertIn("fix ftxui", err["message"])

    def test_shell_plus_cli_ftxui_uses_hardened_shell_cache(self) -> None:
        (self.shell_cache / "install.sh").write_text(
            "# caelestia-lib --update-cli _in_updater_cache\n",
            encoding="utf-8",
        )
        with (
            mock.patch.dict(os.environ, {"VACUITED_UPDATER_REEXEC": "1", "VACUITED_SHELL_CACHE_SYNCED": "1"}),
            mock.patch.object(self.mod, "read_repo_meta", return_value=("7d7c8034", "2.6.0")),
            mock.patch.object(self.mod, "inspect_ftxui_health", return_value=("broken_static", "/usr/lib/libftxui-component.a")),
        ):
            rc, events = self._run_update("all")
        self.assertEqual(rc, 1)
        err = next(e for e in events if e.get("type") == "error")
        self.assertTrue(err["canTerminalFallback"])
        self.assertIn(str(self.shell_cache), err["terminalCommand"])
        self.assertNotIn("/tmp/vacuited-shell", err["terminalCommand"])

    def test_shell_cmake_retries_once_on_cached_build_failure_and_succeeds(self) -> None:
        (self.build_dir / "CMakeCache.txt").write_text(
            f"CMAKE_HOME_DIRECTORY:INTERNAL={self.shell_cache.resolve()}\n"
            "CMAKE_GENERATOR:INTERNAL=Ninja\n"
            "CMAKE_INSTALL_PREFIX:PATH=/usr\n"
            "INSTALL_QMLDIR:STRING=/usr/lib/qt6/qml\n",
            encoding="utf-8",
        )
        sentinel = self.build_dir / "stale-sentinel"
        sentinel.write_text("stale", encoding="utf-8")

        calls: list[list[str]] = []

        def fake_run_streamed(cmd, cwd=None, env=None, component="", on_line=None):
            calls.append(list(cmd))
            if cmd[0] == "cmake" and "-S" in cmd:
                if len([c for c in calls if c[0] == "cmake" and "-S" in c]) == 1:
                    if on_line:
                        on_line("CMake Error: stale cache")
                    return 1
                return 0
            return 0

        with (
            mock.patch.dict(os.environ, {"VACUITED_UPDATER_REEXEC": "1", "VACUITED_SHELL_CACHE_SYNCED": "1"}),
            mock.patch.object(self.mod, "read_repo_meta", return_value=("7d7c8034", "2.6.0")),
            mock.patch.object(self.mod, "detect_qt_qml_dir", return_value="/usr/lib/qt6/qml"),
            mock.patch.object(self.mod, "run_streamed", side_effect=fake_run_streamed),
            mock.patch.object(self.mod.shutil, "which", return_value="/usr/bin/pkexec"),
            mock.patch.object(self.mod, "verify_plugin_install"),
            mock.patch.object(self.mod, "compile_standalone_shaders"),
            mock.patch.object(self.mod, "validate_shell_source"),
            mock.patch.object(self.mod, "create_backup"),
            mock.patch.object(self.mod, "deploy_qml_tree"),
            mock.patch.object(self.mod, "ensure_user_login_path"),
            mock.patch.object(self.mod, "migrate_active_tape_manifest"),
            mock.patch.object(self.mod, "migrate_hypr_configs"),
        ):
            rc, events = self._run_update("shell")

        self.assertEqual(rc, 0)
        self.assertFalse(sentinel.exists(), "Stale build dir should have been wiped before retry")
        cmake_config_calls = [c for c in calls if c[0] == "cmake" and "-S" in c]
        self.assertEqual(len(cmake_config_calls), 2)
        self.assertTrue(any(e.get("type") == "done" and e.get("ok") for e in events))

    def test_shell_cmake_failure_emits_detail_and_terminal_fallback(self) -> None:
        def fake_run_streamed(cmd, cwd=None, env=None, component="", on_line=None):
            if cmd[0] == "cmake" and "-S" in cmd:
                if on_line:
                    on_line("CMake Error at plugin/CMakeLists.txt:13 (find_package):")
                    on_line('  Could not find a package configuration file provided by "Protobuf"')
                    on_line("Call Stack (most recent call first):")
                    on_line("-- Configuring incomplete, errors occurred!")
                return 1
            return 0

        with (
            mock.patch.dict(os.environ, {"VACUITED_UPDATER_REEXEC": "1", "VACUITED_SHELL_CACHE_SYNCED": "1"}),
            mock.patch.object(self.mod, "read_repo_meta", return_value=("7d7c8034", "2.6.0")),
            mock.patch.object(self.mod, "detect_qt_qml_dir", return_value="/usr/lib/qt6/qml"),
            mock.patch.object(self.mod, "run_streamed", side_effect=fake_run_streamed),
        ):
            rc, events = self._run_update("shell")

        self.assertEqual(rc, 1)
        err = next(e for e in events if e.get("type") == "error")
        self.assertTrue(err["canTerminalFallback"])
        self.assertIn("./install.sh --clean --skip-cli", err["terminalCommand"])
        self.assertIn("Protobuf", err["message"])
        self.assertIn("CMake configure failed (exit 1):", err["message"])


class TestInstallShUpdaterCacheGuard(unittest.TestCase):
    def _stage_layout(self, base: Path, shell_rel: str, cli_rel: str) -> tuple[Path, Path]:
        shell_dir = base / shell_rel
        cli_dir = base / cli_rel
        shell_dir.mkdir(parents=True, exist_ok=True)
        (cli_dir / "src").mkdir(parents=True, exist_ok=True)
        shutil.copy2(INSTALL_SH, shell_dir / "install.sh")
        (shell_dir / "install.sh").chmod(0o755)
        (shell_dir / "shell.qml").write_text("// stub\n", encoding="utf-8")
        (shell_dir / "CMakeLists.txt").write_text("# stub\n", encoding="utf-8")
        (shell_dir / "LICENSE").write_text("MIT\n", encoding="utf-8")
        for d in ("assets", "components", "daemons", "modules", "services", "utils"):
            (shell_dir / d).mkdir(exist_ok=True)
        (cli_dir / "CMakeLists.txt").write_text("# stub\n", encoding="utf-8")
        (cli_dir / "src" / "main.cpp").write_text("int main() { return 0; }\n", encoding="utf-8")
        (cli_dir / "install.sh").write_text("#!/usr/bin/env bash\necho SIBLING_CLI_USED\n", encoding="utf-8")
        (cli_dir / "install.sh").chmod(0o755)
        return shell_dir, cli_dir

    def _run_dry_install_cli(self, shell_dir: Path, cache_home: Path, cfg_home: Path, state_home: Path) -> subprocess.CompletedProcess[str]:
        env = os.environ.copy()
        env["XDG_CACHE_HOME"] = str(cache_home)
        env["XDG_CONFIG_HOME"] = str(cfg_home)
        env["XDG_STATE_HOME"] = str(state_home)
        return subprocess.run(
            ["bash", str(shell_dir / "install.sh"), "--dry-run", "-y", "--skip-deps", "--update-cli", "--skip-hypr", "--no-hardware"],
            env=env,
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )

    def test_updater_cache_shell_ignores_sibling_cli(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cache_home = root / "cache"
            shell_dir, _ = self._stage_layout(
                cache_home,
                "vacuited/updater/shell",
                "vacuited/updater/cli",
            )
            res = self._run_dry_install_cli(shell_dir, cache_home, root / "cfg", root / "state")
            combined = res.stdout + res.stderr
            self.assertEqual(res.returncode, 0, combined)
            self.assertNotIn("SIBLING_CLI_USED", combined)
            self.assertIn(str(cache_home / "vacuited" / "cli"), combined)

    def test_meta_workspace_shell_uses_sibling_cli(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            shell_dir, _ = self._stage_layout(root / "workspace", "shell", "cli")
            res = self._run_dry_install_cli(shell_dir, root / "cache", root / "cfg", root / "state")
            combined = res.stdout + res.stderr
            self.assertEqual(res.returncode, 0, combined)
            self.assertIn("SIBLING_CLI_USED", combined)


if __name__ == "__main__":
    unittest.main()
