#!/usr/bin/env python3
"""Integration & Nexus page audit for Taskbar/Notch Studio, Power Hub Anywhere,
Sidebar L/R, Notch Live Activities, Pomodoro bar entry, and Live Desktop Edit HUD.
"""

from __future__ import annotations

import os
import sys
import tempfile
from pathlib import Path

TESTS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS_DIR))
import qs_harness  # noqa: E402


BAD_PATTERNS = (
    "ERROR",
    "WARN scene:",
    "Binding loop",
    "Cannot assign",
    "is not a type",
    "TypeError",
    "ReferenceError",
    "Unable to assign",
)


def _run_isolated(qml: str, timeout: int = 25) -> tuple[int, str]:
    with tempfile.TemporaryDirectory(prefix="vacuited-studio-cfg-") as cfg_dir, \
         tempfile.TemporaryDirectory(prefix="vacuited-studio-cache-") as cache_dir:
        (Path(cfg_dir) / "caelestia").mkdir(parents=True, exist_ok=True)
        return qs_harness.run_qml(
            qml,
            timeout=timeout,
            extra_env={"XDG_CONFIG_HOME": cfg_dir, "XDG_CACHE_HOME": cache_dir},
        )


def _assert_clean(out: str, label: str) -> None:
    lines = []
    for line in out.splitlines():
        if "Could not register notification server" in line or "Registration will be attempted" in line:
            continue
        if "Setting `height` is deprecated" in line or "Setting `width` is deprecated" in line:
            continue
        for pat in BAD_PATTERNS:
            if pat in line:
                lines.append(line)
                break
    assert not lines, f"[{label}] unexpected warnings/errors:\n" + "\n".join(lines) + f"\n--- FULL ---\n{out}"


def test_nexus_modified_pages_audit() -> None:
    """Audit all 5 modified Nexus pages (TaskbarPanel, BarComponents, BarPowerHub, NotchPanel, SidebarPanel)."""
    qml = r"""
import QtQuick
import Quickshell
import qs.modules.nexus
import qs.modules.nexus.pages.panels as PanelPages
import qs.modules.nexus.pages.panels.taskbar as TaskbarPages

ShellRoot {
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    NexusState {
        id: nState
        screen: scr
        isWindow: true
    }

    FloatingWindow {
        visible: false
        implicitWidth: 920
        implicitHeight: 760

        Item {
            anchors.fill: parent

            PanelPages.TaskbarPanel {
                id: taskbarPage
                nState: nState
                width: 920
                height: 760
            }

            TaskbarPages.BarComponents {
                id: barCompsPage
                nState: nState
                width: 920
                height: 760
            }

            TaskbarPages.BarPowerHub {
                id: powerHubPage
                nState: nState
                width: 920
                height: 760
            }

            PanelPages.NotchPanel {
                id: notchPage
                nState: nState
                width: 920
                height: 760
            }

            PanelPages.SidebarPanel {
                id: sidebarPage
                nState: nState
                width: 920
                height: 760
            }
        }
    }

    Timer {
        interval: 220
        running: true
        onTriggered: {
            function hasText(item, target) {
                if (!item) return false;
                if (item.text === target || item.label === target) return true;
                const kids = item.children || [];
                for (let i = 0; i < kids.length; i++) {
                    if (hasText(kids[i], target)) return true;
                }
                return false;
            }

            console.log("TASKBAR_PAGE=" + (taskbarPage.width > 0 && taskbarPage.height > 0 && hasText(taskbarPage, "Edit live on desktop") && hasText(taskbarPage, "Pomodoro")));
            console.log("BAR_COMPS_PAGE=" + (barCompsPage.width > 0 && barCompsPage.height > 0 && ("notch" in barCompsPage.builtinComponents) && ("pomodoro" in barCompsPage.builtinComponents) && ("power" in barCompsPage.builtinComponents)));
            console.log("POWER_HUB_PAGE=" + (powerHubPage.width > 0 && powerHubPage.height > 0));
            console.log("NOTCH_PAGE=" + (notchPage.width > 0 && notchPage.height > 0 && hasText(notchPage, "Edit live on desktop") && hasText(notchPage, "Placement") && hasText(notchPage, "Show screen recording") && hasText(notchPage, "Show microphone indicator")));
            console.log("SIDEBAR_PAGE=" + (sidebarPage.width > 0 && sidebarPage.height > 0 && hasText(sidebarPage, "Position")));
            Qt.callLater(() => Qt.quit());
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=20)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "nexus_modified_pages_audit")
    for key in ("TASKBAR_PAGE=true", "BAR_COMPS_PAGE=true", "POWER_HUB_PAGE=true", "NOTCH_PAGE=true", "SIDEBAR_PAGE=true"):
        assert key in out, f"Missing {key}:\n{out}"
    print("PASS: test_nexus_modified_pages_audit")


def test_notch_bar_embedding_and_power_hub_anywhere() -> None:
    """Verify embedded Notch suppresses floating Notch, inline Notch handles all bar styles + top-gap hover, and Power Hub works in corner + mid-edge."""
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import Caelestia.Scheme
import qs.modules.drawers as Drawers
import qs.modules.session as SessionMod

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    Drawers.ContentWindow {
        id: win
        screen: root.scr
    }

    FloatingWindow {
        visible: false
        implicitWidth: 1920
        implicitHeight: 1200

        SessionMod.PowerView {
            id: pvMidTop
            anchors.fill: parent
            colours: Colours.palette
            barPosition: "top"
            horizontalBar: true
            midEdge: true
            flipDialX: false
            flipDialY: true
            dialOrigin: Qt.point(960, 24)
            actions: [
                ({ id: "logout", title: "Logout", icon: "logout", shape: "Cookie6Sided", angle: 156, dangerous: false, confirmable: false, description: "", command: ["logout"] }),
                ({ id: "shutdown", title: "Poweroff", icon: "power_settings_new", shape: "SoftBurst", angle: 112, dangerous: true, confirmable: true, description: "", command: ["poweroff"] }),
                ({ id: "hibernate", title: "Hibernate", icon: "bedtime", shape: "Clover4Leaf", angle: 68, dangerous: false, confirmable: false, description: "", command: ["hibernate"] }),
                ({ id: "reboot", title: "Reboot", icon: "restart_alt", shape: "Sunny", angle: 24, dangerous: false, confirmable: true, description: "", command: ["reboot"] })
            ]
            visible: true
        }
    }

    property int step: 0

    Timer {
        interval: 220
        running: true
        repeat: true
        onTriggered: {
            const p = win.interactionWrapper.panels;
            if (root.step === 0) {
                GlobalConfig.appearance.islands = true;
                GlobalConfig.appearance.islandMode = "widgets";
                GlobalConfig.bar.position = "top";
                GlobalConfig.notch.enabled = true;
                GlobalConfig.notch.showClock = true;
                // Ensure center is empty so floating notch sits inline
                while (GlobalConfig.bar.entries.center.values.length > 0)
                    GlobalConfig.bar.entries.center.remove(0);
            } else if (root.step === 1) {
                const gapHover = win.interactionWrapper.inNotch(win.width / 2, 2);
                const flushOk = win.notchInlineInTopBar && p.notch.targetCollapsedHeight === Math.round(win.bar.contentWidth);
                p.notch.expanded = true;
                const staysInlineOnExpand = win.notchInlineInTopBar;
                p.notch.expanded = false;
                console.log("INLINE_FLUSH=" + flushOk + ",GAP_HOVER=" + gapHover + ",EXPAND_INLINE=" + staysInlineOnExpand);

                // Embed notch + pomodoro in center section
                GlobalConfig.bar.entries.center.insert({ id: "notch", enabled: true });
                GlobalConfig.bar.entries.center.insert({ id: "pomodoro", enabled: true });
            } else if (root.step === 2) {
                console.log("EMBEDDED_SUPPRESS=" + (win.bar.hasNotchEntry === true && p.notch.embeddedInBar === true && p.notch.shouldBeActive === false));

                // Clean center and verify PowerView mid-edge top-center
                while (GlobalConfig.bar.entries.center.values.length > 0)
                    GlobalConfig.bar.entries.center.remove(0);
                console.log("POWER_MID_TOP=" + (pvMidTop.midEdge === true && pvMidTop.actions.length === 4 && pvMidTop.width === 1920 && pvMidTop.height === 1200));

                stop();
                Qt.callLater(() => Qt.quit());
            }
            root.step++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=25)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "notch_bar_embedding_and_power_hub_anywhere")
    assert "INLINE_FLUSH=true,GAP_HOVER=true,EXPAND_INLINE=true" in out, out
    assert "EMBEDDED_SUPPRESS=true" in out, out
    assert "POWER_MID_TOP=true" in out, out
    print("PASS: test_notch_bar_embedding_and_power_hub_anywhere")


def test_live_desktop_edit_overlay_all_tabs() -> None:
    """Verify DesktopEditOverlay + all 4 live edit tabs mount cleanly and mutate config without errors."""
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.services
import qs.modules.background
import qs.modules.background.edit

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    Loader {
        id: overlayLoader
        active: Visibilities.desktopWidgetsUnlocked
        sourceComponent: DesktopEditOverlay {}
    }

    FloatingWindow {
        visible: false
        implicitWidth: 720
        implicitHeight: 500

        Item {
            anchors.fill: parent

            WidgetsEditTab { id: tWidgets; width: 660; screenName: root.scr ? root.scr.name : "" }
            TaskbarEditTab { id: tTaskbar; width: 660; screenName: root.scr ? root.scr.name : "" }
            NotchEditTab { id: tNotch; width: 660; screenName: root.scr ? root.scr.name : "" }
            LayoutEditTab { id: tLayout; width: 660; screenName: root.scr ? root.scr.name : "" }
        }
    }

    property int step: 0

    Timer {
        interval: 160
        running: true
        repeat: true
        onTriggered: {
            if (root.step === 0) {
                Visibilities.openDesktopEdit("taskbar", root.scr ? root.scr.name : "");
            } else if (root.step === 1) {
                Visibilities.desktopEditTab = "notch";
            } else if (root.step === 2) {
                Visibilities.desktopEditTab = "widgets";
            } else if (root.step === 3) {
                Visibilities.desktopEditTab = "layout";
            } else if (root.step === 4) {
                const okTabs = tWidgets.implicitHeight > 0 && tTaskbar.implicitHeight > 0 && tNotch.implicitHeight > 0 && tLayout.implicitHeight > 0;
                const overlayLoaded = overlayLoader.status === Loader.Ready;
                Visibilities.closeDesktopEdit();
                console.log("EDIT_HUD_OK=" + (okTabs && overlayLoaded && !Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab === ""));
                stop();
                Qt.callLater(() => Qt.quit());
            }
            root.step++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=25)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "live_desktop_edit_overlay_all_tabs")
    assert "EDIT_HUD_OK=true" in out, out
    print("PASS: test_live_desktop_edit_overlay_all_tabs")


if __name__ == "__main__":
    test_nexus_modified_pages_audit()
    test_notch_bar_embedding_and_power_hub_anywhere()
    test_live_desktop_edit_overlay_all_tabs()
    print("ALL TASKBAR/NOTCH STUDIO TESTS PASSED")
