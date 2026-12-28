"""Regression tests for AI sidebar vision gating and screenshot capture."""
from __future__ import annotations

import base64
import importlib.util
import json
import os
import tempfile
from pathlib import Path
from unittest import mock

from qs_harness import SHELL_V2, run_qml

BAD_LOG_MARKERS = (
    "ERROR",
    "Failed to load configuration",
    "ReferenceError",
    "TypeError",
    "WARN scene:",
    "Binding loop detected",
    "Cannot assign",
    "Invalid property assignment",
    "is not a type",
)


def _load_ai_tools():
    script_path = SHELL_V2 / "assets/scripts/ai_tools.py"
    spec = importlib.util.spec_from_file_location("ai_tools_under_test", script_path)
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def test_static_vision_contracts() -> None:
    ai_engine = (SHELL_V2 / "services/AiEngine.qml").read_text(encoding="utf-8")
    for forbidden in ("isVisionCapable", "isVisionCapableModel", "isCurrentModelVisionCapable"):
        assert forbidden not in ai_engine, f"AiEngine.qml still contains hardcoded vision helper: {forbidden}"
    assert "resizer" not in ai_engine.lower(), "AiEngine.qml still contains 'resizer'"
    assert "readonly property bool visionEnabled:" in ai_engine
    assert "if (enableVis) {" in ai_engine
    assert "if (mIdx === historyLimit - 1 && msg.isUser && currentTurnAttachedImage)" in ai_engine
    assert "currentTurnAttachedImageMime" in ai_engine
    assert "lastCapturedImageMime" in ai_engine
    assert "Never use caelestia_command with 'screenshot'" in ai_engine
    assert "does NOT return an image to you" in ai_engine

    composer = (SHELL_V2 / "modules/sidebar/ai/PromptComposer.qml").read_text(encoding="utf-8")
    assert "visible: AiEngine.visionEnabled" in composer
    assert "isCurrentModelVisionCapable" not in composer

    panel = (SHELL_V2 / "modules/nexus/pages/panels/AiToolsPanel.qml").read_text(encoding="utf-8")
    assert "MiMo" not in panel
    print("PASS: test_static_vision_contracts")


def test_ai_tools_take_screenshot_unit() -> None:
    mod = _load_ai_tools()
    raw_path = "/tmp/caelestia_ai_screen.png"
    opt_path = "/tmp/caelestia_ai_screen.jpg"
    png_bytes = b"\x89PNG\r\n\x1a\nfakepng"
    jpg_bytes = b"\xff\xd8\xff\xe0fakejpg"

    def _cleanup() -> None:
        for p in (raw_path, opt_path):
            try:
                os.remove(p)
            except FileNotFoundError:
                pass

    try:
        # 1. Focused monitor via hyprctl + magick JPEG optimization
        calls: list[list[str]] = []

        def fake_run_jpeg(argv, timeout=30, input_text=None):
            calls.append(list(argv))
            if argv[0] == "hyprctl":
                return True, json.dumps([
                    {"name": "HDMI-A-1", "focused": False},
                    {"name": "DP-1", "focused": True},
                ])
            if argv[0] == "grim":
                Path(argv[-1]).write_bytes(png_bytes)
                return True, ""
            if argv[0] in ("/usr/bin/magick", "magick"):
                Path(argv[-1]).write_bytes(jpg_bytes)
                return True, ""
            return False, "unexpected"

        def fake_which_all(cmd):
            return {
                "grim": "/usr/bin/grim",
                "hyprctl": "/usr/bin/hyprctl",
                "magick": "/usr/bin/magick",
            }.get(cmd)

        with mock.patch.object(mod.shutil, "which", side_effect=fake_which_all), \
             mock.patch.object(mod, "run_cmd", side_effect=fake_run_jpeg):
            ok, msg, final_path, b64, mime = mod.tool_take_screenshot()

        assert ok is True, msg
        assert final_path == opt_path
        assert mime == "image/jpeg"
        assert base64.b64decode(b64) == jpg_bytes
        assert ["grim", "-o", "DP-1", raw_path] in calls
        assert any(c[0] == "/usr/bin/magick" and c[-1] == opt_path for c in calls)

        # 2. Fallback to full grim when hyprctl fails, and PNG when no magick/convert
        calls.clear()

        def fake_run_png(argv, timeout=30, input_text=None):
            calls.append(list(argv))
            if argv[0] == "hyprctl":
                return False, "hyprctl failed"
            if argv[0] == "grim":
                Path(argv[-1]).write_bytes(png_bytes)
                return True, ""
            return False, "unexpected"

        def fake_which_no_magick(cmd):
            return {
                "grim": "/usr/bin/grim",
                "hyprctl": "/usr/bin/hyprctl",
            }.get(cmd)

        with mock.patch.object(mod.shutil, "which", side_effect=fake_which_no_magick), \
             mock.patch.object(mod, "run_cmd", side_effect=fake_run_png):
            ok, msg, final_path, b64, mime = mod.tool_take_screenshot()

        assert ok is True, msg
        assert final_path == raw_path
        assert mime == "image/png"
        assert base64.b64decode(b64) == png_bytes
        assert ["grim", raw_path] in calls

        # 3. Stale files are removed so a failed capture does not return old screenshots
        Path(raw_path).write_bytes(png_bytes)
        Path(opt_path).write_bytes(jpg_bytes)

        with mock.patch.object(mod.shutil, "which", side_effect=fake_which_no_magick), \
             mock.patch.object(mod, "run_cmd", return_value=(False, "grim failed")):
            ok, msg, final_path, b64, mime = mod.tool_take_screenshot()

        assert ok is False
        assert final_path is None and b64 is None and mime is None
        assert "Screenshot capture failed" in msg

        # 4. Missing grim returns clear error
        with mock.patch.object(mod.shutil, "which", return_value=None):
            ok, msg, final_path, b64, mime = mod.tool_take_screenshot()

        assert ok is False
        assert final_path is None and b64 is None and mime is None
        assert "'grim' is not installed" in msg
    finally:
        _cleanup()

    print("PASS: test_ai_tools_take_screenshot_unit")


def test_qml_vision_enabled_binding() -> None:
    qml = """
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Timer {
        interval: 250
        running: true
        repeat: false
        onTriggered: {
            AiProviders.activeModel = "gemma4:24b";
            AiTools.enableVision = true;
            console.log("GEMMA4_VISION=" + AiEngine.visionEnabled);

            AiProviders.activeModel = "custom-local-moe:latest";
            console.log("MOE_VISION=" + AiEngine.visionEnabled);

            AiTools.enableVision = false;
            console.log("DISABLED_VISION=" + AiEngine.visionEnabled);

            AiTools.enableVision = true;
            console.log("REENABLED_VISION=" + AiEngine.visionEnabled);

            console.log("AI_VISION_PROBE_DONE=true");
            Qt.quit();
        }
    }
}
"""
    with tempfile.TemporaryDirectory(prefix="vacuited-ai-cfg-") as cfg_dir, \
         tempfile.TemporaryDirectory(prefix="vacuited-ai-cache-") as cache_dir:
        rc, out = run_qml(
            qml,
            timeout=15,
            extra_env={
                "XDG_CONFIG_HOME": cfg_dir,
                "XDG_CACHE_HOME": cache_dir,
            },
        )
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    for marker in BAD_LOG_MARKERS:
        assert marker not in out, f"Bad log marker {marker!r} in:\n{out}"
    assert "GEMMA4_VISION=true" in out, out
    assert "MOE_VISION=true" in out, out
    assert "DISABLED_VISION=false" in out, out
    assert "REENABLED_VISION=true" in out, out
    assert "AI_VISION_PROBE_DONE=true" in out, out
    print("PASS: test_qml_vision_enabled_binding")


if __name__ == "__main__":
    test_static_vision_contracts()
    test_ai_tools_take_screenshot_unit()
    test_qml_vision_enabled_binding()
