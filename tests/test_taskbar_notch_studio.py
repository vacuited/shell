#!/usr/bin/env python3
"""Integration & Nexus page audit for Taskbar/Notch Studio, Power Hub Anywhere,
Sidebar L/R, Notch Live Activities, Pomodoro bar entry, and Live Desktop Edit HUD.
"""

from __future__ import annotations

import json
import os
import re
import sys
import tempfile
from pathlib import Path

TESTS_DIR = Path(__file__).resolve().parent
SHELL_ROOT = TESTS_DIR.parent
sys.path.insert(0, str(TESTS_DIR))
import qs_harness  # noqa: E402

MATERIAL_SYMBOLS_FONT = Path(
    "/usr/share/fonts/ttf-material-symbols-variable/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
)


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


def _run_isolated(qml: str, timeout: int = 25, seed_json: str | None = None) -> tuple[int, str]:
    with tempfile.TemporaryDirectory(prefix="vacuited-studio-cfg-") as cfg_dir, \
         tempfile.TemporaryDirectory(prefix="vacuited-studio-cache-") as cache_dir:
        cfg_root = Path(cfg_dir) / "caelestia"
        cfg_root.mkdir(parents=True, exist_ok=True)
        if seed_json is not None:
            (cfg_root / "shell.json").write_text(seed_json, encoding="utf-8")
        return qs_harness.run_qml(
            qml,
            timeout=timeout,
            extra_env={
                "XDG_CONFIG_HOME": cfg_dir,
                "XDG_CACHE_HOME": cache_dir,
                "HYPRLAND_INSTANCE_SIGNATURE": "",
            },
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
        interval: 320
        running: true
        repeat: true
        onTriggered: {
            const p = win.interactionWrapper.panels;
            if (root.step === 0) {
                GlobalConfig.appearance.islands = true;
                GlobalConfig.appearance.islandMode = "widgets";
                GlobalConfig.bar.position = "top";
                GlobalConfig.notch.enabled = true;
                GlobalConfig.notch.placement = "auto";
                GlobalConfig.notch.showClock = true;
                // Ensure center is empty so auto-inline notch sits centered
                while (GlobalConfig.bar.entries.center.values.length > 0)
                    GlobalConfig.bar.entries.center.remove(0);
            } else if (root.step === 1) {
                const gapHover = win.interactionWrapper.inNotch(win.width / 2, 2);
                const flushOk = win.notchInlineInTopBar && win.notchAnchoredInBar && p.notch.targetCollapsedHeight === Math.round(win.bar.contentWidth);
                p.notch.expanded = true;
                const staysInlineOnExpand = win.notchInlineInTopBar;
                p.notch.expanded = false;
                console.log("INLINE_FLUSH=" + flushOk + ",GAP_HOVER=" + gapHover + ",EXPAND_INLINE=" + staysInlineOnExpand);

                // Coexist auto-inline Notch BESIDE a center Clock widget!
                GlobalConfig.bar.entries.center.insert({ id: "clock", enabled: true });
            } else if (root.step === 2) {
                const bc = win.bar.barContent;
                const clkWrap = bc && bc.centerSection ? bc.centerSection.itemAt(0) : null;
                const clkSceneX = clkWrap ? clkWrap.mapToItem(null, 0, 0).x : -1;
                const clkRight = clkSceneX + (clkWrap ? clkWrap.width : 0);
                const nLeft = p.leftMargin + p.notch.x;
                const noOverlap = clkWrap !== null && clkWrap.width > 0 && nLeft >= clkRight - 1;
                console.log("COEXIST_CENTER_CLOCK=" + (win.notchInlineInTopBar && win.notchAnchoredInBar && p.notch.shouldBeActive && noOverlap));

                // Explicit notch + pomodoro in center on TOP bar stays dynamic & anchored
                while (GlobalConfig.bar.entries.center.values.length > 0)
                    GlobalConfig.bar.entries.center.remove(0);
                GlobalConfig.bar.entries.center.insert({ id: "notch", enabled: true });
                GlobalConfig.bar.entries.center.insert({ id: "pomodoro", enabled: true });
            } else if (root.step === 3) {
                console.log("TOP_EXPLICIT_DYNAMIC=" + (win.bar.hasNotchEntry === true && win.notchAnchoredInBar === true && p.notch.shouldBeActive === true && p.notch.inlineInTopBar === true && p.notch.embeddedInBar === false));

                // Switch to vertical LEFT bar -> falls back cleanly to embedded NotchEntry
                GlobalConfig.bar.position = "left";
            } else if (root.step === 4) {
                console.log("VERTICAL_EMBEDDED_SUPPRESS=" + (win.bar.hasNotchEntry === true && p.notch.embeddedInBar === true && p.notch.shouldBeActive === false));

                // Clean center and verify PowerView mid-edge top-center
                GlobalConfig.bar.position = "top";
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
    seed = '{"bar":{"position":"top","entries":{"center":[],"start":[{"id":"logo","enabled":true},{"id":"workspaces","enabled":true}],"end":[{"id":"tray","enabled":true},{"id":"clock","enabled":true},{"id":"statusIcons","enabled":true}]}}}\n'
    rc, out = _run_isolated(qml, timeout=25, seed_json=seed)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "notch_bar_embedding_and_power_hub_anywhere")
    assert "INLINE_FLUSH=true,GAP_HOVER=true,EXPAND_INLINE=true" in out, out
    assert "COEXIST_CENTER_CLOCK=true" in out, out
    assert "TOP_EXPLICIT_DYNAMIC=true" in out, out
    assert "VERTICAL_EMBEDDED_SUPPRESS=true" in out, out
    assert "POWER_MID_TOP=true" in out, out
    print("PASS: test_notch_bar_embedding_and_power_hub_anywhere")


def test_live_desktop_edit_overlay_all_tabs() -> None:
    """Verify DesktopEditOverlay + all 4 live edit tabs mount cleanly, never steal keyboard focus, keep a tight HUD-only mask (<760x520), and clear mask immediately on close."""
    qml = r"""
import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.services
import qs.modules.background
import qs.modules.background.edit

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []

    Loader {
        id: overlayLoader
        active: Visibilities.desktopWidgetsUnlocked || (Visibilities.desktopEditKeepLoaded ?? false)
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

    function checkMask(tag, expectRegs) {
        const v = overlayLoader.item;
        const w = v && v.instances && v.instances.length > 0 ? v.instances[0] : null;
        if (!w) {
            root.fails.push(tag + ": missing overlay window");
            return;
        }
        if (w.WlrLayershell.keyboardFocus !== WlrKeyboardFocus.None)
            root.fails.push(tag + ": keyboardFocus=" + w.WlrLayershell.keyboardFocus + " (expected None)");
        const regs = w.mask ? w.mask.regions : [];
        if (regs.length !== expectRegs)
            root.fails.push(tag + ": mask.regions.length=" + regs.length + " expected=" + expectRegs);
        let minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9, activeCount = 0;
        for (let i = 0; i < regs.length; i++) {
            const r = regs[i];
            if (r.width > 0 && r.height > 0) {
                activeCount++;
                minX = Math.min(minX, r.x);
                minY = Math.min(minY, r.y);
                maxX = Math.max(maxX, r.x + r.width);
                maxY = Math.max(maxY, r.y + r.height);
            }
        }
        const bw = activeCount > 0 ? (maxX - minX) : 0;
        const bh = activeCount > 0 ? (maxY - minY) : 0;
        if (expectRegs === 0) {
            if (activeCount !== 0 || bw !== 0 || bh !== 0)
                root.fails.push(tag + ": mask not cleared on close (" + bw + "x" + bh + ")");
        } else {
            if (activeCount !== expectRegs)
                root.fails.push(tag + ": activeRegs=" + activeCount + " expected=" + expectRegs);
            if (!(bw > 200 && bw < 840 && bh > 30 && bh < 560))
                root.fails.push(tag + ": mask union out of HUD bounds (" + bw + "x" + bh + ")");
        }
    }

    property int step: 0

    Timer {
        id: closeMidCheck
        interval: 40
        running: false
        onTriggered: {
            root.checkMask("CLOSING_MID", 0);
            if (!overlayLoader.active)
                root.fails.push("CLOSING_MID: overlay unloaded before spring exit");
        }
    }

    Timer {
        interval: 550
        running: true
        repeat: true
        onTriggered: {
            if (root.step === 0) {
                Visibilities.openDesktopEdit("", root.scr ? root.scr.name : "");
            } else if (root.step === 1) {
                root.checkMask("DOCK", 1);
                Visibilities.desktopEditTab = "taskbar";
            } else if (root.step === 2) {
                root.checkMask("TASKBAR", 1);
                Visibilities.desktopEditTab = "notch";
            } else if (root.step === 3) {
                root.checkMask("NOTCH", 1);
                Visibilities.desktopEditTab = "widgets";
            } else if (root.step === 4) {
                root.checkMask("WIDGETS", 1);
                Visibilities.desktopEditTab = "layout";
            } else if (root.step === 5) {
                root.checkMask("LAYOUT", 1);
                const okTabs = tWidgets.implicitHeight > 0 && tTaskbar.implicitHeight > 0 && tNotch.implicitHeight > 0 && tLayout.implicitHeight > 0;
                if (!okTabs)
                    root.fails.push("one or more edit tabs has zero implicitHeight");
                Visibilities.closeDesktopEdit();
                closeMidCheck.start();
            } else if (root.step === 6) {
                const cleanClose = !overlayLoader.active && !Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab === "";
                if (!cleanClose)
                    root.fails.push("overlay did not unload cleanly after exit animation");
                console.log("EDIT_HUD_FAILS=" + root.fails.length);
                for (let i = 0; i < root.fails.length; i++)
                    console.log("EDIT_HUD_FAIL: " + root.fails[i]);
                console.log("EDIT_HUD_OK=" + (root.fails.length === 0));
                stop();
                Qt.callLater(() => Qt.quit());
            }
            root.step++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=30)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "live_desktop_edit_overlay_all_tabs")
    assert "EDIT_HUD_OK=true" in out, out
    print("PASS: test_live_desktop_edit_overlay_all_tabs")


def test_drawers_12_combo_sidebar_and_side_panels_matrix() -> None:
    """Verify Notifications/Sidebar/Utilities/OSD/Session widths, anchors, Regions masks, and Interactions edge hit-tests across all 12 bar.position x sidebar.position combos (both Islands and Classic)."""
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.services
import qs.modules.drawers as Drawers

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    Drawers.ContentWindow {
        id: win
        screen: root.scr
    }

    Drawers.Regions {
        id: directRegions
        bar: win.bar
        panels: win.interactionWrapper.panels
        win: win
    }

    property var queue: []
    property int idx: -1
    property int subStep: 0
    property var failures: []

    Component.onCompleted: {
        const q = [];
        for (const isl of [true, false])
            for (const bp of ["top", "bottom", "left", "right"])
                for (const sp of ["auto", "left", "right"])
                    q.push({ islands: isl, bar: bp, sb: sp });
        queue = q;
    }

    Timer {
        interval: 320
        running: true
        repeat: true
        onTriggered: {
            const p = win.interactionWrapper.panels;
            const iw = win.interactionWrapper;

            if (root.idx === -1) {
                GlobalConfig.appearance.islandMode = "widgets";
                GlobalConfig.sidebar.enabled = true;
                GlobalConfig.sidebar.showOnHover = false;
                GlobalConfig.utilities.showOnHover = false;
                GlobalConfig.notifs.expire = false;
                Visibilities.desktopWidgetsUnlocked = true;
                Notifs.addCustomNotification("Width Guard Test", "Must stay sleek side column", "", [], true);
                root.idx = 0;
                root.subStep = 0;
                const c0 = root.queue[0];
                GlobalConfig.appearance.islands = c0.islands;
                GlobalConfig.bar.position = c0.bar;
                GlobalConfig.sidebar.position = c0.sb;
                win.screenState.sidebar = true;
                win.screenState.utilities = true;
                win.screenState.osd = true;
                return;
            }
            if (root.subStep < 2) {
                win.screenState.sidebar = true;
                win.screenState.utilities = true;
                win.screenState.osd = true;
                root.subStep++;
                return;
            }

            const c = root.queue[root.idx];
            const tag = (c.islands ? "ISL" : "CLS") + " bar=" + c.bar + " sb=" + c.sb;
            const F = m => root.failures.push(tag + ": " + m);
            const n = p.notifications, s = p.sidebar, u = p.utilities, o = p.osdWrapper, ses = p.sessionWrapper;
            const pw = p.width;

            // Width bounds (never double-anchored across screen!)
            if (!(n.width > 100 && n.width < 520)) F("notifs.width=" + n.width);
            if (!(s.width > 100 && s.width < 600)) F("sidebar.width=" + s.width);
            if (!(u.width > 100 && u.width < 600)) F("utilities.width=" + u.width);
            if (!(o.width < 200)) F("osdWrapper.width=" + o.width);
            if (!(ses.width < 200)) F("sessionWrapper.width=" + ses.width);

            const expSbLeft = c.sb === "left" || (c.sb !== "right" && c.bar === "right");
            const expSideLeft = c.bar === "right";
            if (p.sidebarOnLeft !== expSbLeft) F("sidebarOnLeft=" + p.sidebarOnLeft);
            if (p.sidePanelsOnLeft !== expSideLeft) F("sidePanelsOnLeft=" + p.sidePanelsOnLeft);

            if (s.offsetScale < 0.05) {
                if (expSbLeft) {
                    if (Math.abs(s.x) > 4) F("sidebarOnLeft s.x=" + s.x);
                } else {
                    if (Math.abs(s.x + s.width - pw) > 4) F("!sidebarOnLeft s.x+w=" + (s.x + s.width) + " pw=" + pw);
                }
            } else {
                F("sidebar failed to stay open offsetScale=" + s.offsetScale);
            }

            if (expSideLeft) {
                if (Math.abs(n.x) > 4) F("sidePanelsOnLeft n.x=" + n.x);
                if (Math.abs(u.x) > 4) F("sidePanelsOnLeft u.x=" + u.x);
            } else {
                if (Math.abs(n.x + n.width - pw) > 4) F("!sidePanelsOnLeft n.x+w=" + (n.x + n.width) + " pw=" + pw);
                if (Math.abs(u.x + u.width - pw) > 4) F("!sidePanelsOnLeft u.x+w=" + (u.x + u.width) + " pw=" + pw);
            }

            // Regions masks match sidebarOnLeft & sidePanelsOnLeft
            const sbReg = directRegions.sidebarRegion;
            const nReg = directRegions.notifsR;
            const uReg = directRegions.utilitiesR;
            const oReg = directRegions.osdRegion;
            const sesReg = directRegions.sessionRegion;
            if (expSbLeft) {
                if (sbReg.x !== 0 || sbReg.width <= 0 || sbReg.width >= 700) F("sbReg left bad: x=" + sbReg.x + " w=" + sbReg.width);
            } else {
                if (Math.abs(sbReg.x + sbReg.width - win.width) > 2 || sbReg.width <= 0 || sbReg.width >= 700) F("sbReg right bad: x=" + sbReg.x + " w=" + sbReg.width);
            }
            if (expSideLeft) {
                if (nReg.x !== 0 || (n.visible && (nReg.width <= 0 || nReg.width >= 600))) F("nReg left bad: x=" + nReg.x + " w=" + nReg.width);
                if (uReg.x !== 0 || uReg.width <= 0 || uReg.width >= 600) F("uReg left bad: x=" + uReg.x + " w=" + uReg.width);
                if (oReg.x !== 0) F("oReg left bad: x=" + oReg.x);
                if (sesReg.x !== 0) F("sesReg left bad: x=" + sesReg.x);
            } else {
                if (n.visible && (Math.abs(nReg.x + nReg.width - win.width) > 2 || nReg.width <= 0 || nReg.width >= 600)) F("nReg right bad: x=" + nReg.x + " w=" + nReg.width);
                if (Math.abs(uReg.x + uReg.width - win.width) > 2 || uReg.width <= 0 || uReg.width >= 600) F("uReg right bad: x=" + uReg.x + " w=" + uReg.width);
                if (Math.abs(oReg.x + oReg.width - win.width) > 2) F("oReg right bad: x=" + oReg.x + " w=" + oReg.width);
                if (Math.abs(sesReg.x + sesReg.width - win.width) > 2) F("sesReg right bad: x=" + sesReg.x + " w=" + sesReg.width);
            }

            // Interactions edge hit-tests
            const sbOwnX = expSbLeft ? 1 : (win.width - 1);
            const sbOppX = expSbLeft ? (win.width - 1) : 1;
            if (!iw.inSidebarEdgeX(sbOwnX)) F("inSidebarEdgeX(own)=false");
            if (iw.inSidebarEdgeX(sbOppX)) F("inSidebarEdgeX(opp)=true");

            root.idx++;
            root.subStep = 0;
            if (root.idx >= root.queue.length) {
                console.log("DRAWERS_MATRIX_CHECKED=" + root.queue.length);
                console.log("DRAWERS_MATRIX_FAILS=" + root.failures.length);
                for (let i = 0; i < root.failures.length; i++)
                    console.log("DRAWERS_MATRIX_FAIL: " + root.failures[i]);
                stop();
                Qt.callLater(() => Qt.quit());
            } else {
                const nx = root.queue[root.idx];
                GlobalConfig.appearance.islands = nx.islands;
                GlobalConfig.bar.position = nx.bar;
                GlobalConfig.sidebar.position = nx.sb;
            }
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=45)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "drawers_12_combo_sidebar_and_side_panels_matrix")
    assert "DRAWERS_MATRIX_CHECKED=24" in out, out
    assert "DRAWERS_MATRIX_FAILS=0" in out, out
    print("PASS: test_drawers_12_combo_sidebar_and_side_panels_matrix")


def test_top_edge_hover_matrix() -> None:
    """Verify bar.position === 'top' hover zones across Islands (widgets/sections/unified) and Classic: inline Notch, bar islands (incl. top-gap bridge), and Dashboard open/leave."""
    seed = '{"bar":{"entries":{"center":[],"start":[{"id":"logo","enabled":true},{"id":"workspaces","enabled":true}],"end":[{"id":"tray","enabled":true},{"id":"clock","enabled":true},{"id":"statusIcons","enabled":true}]}}}\n'
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.drawers as Drawers

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var failures: []
    property int phase: 0

    Drawers.ContentWindow {
        id: win
        screen: root.scr
    }

    function checkMode(tag) {
        const p = win.interactionWrapper.panels;
        const iw = win.interactionWrapper;
        const F = m => root.failures.push(tag + ": " + m);
        const midX = win.width / 2;
        const nx = p.leftMargin + p.notch.x;
        const dx = p.leftMargin + p.dashboard.x;

        if (!win.notchInlineInTopBar) {
            F("notchInlineInTopBar=false");
            return;
        }
        // Top screen edge (y=0,1) above inline Notch opens Dashboard instead of being captured by Notch
        for (const py of [0, 1]) {
            if (iw.inNotch(midX, py))
                F("inNotch(midX," + py + ")=true (should yield to top-edge dashboard)");
            if (!iw.inTopPanel(p.dashboard, midX, py))
                F("inTopPanel(dashboard,midX," + py + ")=false");
        }
        // Inline Notch body + below-edge gap (y=2,15) stays in Notch hover zone
        for (const py of [2, 15]) {
            if (!iw.inNotch(midX, py))
                F("inNotch(midX," + py + ")=false");
        }
        p.notch.expanded = true;
        if (!win.notchInlineInTopBar)
            F("notch dropped out of inline when expanded");
        if (iw.inNotchGrace(midX, 0, 16))
            F("inNotchGrace(midX,0,16)=true (should yield to top-edge dashboard)");
        if (iw.inNotchGrace(nx - 8, 1, 16))
            F("inNotchGrace(nx-8,1,16)=true (should yield to top-edge dashboard)");
        if (!iw.inNotchGrace(nx - 8, 2, 16))
            F("inNotchGrace(nx-8,2,16)=false");
        p.notch.expanded = false;

        const barContent = win.bar.barContent;
        if (GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode !== "unified") {
            const masks = win.barIslandMasks;
            if (!masks || masks.length < 2) {
                F("expected >= 2 barIslandMasks");
            } else {
                let firstM = null, lastM = null;
                for (let i = 0; i < masks.length; i++) {
                    if (masks[i].width > 0 && masks[i].height > 0) {
                        if (!firstM) firstM = masks[i];
                        lastM = masks[i];
                    }
                }
                for (const pair of [["leftIsland", firstM], ["rightIsland", lastM]]) {
                    const lbl = pair[0], m = pair[1];
                    const cx = m.x + m.width / 2;
                    const cy = m.y + m.height / 2;
                    if (!iw.inBarArea(cx, cy)) F(lbl + " inBarArea(center)=false");
                    if (!iw.inBarArea(cx, 1)) F(lbl + " inBarArea(cx,1)=false");
                    if (!iw.inBarArea(cx, 2)) F(lbl + " inBarArea(cx,2)=false");
                    if (m.y > 0) F(lbl + " mask.y=" + m.y + " > 0");
                }
            }
            const gx = Math.round(Math.max(dx + 12, Math.min(nx - 24, (dx + nx) / 2)));
            if (iw.inBarArea(gx, 1)) F("empty top gap falsely inBarArea");
            if (iw.inNotch(gx, 1)) F("empty top gap falsely inNotch");
            if (!iw.inTopPanel(p.dashboard, gx, 1)) F("empty top gap inTopPanel(dashboard)=false");
            if (iw.inTopPanel(p.dashboard, gx, win.height / 2)) F("mid-screen falsely inTopPanel(dashboard)");
        } else {
            const startX = win.bar.x + win.bar.contentX + barContent.startSection.x + 12;
            const startY = win.bar.y + win.bar.contentY + 12;
            if (!iw.inBarArea(startX, startY)) F("bar start entry inBarArea=false");
            const entry = barContent.entryAt(startX - win.bar.x - win.bar.contentX);
            if (!entry || entry.entryId === "spacer") F("entryAt start missing");
            const gx = Math.round(Math.max(dx + 12, Math.min(nx - 24, (dx + nx) / 2)));
            if (!iw.inTopPanel(p.dashboard, gx, 1)) F("empty top edge inTopPanel(dashboard)=false");
        }
    }

    Timer {
        interval: 260
        running: true
        repeat: true
        onTriggered: {
            const p = win.interactionWrapper.panels;
            const iw = win.interactionWrapper;
            if (root.phase === 0) {
                GlobalConfig.appearance.islands = true;
                GlobalConfig.appearance.islandMode = "widgets";
                GlobalConfig.bar.position = "top";
                GlobalConfig.bar.persistent = true;
                GlobalConfig.notch.enabled = true;
                GlobalConfig.notch.showClock = true;
                GlobalConfig.notch.expandMode = "hover";
                GlobalConfig.dashboard.showOnHover = true;
            } else if (root.phase === 1) {
                root.checkMode("ISLANDS_WIDGETS");
                GlobalConfig.appearance.islandMode = "sections";
            } else if (root.phase === 2) {
                root.checkMode("ISLANDS_SECTIONS");
                GlobalConfig.appearance.islandMode = "unified";
            } else if (root.phase === 3) {
                root.checkMode("ISLANDS_UNIFIED");
                GlobalConfig.appearance.islands = false;
            } else if (root.phase === 4) {
                root.checkMode("CLASSIC_TOP");
                win.screenState.dashboard = true;
            } else if (root.phase === 5) {
                const dash = p.dashboard;
                if (!dash.visible || dash.height <= 50)
                    root.failures.push("DASH_EMERGE: dashboard failed to open h=" + dash.height);
                const dMidX = p.leftMargin + dash.x + dash.width / 2;
                if (!iw.inTopPanel(dash, dMidX, 20))
                    root.failures.push("DASH_EMERGE: inTopPanel(y=20)=false while open");
                if (iw.inTopPanel(dash, dMidX, win.height - 20))
                    root.failures.push("DASH_EMERGE: inTopPanel(bottom)=true while open");
                win.screenState.dashboard = false;

                console.log("TOP_HOVER_FAILS=" + root.failures.length);
                for (let i = 0; i < root.failures.length; i++)
                    console.log("TOP_HOVER_FAIL: " + root.failures[i]);
                stop();
                Qt.callLater(() => Qt.quit());
            }
            root.phase++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=30, seed_json=seed)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "top_edge_hover_matrix")
    assert "TOP_HOVER_FAILS=0" in out, out
    print("PASS: test_top_edge_hover_matrix")


def test_material_symbols_glyph_audit() -> None:
    """Verify every Material Symbols icon literal in Studio/Bar/Notch/Session/Nexus QML resolves to a real ligature in the installed Material Symbols Rounded font."""
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        print("SKIP: test_material_symbols_glyph_audit (fontTools not installed)")
        return
    if not MATERIAL_SYMBOLS_FONT.exists():
        print(f"SKIP: test_material_symbols_glyph_audit ({MATERIAL_SYMBOLS_FONT} not installed)")
        return

    tt = TTFont(str(MATERIAL_SYMBOLS_FONT))
    g2c = {g: chr(cp) for cp, g in tt.getBestCmap().items()}
    ligs: set[str] = set()
    for lookup in tt["GSUB"].table.LookupList.Lookup:
        for sub in lookup.SubTable:
            real = getattr(sub, "ExtSubTable", sub)
            for first, lst in getattr(real, "ligatures", {}).items():
                fc = g2c.get(first)
                if not fc:
                    continue
                for lig in lst:
                    chars = [fc] + [g2c.get(c) for c in lig.Component]
                    if all(chars):
                        ligs.add("".join(chars))
    assert len(ligs) > 2000, f"Unexpectedly few ligatures loaded: {len(ligs)}"

    targets = [
        SHELL_ROOT / "modules/background/DesktopEditOverlay.qml",
        *sorted((SHELL_ROOT / "modules/background/edit").glob("*.qml")),
        SHELL_ROOT / "modules/background/components/StudioPopoverShell.qml",
        SHELL_ROOT / "modules/background/components/ClockQuickPopover.qml",
        SHELL_ROOT / "modules/background/components/LyricsQuickPopover.qml",
        SHELL_ROOT / "modules/background/components/WidgetQuickPopover.qml",
        SHELL_ROOT / "modules/background/components/WidgetWrapper.qml",
        SHELL_ROOT / "modules/bar/components/NotchEntry.qml",
        SHELL_ROOT / "modules/bar/components/Pomodoro.qml",
        SHELL_ROOT / "modules/bar/components/ActiveWindow.qml",
        SHELL_ROOT / "modules/bar/popouts/NotchPopout.qml",
        SHELL_ROOT / "modules/bar/popouts/Pomodoro.qml",
        SHELL_ROOT / "modules/notch/Pill.qml",
        SHELL_ROOT / "modules/session/Dial.js",
        SHELL_ROOT / "modules/session/PowerView.qml",
        SHELL_ROOT / "modules/session/PowerDial.qml",
        SHELL_ROOT / "modules/session/Menu.qml",
        SHELL_ROOT / "modules/nexus/pages/panels/TaskbarPanel.qml",
        SHELL_ROOT / "modules/nexus/pages/panels/NotchPanel.qml",
        SHELL_ROOT / "modules/nexus/pages/panels/SidebarPanel.qml",
        SHELL_ROOT / "modules/nexus/pages/panels/taskbar/BarComponents.qml",
    ]

    def _strip_cmp(expr: str) -> str:
        return re.sub(r'[!=]==?\s*"[^"]*"', "", expr)

    missing: list[str] = []
    checked = 0
    for path in targets:
        if not path.exists():
            continue
        rel = path.relative_to(SHELL_ROOT)
        txt = path.read_text(encoding="utf-8")
        refs: list[tuple[int, str]] = []
        for idx, line in enumerate(txt.splitlines(), 1):
            m = re.search(r'\bicon\s*:\s*([^,\}\n]+)', line)
            if m:
                refs.extend((idx, s) for s in re.findall(r'"([a-z][a-z0-9_]*)"', _strip_cmp(m.group(1))))
        for m in re.finditer(r'MaterialIcon\s*\{([^}]*)\}', txt, re.S):
            base = txt[:m.start()].count("\n") + 1
            for lm in re.finditer(r'\btext\s*:\s*([^\n;]+)', m.group(1)):
                ln = base + m.group(1)[:lm.start()].count("\n")
                refs.extend((ln, s) for s in re.findall(r'"([a-z][a-z0-9_]*)"', _strip_cmp(lm.group(1))))
        for m in re.finditer(r'function\s+\w*[Ii]con\w*\([^)]*\)[^{]*\{([^}]*)\}', txt, re.S):
            base = txt[:m.start()].count("\n") + 1
            for sm in re.finditer(r'return\s+"([a-z][a-z0-9_]*)"', m.group(1)):
                ln = base + m.group(1)[:sm.start()].count("\n")
                refs.append((ln, sm.group(1)))
        for ln, name in sorted(set(refs)):
            checked += 1
            if name not in ligs:
                missing.append(f"{rel}:{ln} '{name}'")

    assert not missing, "Broken Material Symbols Rounded ligatures:\n" + "\n".join(missing)
    print(f"PASS: test_material_symbols_glyph_audit ({checked} icon refs verified against {len(ligs)} ligatures)")


def test_studio_zero_outlines_audit() -> None:
    """Confirm ZERO persistent border outlines (border.width > 0, border.color, outlineVariant borders) and ZERO AI-slop subtitles/sublabels across Studio HUD, On-Bar Editor, Quick Popovers, WidgetWrapper, and DesktopLyrics."""
    border_targets = [
        SHELL_ROOT / "modules/background/DesktopEditOverlay.qml",
        *sorted((SHELL_ROOT / "modules/background/edit").glob("*.qml")),
        SHELL_ROOT / "modules/background/components/StudioPopoverShell.qml",
        SHELL_ROOT / "modules/background/components/ClockQuickPopover.qml",
        SHELL_ROOT / "modules/background/components/LyricsQuickPopover.qml",
        SHELL_ROOT / "modules/background/components/WidgetQuickPopover.qml",
        SHELL_ROOT / "modules/background/components/WidgetWrapper.qml",
        SHELL_ROOT / "modules/background/DesktopLyrics.qml",
    ]
    violations: list[str] = []
    for path in border_targets:
        rel = path.relative_to(SHELL_ROOT)
        for ln, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            stripped = raw.strip()
            if stripped.startswith("//"):
                continue
            if re.search(r'\bborder\.(width|color)\b', stripped):
                if not re.fullmatch(r'border\.width\s*:\s*0\b', stripped):
                    violations.append(f"{rel}:{ln}: {stripped}")
            if "outlineVariant" in stripped:
                violations.append(f"{rel}:{ln}: {stripped}")

    subtitle_violations: list[str] = []
    for path in sorted((SHELL_ROOT / "modules/background/edit").glob("*.qml")):
        rel = path.relative_to(SHELL_ROOT)
        for ln, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            stripped = raw.strip()
            if stripped.startswith("//") or stripped.startswith("property "):
                continue
            if re.search(r'\b(subtitle|sublabel)\s*:', stripped):
                subtitle_violations.append(f"{rel}:{ln}: {stripped}")

    assert not violations, "Border/outline violations found in Studio/Popovers:\n" + "\n".join(violations)
    assert not subtitle_violations, "Obvious subtitle/sublabel clutter found in Studio tabs:\n" + "\n".join(subtitle_violations)
    print(f"PASS: test_studio_zero_outlines_audit ({len(border_targets)} files clean, 0 outlines, 0 subtitles)")


def test_studio_top_bottom_dock_no_oval_regression() -> None:
    """Verify DesktopEditOverlay dockPill NEVER stretches vertically when toggling bar.position across top/bottom/left/right/top/bottom (collapsed and with all 4 open tabs), keeps tight mask & WlrKeyboardFocus.None, and clears mask immediately on close."""
    qml = r"""
import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.services
import qs.modules.background

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []
    property int sampleCount: 0
    property real maxDockH: 0
    property real minDockW: 1e9
    property real maxDockW: 0
    property real maxSheetH: 0
    property real maxMaskW: 0
    property real maxMaskH: 0
    property bool samplingActive: false

    Loader {
        id: overlayLoader
        active: Visibilities.desktopWidgetsUnlocked || (Visibilities.desktopEditKeepLoaded ?? false)
        sourceComponent: DesktopEditOverlay {}
    }

    function overlayWin() {
        const v = overlayLoader.item;
        return (v && v.instances && v.instances.length > 0) ? v.instances[0] : null;
    }

    function checkFrame(tag, checkSettledPos) {
        const w = overlayWin();
        if (!w) {
            root.fails.push(tag + ": missing overlay window");
            return;
        }
        const hud = w.hudContent;
        const drawer = hud ? hud.drawerBoxItem : null;
        const dock = hud ? hud.dockPillItem : null;
        const sheet = hud ? hud.sheetCardItem : null;
        if (!hud || !drawer || !dock || !sheet) {
            root.fails.push(tag + ": missing hud/drawer/dock/sheet refs");
            return;
        }

        if (w.WlrLayershell.keyboardFocus !== WlrKeyboardFocus.None)
            root.fails.push(tag + ": keyboardFocus=" + w.WlrLayershell.keyboardFocus);

        if (dock.height > root.maxDockH) root.maxDockH = dock.height;
        if (dock.width < root.minDockW) root.minDockW = dock.width;
        if (dock.width > root.maxDockW) root.maxDockW = dock.width;

        if (!(dock.height > 30 && dock.height < 72))
            root.fails.push(tag + ": dockPill.height=" + dock.height + " (expected 30..72)");
        if (!(drawer.width > 300 && drawer.width < 840))
            root.fails.push(tag + ": drawer.width=" + drawer.width + " (expected 300..840)");

        if (hud.sheetOpen) {
            if (sheet.height > root.maxSheetH) root.maxSheetH = sheet.height;
            const minDrawerH = checkSettledPos ? 120 : 40;
            if (!(drawer.height >= minDrawerH && drawer.height < 560))
                root.fails.push(tag + ": drawer.height=" + drawer.height + " (expected " + minDrawerH + "..560)");
        }

        const regs = w.mask ? w.mask.regions : [];
        const expectedRegs = Visibilities.desktopWidgetsUnlocked ? 1 : 0;
        if (regs.length !== expectedRegs)
            root.fails.push(tag + ": mask.regions.length=" + regs.length + " expected=" + expectedRegs);

        if (expectedRegs > 0) {
            let minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
            for (let i = 0; i < regs.length; i++) {
                const r = regs[i];
                if (r.width <= 0 || r.height <= 0) {
                    root.fails.push(tag + ": region[" + i + "] empty " + r.width + "x" + r.height);
                    continue;
                }
                minX = Math.min(minX, r.x);
                minY = Math.min(minY, r.y);
                maxX = Math.max(maxX, r.x + r.width);
                maxY = Math.max(maxY, r.y + r.height);
            }
            const bw = maxX - minX;
            const bh = maxY - minY;
            if (bw > root.maxMaskW) root.maxMaskW = bw;
            if (bh > root.maxMaskH) root.maxMaskH = bh;
            for (let i = 0; i < regs.length; i++) {
                const r = regs[i];
                if (!(r.width < 840 && r.height < 560))
                    root.fails.push(tag + ": reg[" + i + "] oversized " + r.width + "x" + r.height);
            }
            if (!(bw < 840 && bh < 560))
                root.fails.push(tag + ": mask union oversized " + bw + "x" + bh);
        }

        if (checkSettledPos && w.height > 200) {
            const atTop = GlobalConfig.bar.position === "bottom";
            if (hud.dockAtTop !== atTop)
                root.fails.push(tag + ": dockAtTop=" + hud.dockAtTop + " expected=" + atTop);
            if (atTop) {
                if (drawer.y > 40 && hud.notchClearance <= 0)
                    root.fails.push(tag + ": top-docked drawer.y=" + drawer.y);
                if (hud.sheetOpen && sheet.y < dock.y + dock.height - 1)
                    root.fails.push(tag + ": top-docked sheet.y=" + sheet.y + " overlaps dock bottom=" + (dock.y + dock.height));
            } else {
                if (drawer.y + drawer.height < w.height - 4)
                    root.fails.push(tag + ": bottom-docked drawer bottom=" + (drawer.y + drawer.height) + " winH=" + w.height);
                if (hud.sheetOpen && sheet.y + sheet.height > dock.y + 1)
                    root.fails.push(tag + ": bottom-docked sheet bottom=" + (sheet.y + sheet.height) + " overlaps dock.y=" + dock.y);
            }
        }
    }

    // 60Hz frame sampler catching any single-frame dual-anchor stretch during transitions!
    Timer {
        id: frameSampler
        interval: 16
        repeat: true
        running: root.samplingActive
        onTriggered: {
            if (!Visibilities.desktopWidgetsUnlocked)
                return;
            const w = root.overlayWin();
            if (!w || !w.hudContent || w.hudContent.dockPillItem.width <= 0)
                return;
            root.sampleCount++;
            root.checkFrame("FRAME_" + root.sampleCount, false);
        }
    }

    readonly property var steps: [
        // Collapsed dock across all 6 transitions
        { tab: "", pos: "top" },
        { tab: "", pos: "bottom" },
        { tab: "", pos: "left" },
        { tab: "", pos: "right" },
        { tab: "", pos: "top" },
        { tab: "", pos: "bottom" },
        // Open Taskbar across full cycle
        { tab: "taskbar", pos: "top" },
        { tab: "taskbar", pos: "bottom" },
        { tab: "taskbar", pos: "left" },
        { tab: "taskbar", pos: "right" },
        { tab: "taskbar", pos: "top" },
        { tab: "taskbar", pos: "bottom" },
        // Open Widgets, Notch, Layout across top <-> bottom
        { tab: "widgets", pos: "top" },
        { tab: "widgets", pos: "bottom" },
        { tab: "notch", pos: "top" },
        { tab: "notch", pos: "bottom" },
        { tab: "layout", pos: "top" },
        { tab: "layout", pos: "bottom" }
    ]

    property int stepIdx: -1

    Timer {
        id: closeVerifyTimer
        interval: 30
        repeat: false
        onTriggered: {
            const w = root.overlayWin();
            if (!w) {
                root.fails.push("CLOSE_IMMEDIATE: window missing during exit");
                return;
            }
            const regs = w.mask ? w.mask.regions : [];
            if (regs.length !== 0)
                root.fails.push("CLOSE_IMMEDIATE: mask not cleared immediately (len=" + regs.length + ")");
        }
    }

    Timer {
        id: finalQuitTimer
        interval: 700
        repeat: false
        onTriggered: {
            if (overlayLoader.active)
                root.fails.push("FINAL: overlayLoader still active after close");
            console.log("OVAL_SAMPLES=" + root.sampleCount + " MAX_DOCK_H=" + Math.round(root.maxDockH) + " DOCK_W=" + Math.round(root.minDockW) + ".." + Math.round(root.maxDockW) + " MAX_SHEET_H=" + Math.round(root.maxSheetH) + " MAX_MASK=" + Math.round(root.maxMaskW) + "x" + Math.round(root.maxMaskH));
            console.log("OVAL_FAILS=" + root.fails.length);
            for (let i = 0; i < Math.min(root.fails.length, 25); i++)
                console.log("OVAL_FAIL: " + root.fails[i]);
            Qt.callLater(() => Qt.quit());
        }
    }

    Timer {
        id: driver
        interval: 520
        running: true
        repeat: true
        onTriggered: {
            if (root.stepIdx === -1) {
                GlobalConfig.bar.position = "top";
                Visibilities.openDesktopEdit("", root.scr ? root.scr.name : "");
                root.samplingActive = true;
                root.stepIdx = 0;
                return;
            }

            if (root.stepIdx > 0 && root.stepIdx <= root.steps.length) {
                const prev = root.steps[root.stepIdx - 1];
                root.checkFrame("SETTLED_" + prev.tab + "_" + prev.pos, true);
            }

            if (root.stepIdx >= root.steps.length) {
                driver.stop();
                root.samplingActive = false;
                Visibilities.closeDesktopEdit();
                closeVerifyTimer.start();
                finalQuitTimer.start();
                return;
            }

            const s = root.steps[root.stepIdx];
            Visibilities.desktopEditTab = s.tab;
            GlobalConfig.bar.position = s.pos;
            root.stepIdx++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=35)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "studio_top_bottom_dock_no_oval_regression")
    assert "OVAL_FAILS=0" in out, out
    m = re.search(r'OVAL_SAMPLES=(\d+) MAX_DOCK_H=(\d+)', out)
    assert m and int(m.group(1)) >= 80 and int(m.group(2)) < 72, out
    print(f"PASS: test_studio_top_bottom_dock_no_oval_regression ({m.group(0)})")


def test_studio_animations_reliable_bottom_and_top() -> None:
    """Verify entrance/exit reveal, active-tab sliding indicator x/width, sheet implicitHeight morph, dock top<->bottom flip, and tab crossfade ALL interpolate smoothly at bottom, at top, across repeated tab switches, and after close+reopen."""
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
        active: Visibilities.desktopWidgetsUnlocked || (Visibilities.desktopEditKeepLoaded ?? false)
        sourceComponent: DesktopEditOverlay {}
    }

    // Secondary StudioHudContent with controllable viewport height so sheetCard's `Behavior on implicitHeight`
    // can be directly observed morphing smoothly at BOTH bottom and top dock positions.
    FloatingWindow {
        visible: false
        implicitWidth: 960
        implicitHeight: 720

        StudioHudContent {
            id: morphHud
            width: 960
            height: 720
            targetScreen: root.scr
            screenName: root.scr ? root.scr.name : ""
        }
    }

    function hud() {
        const v = overlayLoader.item;
        const w = (v && v.instances && v.instances.length > 0) ? v.instances[0] : null;
        return w ? w.hudContent : null;
    }

    // Track observed intermediate animation samples per phase
    property string phase: "init"
    property bool sawRevealOpen1: false
    property bool sawSheetOpenBot: false
    property bool sawPillSlideBot1: false
    property bool sawPillSlideBot2: false
    property bool sawCrossfadeBot: false
    property bool sawSheetHeightBot: false
    property bool sawDockFlipToTop: false
    property bool sawPillSlideTop1: false
    property bool sawPillSlideTop2: false
    property bool sawCrossfadeTop: false
    property bool sawSheetOpenTop: false
    property bool sawSheetHeightTop: false
    property bool sawRevealCloseTop: false
    property bool sawRevealReopenTop: false
    property bool sawPillSlideAfterReopen: false

    property real pillStartX: -1
    property real pillEndX: -1
    property real prevSheetH: -1
    property int sheetHStepsBot: 0
    property int sheetHStepsTop: 0

    Timer {
        id: sampler
        interval: 16
        repeat: true
        running: true
        onTriggered: {
            const h = root.hud();
            if (!h) return;
            const rev = h.revealProgress;
            const sp = h.sheetProgress;
            const dtp = h.dockTopProgress;
            const px = h.activeTabPillItem ? h.activeTabPillItem.x : -1;
            const sh = morphHud.drawerBoxItem ? morphHud.drawerBoxItem.height : -1;
            const cop = h.contentOpacity !== undefined ? h.contentOpacity : 1;

            if (root.phase === "open1" && rev > 0.02 && rev < 0.98)
                root.sawRevealOpen1 = true;
            if (root.phase === "sheetOpenBot") {
                if (sp > 0.02 && sp < 0.98) root.sawSheetOpenBot = true;
            }
            if (root.phase === "sheetMorphBot") {
                if (sh > 0 && root.prevSheetH > 0 && Math.abs(sh - root.prevSheetH) > 0.5)
                    root.sheetHStepsBot++;
                if (root.sheetHStepsBot >= 3) root.sawSheetHeightBot = true;
                if (sh > 0) root.prevSheetH = sh;
            }
            if (root.phase === "pillBot1") {
                if (px > Math.min(root.pillStartX, root.pillEndX) + 4 && px < Math.max(root.pillStartX, root.pillEndX) - 4)
                    root.sawPillSlideBot1 = true;
                if (cop < 0.92) root.sawCrossfadeBot = true;
            }
            if (root.phase === "pillBot2") {
                if (px > Math.min(root.pillStartX, root.pillEndX) + 4 && px < Math.max(root.pillStartX, root.pillEndX) - 4)
                    root.sawPillSlideBot2 = true;
            }
            if (root.phase === "flipToTop" && dtp > 0.02 && dtp < 0.98)
                root.sawDockFlipToTop = true;
            if (root.phase === "pillTop1") {
                if (px > Math.min(root.pillStartX, root.pillEndX) + 4 && px < Math.max(root.pillStartX, root.pillEndX) - 4)
                    root.sawPillSlideTop1 = true;
                if (cop < 0.92) root.sawCrossfadeTop = true;
            }
            if (root.phase === "pillTop2") {
                if (px > Math.min(root.pillStartX, root.pillEndX) + 4 && px < Math.max(root.pillStartX, root.pillEndX) - 4)
                    root.sawPillSlideTop2 = true;
            }
            if (root.phase === "sheetReopenTop") {
                if (sp > 0.02 && sp < 0.98) root.sawSheetOpenTop = true;
            }
            if (root.phase === "sheetMorphTop") {
                if (sh > 0 && root.prevSheetH > 0 && Math.abs(sh - root.prevSheetH) > 0.5)
                    root.sheetHStepsTop++;
                if (root.sheetHStepsTop >= 3) root.sawSheetHeightTop = true;
                if (sh > 0) root.prevSheetH = sh;
            }
            if (root.phase === "closeTop" && rev > 0.02 && rev < 0.98)
                root.sawRevealCloseTop = true;
            if (root.phase === "reopenTop" && rev > 0.02 && rev < 0.98)
                root.sawRevealReopenTop = true;
            if (root.phase === "pillAfterReopen") {
                if (px > Math.min(root.pillStartX, root.pillEndX) + 4 && px < Math.max(root.pillStartX, root.pillEndX) - 4)
                    root.sawPillSlideAfterReopen = true;
            }
        }
    }

    function tabX(h, idx) {
        // Measure target tab x via activeTabPill parent's Row sibling
        if (!h || !h.activeTabPillItem || !h.activeTabPillItem.parent) return 0;
        const track = h.activeTabPillItem.parent;
        const row = track.children.length > 1 ? track.children[1] : null;
        if (!row || idx < 0 || idx >= row.children.length) return 0;
        return row.children[idx].x;
    }

    property int step: 0

    Timer {
        interval: 620
        running: true
        repeat: true
        onTriggered: {
            const h = root.hud();
            if (root.step === 0) {
                GlobalConfig.bar.position = "top";
                GlobalConfig.notch.enabled = true;
                root.phase = "open1";
                Visibilities.openDesktopEdit("", root.scr ? root.scr.name : "");
            } else if (root.step === 1) {
                // Open notch sheet at bottom
                root.phase = "sheetOpenBot";
                Visibilities.desktopEditTab = "notch";
            } else if (root.step === 2) {
                // Morph drawerBox.height at bottom
                root.prevSheetH = morphHud.drawerBoxItem ? morphHud.drawerBoxItem.height : -1;
                root.phase = "sheetMorphBot";
                morphHud.height = 380;
            } else if (root.step === 3) {
                morphHud.height = 720;
                // Switch notch (2) -> widgets (0) at bottom
                root.pillStartX = root.tabX(h, 2);
                root.pillEndX = root.tabX(h, 0);
                root.phase = "pillBot1";
                Visibilities.desktopEditTab = "widgets";
            } else if (root.step === 4) {
                // Switch widgets (0) -> layout (3) at bottom
                root.pillStartX = root.tabX(h, 0);
                root.pillEndX = root.tabX(h, 3);
                root.phase = "pillBot2";
                Visibilities.desktopEditTab = "layout";
            } else if (root.step === 5) {
                // Flip dock from bottom -> top
                root.phase = "flipToTop";
                GlobalConfig.bar.position = "bottom";
            } else if (root.step === 6) {
                // Switch layout (3) -> widgets (0) AT TOP!
                root.pillStartX = root.tabX(h, 3);
                root.pillEndX = root.tabX(h, 0);
                root.phase = "pillTop1";
                Visibilities.desktopEditTab = "widgets";
            } else if (root.step === 7) {
                // Switch widgets (0) -> taskbar (1) AT TOP!
                root.pillStartX = root.tabX(h, 0);
                root.pillEndX = root.tabX(h, 1);
                root.phase = "pillTop2";
                Visibilities.desktopEditTab = "taskbar";
            } else if (root.step === 8) {
                // Collapse sheet while top-docked
                root.phase = "collapseSheetTop";
                Visibilities.desktopEditTab = "";
            } else if (root.step === 9) {
                // Reopen notch sheet while top-docked
                root.phase = "sheetReopenTop";
                Visibilities.desktopEditTab = "notch";
            } else if (root.step === 10) {
                // Morph drawerBox.height AT TOP
                root.prevSheetH = morphHud.drawerBoxItem ? morphHud.drawerBoxItem.height : -1;
                root.phase = "sheetMorphTop";
                morphHud.height = 380;
            } else if (root.step === 11) {
                morphHud.height = 720;
                // Close entire HUD while top-docked
                root.phase = "closeTop";
                Visibilities.closeDesktopEdit();
            } else if (root.step === 12) {
                // Wait extra tick to guarantee full unload
                root.phase = "waitUnload";
            } else if (root.step === 13) {
                // Reopen HUD DIRECTLY into a tab while STILL top-docked (just like Nexus "Edit live on desktop"!)
                root.phase = "reopenTop";
                Visibilities.openDesktopEdit("widgets", root.scr ? root.scr.name : "");
            } else if (root.step === 14) {
                // Switch widgets (0) -> layout (3) AFTER direct reopen while top-docked!
                root.pillStartX = root.tabX(h, 0);
                root.pillEndX = root.tabX(h, 3);
                root.phase = "pillAfterReopen";
                Visibilities.desktopEditTab = "layout";
            } else if (root.step === 15) {
                console.log("ANIM_RESULTS:"
                    + " revealOpen1=" + root.sawRevealOpen1
                    + " sheetOpenBot=" + root.sawSheetOpenBot
                    + " sheetHeightBot=" + root.sawSheetHeightBot
                    + " pillBot1=" + root.sawPillSlideBot1
                    + " pillBot2=" + root.sawPillSlideBot2
                    + " crossfadeBot=" + root.sawCrossfadeBot
                    + " dockFlip=" + root.sawDockFlipToTop
                    + " pillTop1=" + root.sawPillSlideTop1
                    + " pillTop2=" + root.sawPillSlideTop2
                    + " crossfadeTop=" + root.sawCrossfadeTop
                    + " sheetOpenTop=" + root.sawSheetOpenTop
                    + " sheetHeightTop=" + root.sawSheetHeightTop
                    + " revealCloseTop=" + root.sawRevealCloseTop
                    + " revealReopenTop=" + root.sawRevealReopenTop
                    + " pillAfterReopen=" + root.sawPillSlideAfterReopen);
                stop();
                sampler.stop();
                Qt.callLater(() => Qt.quit());
            }
            root.step++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=35)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "studio_animations_reliable_bottom_and_top")
    required_flags = (
        "revealOpen1=true",
        "sheetOpenBot=true",
        "sheetHeightBot=true",
        "pillBot1=true",
        "pillBot2=true",
        "crossfadeBot=true",
        "dockFlip=true",
        "pillTop1=true",
        "pillTop2=true",
        "crossfadeTop=true",
        "sheetOpenTop=true",
        "sheetHeightTop=true",
        "revealCloseTop=true",
        "revealReopenTop=true",
        "pillAfterReopen=true",
    )
    for flag in required_flags:
        assert flag in out, f"Missing animation signal {flag}:\n{out}"
    print("PASS: test_studio_animations_reliable_bottom_and_top")


def test_taskbar_unified_dnd_and_duplicate_guard() -> None:
    """Verify OnBarEditOverlay live-bar geometry mapping (incl. disabled entry index offset), direct on-bar reorder, cross-section move, available-to-live-bar drop, off-bar removal, inline quick-tweak mutations, TaskbarEditTab duplicate guard, and zero unwanted monitor overrides."""
    seed = '{"bar":{"position":"top","entries":{"start":[{"id":"logo","enabled":true},{"id":"pomodoro","enabled":false},{"id":"workspaces","enabled":true}],"center":[],"end":[{"id":"tray","enabled":true},{"id":"clock","enabled":true},{"id":"statusIcons","enabled":true},{"id":"power","enabled":true}]}}}\n'
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.drawers as Drawers
import qs.modules.background.edit

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []

    Drawers.ContentWindow {
        id: liveWin
        screen: root.scr
    }

    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 1920
        implicitHeight: 1080

        Item {
            anchors.fill: parent

            TaskbarEditTab {
                id: tb
                width: 640
                x: 640
                y: 660
                screenName: root.scr ? root.scr.name : ""
            }

            OnBarEditOverlay {
                id: barEd
                anchors.fill: parent
                screenName: root.scr ? root.scr.name : ""
                liveBar: liveWin.bar
                availableTrayItem: tb.availableTrayItem
            }
        }
    }

    function idsOf(sec) {
        const list = GlobalConfig.bar.entries[sec].values;
        const out = [];
        for (let i = 0; i < list.length; i++)
            out.push(String(list[i].id));
        return out;
    }

    function availIds() {
        const out = [];
        for (let i = 0; i < tb.availableCatalog.length; i++)
            out.push(String(tb.availableCatalog[i].id));
        return out;
    }

    property int step: 0

    Timer {
        interval: 320
        running: true
        repeat: true
        onTriggered: {
            if (root.step === 0) {
                barEd.refreshLayout();
                // 1. Single-instance filter in availableCatalog (pomodoro is placed even though disabled)
                const av0 = root.availIds();
                for (const placed of ["logo", "pomodoro", "workspaces", "tray", "clock", "statusIcons", "power"]) {
                    if (av0.indexOf(placed) !== -1)
                        root.fails.push("placed item still in availableCatalog: " + placed);
                }
                for (const unplaced of ["activeWindow", "dock", "spotify", "github", "spacer"]) {
                    if (av0.indexOf(unplaced) === -1)
                        root.fails.push("unplaced item missing from availableCatalog: " + unplaced);
                }
                if (tb.notchAutoInlineOnBar && av0.indexOf("notch") !== -1)
                    root.fails.push("auto-inline notch should be hidden from availableCatalog on top bar");

                // 2. Duplicate guard rejects placing already-placed standard component
                if (tb.insertEntryAt("center", "clock", 0))
                    root.fails.push("duplicate clock was not rejected");

                // 3. Spacer stays multi-addable
                if (!tb.addEntry("spacer", "start") || !tb.addEntry("spacer", "end"))
                    root.fails.push("multi-spacer insert failed");
                if (root.availIds().indexOf("spacer") === -1)
                    root.fails.push("spacer disappeared from availableCatalog");
            } else if (root.step === 1) {
                barEd.refreshLayout();
                // 4. Verify live-bar geometry mapping accounts for disabled 'pomodoro' at start[1]
                const wsEntry = barEd.placedItems.find(it => it.id === "workspaces");
                if (!wsEntry) {
                    root.fails.push("workspaces not found in barEd.placedItems (count=" + barEd.placedItems.length + ")");
                } else if (wsEntry.configIndex !== 2) {
                    root.fails.push("workspaces configIndex expected 2 (skipping disabled pomodoro) got " + wsEntry.configIndex);
                }

                // 5. Direct insert into live center section via OnBarEditOverlay
                if (!barEd.insertEntryAt("center", "spotify", 0))
                    root.fails.push("barEd insertEntryAt center spotify failed");
                if (root.idsOf("center").join(",") !== "spotify")
                    root.fails.push("center expected spotify got " + root.idsOf("center").join(","));

                // 6. Direct reorder inside end section: move power before clock
                const clkIdx = root.idsOf("end").indexOf("clock");
                const pwrIdx = root.idsOf("end").indexOf("power");
                if (!barEd.reorderEntry("end", pwrIdx, clkIdx))
                    root.fails.push("barEd reorderEntry power->clock failed");
                const endAfter = root.idsOf("end");
                if (endAfter.indexOf("power") >= endAfter.indexOf("clock"))
                    root.fails.push("power did not move before clock: " + endAfter.join(","));

                // 7. Cross-section move: spotify center[0] -> start[0]
                if (!barEd.moveEntryAcross("center", 0, "start", 0))
                    root.fails.push("barEd moveEntryAcross failed");
                if (root.idsOf("start")[0] !== "spotify" || root.idsOf("center").length !== 0)
                    root.fails.push("cross-lane move mismatch: start=" + root.idsOf("start").join(","));

                // 8. Off-bar drag-to-remove feedback
                barEd.beginDrag("bar", "start", 0, "spotify", true, 50, 12, 80, 28, 400, 420, 40, 14);
                if (barEd.dropZone !== "remove" || !barEd.isRemovingOverTray)
                    root.fails.push("off-bar remove zone failed: zone=" + barEd.dropZone + " rem=" + barEd.isRemovingOverTray);
                barEd.commitDrag();
                if (root.idsOf("start").indexOf("spotify") !== -1)
                    root.fails.push("spotify still in start after off-bar remove");

                // 9. Inline module quick-tweak mutation (clock.showSeconds)
                barEd.setBarSubBool("clock", "showSeconds", true);
                if (!GlobalConfig.bar.clock.showSeconds)
                    root.fails.push("inline clock showSeconds toggle failed");
            } else if (root.step === 3) {
                const sc = root.scr ? GlobalConfig.forScreen(root.scr.name) : null;
                if (sc) {
                    for (const sec of ["start", "center", "end"]) {
                        if (sc.bar.entries[sec].isOverride("values"))
                            root.fails.push("unwanted monitor override on bar.entries." + sec);
                    }
                    if (sc.bar.clock.isOverride("showSeconds"))
                        root.fails.push("unwanted monitor override on bar.clock.showSeconds");
                }
                console.log("DND_FAILS=" + root.fails.length);
                for (let i = 0; i < root.fails.length; i++)
                    console.log("DND_FAIL: " + root.fails[i]);
                stop();
                Qt.callLater(() => Qt.quit());
            }
            root.step++;
        }
    }
}
"""
    with tempfile.TemporaryDirectory(prefix="vacuited-dnd-cfg-") as cfg_dir, \
         tempfile.TemporaryDirectory(prefix="vacuited-dnd-cache-") as cache_dir:
        cfg_root = Path(cfg_dir) / "caelestia"
        cfg_root.mkdir(parents=True, exist_ok=True)
        (cfg_root / "shell.json").write_text(seed, encoding="utf-8")
        rc, out = qs_harness.run_qml(
            qml,
            timeout=25,
            extra_env={
                "XDG_CONFIG_HOME": cfg_dir,
                "XDG_CACHE_HOME": cache_dir,
                "HYPRLAND_INSTANCE_SIGNATURE": "",
            },
        )
        assert rc == 0, f"quickshell exited {rc}:\n{out}"
        _assert_clean(out, "taskbar_unified_dnd_and_duplicate_guard")
        assert "DND_FAILS=0" in out, out
        monitors_dir = cfg_root / "monitors"
        mon_files = list(monitors_dir.rglob("*.json")) if monitors_dir.exists() else []
        non_empty = {str(p): json.loads(p.read_text(encoding="utf-8")) for p in mon_files if json.loads(p.read_text(encoding="utf-8"))}
        assert not non_empty, f"Unwanted per-monitor override keys written: {non_empty}"
    print("PASS: test_taskbar_unified_dnd_and_duplicate_guard")


def test_widgets_place_at_popovers_and_notch_clearance() -> None:
    """Verify WidgetsEditTab.placeWidgetAt (single + multi-instance, zero monitor overrides), all 3 borderless glass Quick Popovers, and top-docked Notch clearance when bar.position === 'bottom'."""
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.services
import qs.modules.drawers as Drawers
import qs.modules.background
import qs.modules.background.edit
import qs.modules.background.components

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []

    Drawers.ContentWindow {
        id: liveWin
        screen: root.scr
    }

    Loader {
        id: overlayLoader
        active: Visibilities.desktopWidgetsUnlocked || (Visibilities.desktopEditKeepLoaded ?? false)
        sourceComponent: DesktopEditOverlay {}
    }

    FloatingWindow {
        visible: false
        implicitWidth: 1280
        implicitHeight: 800

        Item {
            anchors.fill: parent

            WidgetsEditTab {
                id: wt
                width: 700
                screenName: root.scr ? root.scr.name : ""
            }

            StudioHudContent {
                id: hud
                anchors.fill: parent
                targetScreen: root.scr
                screenName: root.scr ? root.scr.name : ""
            }

            ClockQuickPopover {
                id: clkPop
                open: true
                safeRight: 1280
                safeBottom: 800
            }

            LyricsQuickPopover {
                id: lyrPop
                open: true
                safeRight: 1280
                safeBottom: 800
            }

            WidgetQuickPopover {
                id: widPop
                open: true
                widgetId: "weather"
                widgetType: "weather"
                sizeMode: "1x1"
                supportedSizes: ["1x1", "1x2", "2x2"]
                safeRight: 1280
                safeBottom: 800
            }
        }
    }

    property int step: 0

    Timer {
        interval: 340
        running: true
        repeat: true
        onTriggered: {
            if (root.step === 0) {
                GlobalConfig.bar.position = "bottom";
                GlobalConfig.notch.enabled = true;
                GlobalConfig.notch.showClock = true;
                GlobalConfig.notch.showOnEmptyWorkspace = true;
                GlobalConfig.notch.showWithWindows = true;
                Visibilities.openDesktopEdit("widgets", root.scr ? root.scr.name : "");

                // placeWidgetAt single-instance + multi-instance
                if (!wt.placeWidgetAt("calendar", 220, 140))
                    root.fails.push("placeWidgetAt calendar failed");
                const calEntry = GlobalConfig.background.desktopWidgets.entries.values.find(e => e.id === "calendar");
                if (!calEntry || !calEntry.enabled || calEntry.x !== 220 || calEntry.y !== 140)
                    root.fails.push("calendar position/enabled mismatch");

                const beforeCd = GlobalConfig.background.desktopWidgets.entries.values.filter(e => (e.type || e.id).indexOf("countdown") === 0).length;
                if (!wt.placeWidgetAt("countdown", 520, 260))
                    root.fails.push("placeWidgetAt countdown failed");
                const afterCd = GlobalConfig.background.desktopWidgets.entries.values.filter(e => (e.type || e.id).indexOf("countdown") === 0).length;
                if (afterCd !== beforeCd + 1)
                    root.fails.push("multi-instance countdown did not insert new entry");

                // All 3 popovers mounted with positive geometry
                if (!(clkPop.cardItem.width > 200 && clkPop.cardItem.height > 150))
                    root.fails.push("ClockQuickPopover bad geometry");
                if (!(lyrPop.cardItem.width > 200 && lyrPop.cardItem.height > 150))
                    root.fails.push("LyricsQuickPopover bad geometry");
                if (!(widPop.cardItem.width > 200 && widPop.cardItem.height > 150))
                    root.fails.push("WidgetQuickPopover bad geometry");
            } else if (root.step === 2) {
                const notchVis = liveWin.interactionWrapper.panels.notch.visible;
                const notchH = liveWin.interactionWrapper.panels.notch.height;
                if (notchVis && notchH > 2) {
                    if (!(hud.notchClearance > notchH))
                        root.fails.push("notchClearance=" + hud.notchClearance + " <= notchH=" + notchH);
                    if (hud.drawerBoxItem.y < hud.notchClearance - 2)
                        root.fails.push("drawer overlaps notch: drawer.y=" + hud.drawerBoxItem.y + " clearance=" + hud.notchClearance);
                    if (hud.edgeBlobInvertedItem.visible || hud.edgeBlobInvertedItem.group !== null)
                        root.fails.push("edgeBlobInverted stayed attached while notch active");
                }
                const sc = root.scr ? GlobalConfig.forScreen(root.scr.name) : null;
                if (sc && sc.background.desktopWidgets.entries.isOverride("values"))
                    root.fails.push("unwanted monitor override on desktopWidgets.entries");

                // Test Notch OFF -> ON toggle while bar is at bottom
                GlobalConfig.notch.enabled = false;
            } else if (root.step === 4) {
                if (hud.notchClearance !== 0 || !hud.attachToEdge)
                    root.fails.push("notch OFF failed to re-attach: clear=" + hud.notchClearance + " attach=" + hud.attachToEdge);
                GlobalConfig.notch.enabled = true;
            } else if (root.step === 6) {
                const notchVis = liveWin.interactionWrapper.panels.notch.visible;
                const notchH = liveWin.interactionWrapper.panels.notch.height;
                if (notchVis && notchH > 2) {
                    if (hud.attachToEdge)
                        root.fails.push("notch ON failed to detach attachToEdge");
                    if (hud.edgeBlobInvertedItem.visible || hud.edgeBlobInvertedItem.group !== null)
                        root.fails.push("notch ON left edgeBlobInverted visible/attached!");
                    if (hud.drawerBoxItem.y < hud.notchClearance - 2)
                        root.fails.push("notch ON drawer overlaps notch: drawer.y=" + hud.drawerBoxItem.y + " clearance=" + hud.notchClearance);
                }

                // Verify DesktopEditOverlay mask expands fullscreen when drag is armed/active
                const ov = overlayLoader.item;
                const ow = (ov && ov.instances && ov.instances.length > 0) ? ov.instances[0] : null;
                if (!ow) {
                    root.fails.push("overlay window missing for drag mask check");
                } else {
                    const hudOv = ow.hudContent;
                    hudOv.setDragArmed(true);
                    hudOv.beginWidgetDrag("calendar", "Calendar", "calendar_month", -1, 164, 164, 500, 400);
                    const regsOn = ow.mask ? ow.mask.regions : [];
                    if (regsOn.length !== 1 || regsOn[0].width < ow.width - 1 || regsOn[0].height < ow.height - 1)
                        root.fails.push("fullDragMaskRegion did not expand fullscreen: len=" + regsOn.length + " " + (regsOn[0] ? (regsOn[0].width + "x" + regsOn[0].height) : "none") + " win=" + ow.width + "x" + ow.height);

                    hudOv.cancelWidgetDrag();
                    const regsOff = ow.mask ? ow.mask.regions : [];
                    if (regsOff.length !== 1 || regsOff[0].width >= ow.width || regsOff[0].height >= ow.height)
                        root.fails.push("mask did not snap back after cancelWidgetDrag: " + (regsOff[0] ? (regsOff[0].width + "x" + regsOff[0].height) : "none"));
                }

                console.log("POP_CLEAR_OK=" + (root.fails.length === 0) + " NOTCH_CLEAR=" + hud.notchClearance + " DRAWER_Y=" + hud.drawerBoxItem.y + " EDGE_VIS=" + hud.edgeBlobInvertedItem.visible);
                for (let i = 0; i < root.fails.length; i++)
                    console.log("POP_CLEAR_FAIL: " + root.fails[i]);
                Visibilities.closeDesktopEdit();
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
    _assert_clean(out, "widgets_place_at_popovers_and_notch_clearance")
    assert "POP_CLEAR_OK=true" in out, out
    print("PASS: test_widgets_place_at_popovers_and_notch_clearance")


def test_notch_entry_vertical_clipping_all_scales() -> None:
    """Verify NotchEntry.qml fits strictly inside Tokens.sizes.bar.innerWidth across scales 0.75, 0.85, 1.0, 1.25 (both stacked and inline clock layouts) with zero child vertical overflow."""
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.bar.components as BarComps

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []
    property var cases: [
        { scale: 0.75, layout: "stacked" },
        { scale: 0.75, layout: "inline" },
        { scale: 0.85, layout: "stacked" },
        { scale: 0.85, layout: "inline" },
        { scale: 1.00, layout: "stacked" },
        { scale: 1.00, layout: "inline" },
        { scale: 1.25, layout: "stacked" },
        { scale: 1.25, layout: "inline" }
    ]
    property int idx: -1

    QtObject {
        id: fakeBar
        readonly property bool isHorizontal: true
        function sectionIdFor() { return "center"; }
    }

    QtObject {
        id: fakePopouts
        property bool hasCurrent: false
        property string currentName: ""
        property string currentSection: ""
        property real currentCenter: 0
    }

    FloatingWindow {
        visible: true
        implicitWidth: 640
        implicitHeight: 120

        Item {
            id: host
            anchors.fill: parent
            Tokens.screen: root.scr ? root.scr.name : ""

            BarComps.NotchEntry {
                id: entry
                anchors.centerIn: parent
                bar: fakeBar
                popouts: fakePopouts
            }
        }
    }

    function checkBounds(tag) {
        const inner = Math.round(host.Tokens.sizes.bar.innerWidth);
        if (entry.height > inner + 0.5)
            root.fails.push(tag + ": entry.height=" + entry.height + " > barInner=" + inner);

        let maxOverflow = 0;
        let checkedKids = 0;
        function walk(item, depth) {
            if (!item || !item.visible) return;
            const kids = item.children || [];
            if (depth > 0 && item.width > 0 && item.height > 0) {
                const topPt = item.mapToItem(entry, 0, 0);
                const botPt = item.mapToItem(entry, 0, item.height);
                const topOv = Math.max(0, -topPt.y);
                const botOv = Math.max(0, botPt.y - inner);
                const ov = Math.max(topOv, botOv);
                if (ov > maxOverflow) maxOverflow = ov;
                checkedKids++;
                if (topPt.y < -1.0 || botPt.y > inner + 1.0) {
                    root.fails.push(tag + ": child overflow " + item.toString() + " y=[" + topPt.y.toFixed(1) + ".." + botPt.y.toFixed(1) + "] barInner=" + inner);
                }
            }
            for (let i = 0; i < kids.length; i++)
                walk(kids[i], depth + 1);
        }
        walk(entry, 0);
        if (checkedKids < 3)
            root.fails.push(tag + ": too few visible children checked (" + checkedKids + ")");
        console.log("NOTCH_SCALE_CHECK " + tag + " barInner=" + inner + " entryH=" + Math.round(entry.height) + " effLayout=" + entry.effectiveClockLayout + " maxOv=" + maxOverflow.toFixed(2) + " kids=" + checkedKids);
    }

    Timer {
        interval: 220
        running: true
        repeat: true
        onTriggered: {
            if (root.idx === -1) {
                GlobalConfig.notch.showClock = true;
                GlobalConfig.notch.showDate = true;
                GlobalConfig.notch.showClockSeconds = true;
                GlobalConfig.notch.showMusic = true;
                GlobalConfig.notch.showFocus = true;
                root.idx = 0;
                const c0 = root.cases[0];
                GlobalConfig.appearance.scale = c0.scale;
                GlobalConfig.notch.clockLayout = c0.layout;
                return;
            }

            const prev = root.cases[root.idx];
            root.checkBounds("s=" + prev.scale.toFixed(2) + "_" + prev.layout);

            root.idx++;
            if (root.idx >= root.cases.length) {
                console.log("NOTCH_CLIP_FAILS=" + root.fails.length);
                for (let i = 0; i < root.fails.length; i++)
                    console.log("NOTCH_CLIP_FAIL: " + root.fails[i]);
                stop();
                Qt.callLater(() => Qt.quit());
                return;
            }
            const nx = root.cases[root.idx];
            GlobalConfig.appearance.scale = nx.scale;
            GlobalConfig.notch.clockLayout = nx.layout;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=25)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "notch_entry_vertical_clipping_all_scales")
    assert "NOTCH_CLIP_FAILS=0" in out, out
    print("PASS: test_notch_entry_vertical_clipping_all_scales")


def test_popover_placement_exit_and_no_center_label() -> None:
    """Verify Clock/Lyrics/Widget QuickPopovers never slam to (0,0), respect maxHeight and side placement, emit exitFinished on close, and OnBarEditOverlay renders no 'Center' text when center is empty."""
    seed = '{"bar":{"position":"top","entries":{"center":[],"start":[{"id":"logo","enabled":true},{"id":"workspaces","enabled":true}],"end":[{"id":"tray","enabled":true},{"id":"statusIcons","enabled":true},{"id":"power","enabled":true}]}}}\n'
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.drawers as Drawers
import qs.modules.background.components
import qs.modules.background.edit

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []
    property int lyrExits: 0
    property int widExits: 0
    property int clkExits: 0

    Drawers.ContentWindow {
        id: liveWin
        screen: root.scr
    }

    FloatingWindow {
        visible: true
        implicitWidth: 1920
        implicitHeight: 1080

        Item {
            id: host
            anchors.fill: parent
            Config.screen: root.scr ? root.scr.name : ""
            Tokens.screen: root.scr ? root.scr.name : ""

            LyricsQuickPopover {
                id: lyrPop
                open: true
                anchorKey: "lyrics"
                anchorX: 19
                anchorY: 334
                anchorWidth: 938
                anchorHeight: 442
                safeLeft: 20
                safeTop: 58
                safeRight: 1900
                safeBottom: 1000
                onExitFinished: root.lyrExits++
            }

            WidgetQuickPopover {
                id: widPop
                open: true
                anchorKey: "media"
                widgetId: "media"
                widgetType: "media"
                sizeMode: "2x1"
                supportedSizes: ["1x1", "2x1", "2x2"]
                anchorX: 1580
                anchorY: 500
                anchorWidth: 300
                anchorHeight: 150
                safeLeft: 20
                safeTop: 58
                safeRight: 1900
                safeBottom: 1000
                onExitFinished: root.widExits++
            }

            ClockQuickPopover {
                id: clkPop
                open: true
                anchorKey: "clock"
                anchorX: 40
                anchorY: 120
                anchorWidth: 260
                anchorHeight: 200
                safeLeft: 20
                safeTop: 58
                safeRight: 1900
                safeBottom: 1000
                onExitFinished: root.clkExits++
            }

            OnBarEditOverlay {
                id: barEd
                anchors.fill: parent
                screenName: root.scr ? root.scr.name : ""
                liveBar: liveWin.bar
            }
        }
    }

    function hasVisibleText(item, target) {
        if (!item || !item.visible) return false;
        if (typeof item.text === "string" && item.text === target) return true;
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++) {
            if (hasVisibleText(kids[i], target)) return true;
        }
        return false;
    }

    property int step: 0

    Timer {
        interval: 420
        running: true
        repeat: true
        onTriggered: {
            if (root.step === 0) {
                barEd.refreshLayout();
            } else if (root.step === 1) {
                // Lyrics on left side should open to the right, clamped within safeTop/safeBottom and <= 620 tall
                const lc = lyrPop.cardItem;
                if (!(lc.x >= 19 + 938))
                    root.fails.push("Lyrics popover did not open to right: x=" + lc.x);
                if (!(lc.y >= 58 && lc.y + lc.height <= 1000))
                    root.fails.push("Lyrics popover out of vertical bounds: y=" + lc.y + " h=" + lc.height);
                if (!(lc.height <= 620))
                    root.fails.push("Lyrics popover exceeded maxHeight=620: h=" + lc.height);
                if (lc.x === 0 || lc.y === 0)
                    root.fails.push("Lyrics popover slammed to 0,0: " + lc.x + "," + lc.y);

                // Widget on right side should open to the left, vertically centered near 500 + 75 = 575
                const wc = widPop.cardItem;
                if (!(wc.x + wc.width <= 1580))
                    root.fails.push("Widget popover did not open to left: x=" + wc.x + " w=" + wc.width);
                if (!(wc.y >= 58 && wc.y + wc.height <= 1000))
                    root.fails.push("Widget popover out of vertical bounds: y=" + wc.y + " h=" + wc.height);
                const wCenterY = wc.y + wc.height * 0.5;
                if (Math.abs(wCenterY - 575) > 24)
                    root.fails.push("Widget popover not vertically centered near 575: centerY=" + wCenterY);

                // Clock on left side should open to the right, never (0,0)
                const cc = clkPop.cardItem;
                if (!(cc.x >= 40 + 260 && cc.y >= 58 && cc.height <= 620))
                    root.fails.push("Clock popover bad placement: x=" + cc.x + " y=" + cc.y + " h=" + cc.height);

                // OnBarEditOverlay must NOT show any visible "Center" label when idle with empty center section
                if (barEd.isDragging)
                    root.fails.push("barEd unexpectedly dragging");
                if (root.hasVisibleText(barEd, "Center"))
                    root.fails.push("OnBarEditOverlay rendered visible 'Center' text while idle");

                // Close all popovers and verify exitFinished fires after exit animation
                lyrPop.open = false;
                widPop.open = false;
                clkPop.open = false;
            } else if (root.step === 3) {
                if (root.lyrExits < 1)
                    root.fails.push("LyricsQuickPopover did not emit exitFinished");
                if (root.widExits < 1)
                    root.fails.push("WidgetQuickPopover did not emit exitFinished");
                if (root.clkExits < 1)
                    root.fails.push("ClockQuickPopover did not emit exitFinished");
                if (lyrPop.showing || widPop.showing || clkPop.showing)
                    root.fails.push("One or more popovers remained showing after close");

                console.log("POP_FIX_FAILS=" + root.fails.length);
                for (let i = 0; i < root.fails.length; i++)
                    console.log("POP_FIX_FAIL: " + root.fails[i]);
                stop();
                Qt.callLater(() => Qt.quit());
            }
            root.step++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=25, seed_json=seed)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "popover_placement_exit_and_no_center_label")
    assert "POP_FIX_FAILS=0" in out, out
    print("PASS: test_popover_placement_exit_and_no_center_label")


def test_live_spring_3zone_dnd_and_inspector() -> None:
    """Verify live-spring 3-zone bar editing: bucketless TaskbarEditTab + resetBarEntries, bidirectional orphan spacer pruning, live Bar.editPreview sibling shifting, ghost suppression along bar, off-bar remove hiding, BarModuleInspector quick move/nudge, all 4 bar positions, and zero monitor overrides."""
    seed = '{"appearance":{"islands":true,"islandMode":"widgets"},"bar":{"position":"top","entries":{"start":[{"id":"spacer","enabled":true},{"id":"logo","enabled":true},{"id":"workspaces","enabled":true},{"id":"spacer","enabled":true}],"center":[],"end":[{"id":"spacer","enabled":true},{"id":"tray","enabled":true},{"id":"spacer","enabled":true},{"id":"statusIcons","enabled":true},{"id":"power","enabled":true},{"id":"spacer","enabled":true}]}},"notch":{"enabled":true,"placement":"auto","showClock":true}}\n'
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.drawers as Drawers
import qs.modules.background.edit

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []

    Drawers.ContentWindow {
        id: liveWin
        screen: root.scr
    }

    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 1920
        implicitHeight: 1080

        Item {
            anchors.fill: parent

            TaskbarEditTab {
                id: tb
                width: 640
                x: 640
                y: 660
                screenName: root.scr ? root.scr.name : ""
            }

            OnBarEditOverlay {
                id: barEd
                anchors.fill: parent
                screenName: root.scr ? root.scr.name : ""
                liveBar: liveWin.bar
                liveNotch: liveWin.interactionWrapper.panels.notch
                availableTrayItem: tb.availableTrayItem
            }
        }
    }

    function hasVisibleText(item, target) {
        if (!item || !item.visible) return false;
        if (typeof item.text === "string" && item.text === target) return true;
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++) {
            if (hasVisibleText(kids[i], target)) return true;
        }
        return false;
    }

    function findChild(item, predicate) {
        if (!item) return null;
        if (predicate(item)) return item;
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++) {
            const hit = findChild(kids[i], predicate);
            if (hit) return hit;
        }
        return null;
    }

    function idsOf(sec) {
        const list = GlobalConfig.bar.entries[sec].values;
        const out = [];
        for (let i = 0; i < list.length; i++)
            out.push(String(list[i].id));
        return out;
    }

    function totalSpacers() {
        let n = 0;
        for (const s of ["start", "center", "end"]) {
            const vals = GlobalConfig.bar.entries[s].values;
            for (let i = 0; i < vals.length; i++)
                if (String(vals[i].id) === "spacer") n++;
        }
        return n;
    }

    property int step: 0

    Timer {
        interval: 340
        running: true
        repeat: true
        onTriggered: {
            const bc = liveWin.bar.barContent;
            if (root.step === 0) {
                barEd.refreshLayout();
            } else if (root.step === 1) {
                // 1. TaskbarEditTab has zero Start / Center / End bucket chips
                for (const lbl of ["Start", "Center", "End"]) {
                    if (root.hasVisibleText(tb, lbl))
                        root.fails.push("TaskbarEditTab still shows bucket chip: " + lbl);
                }

                // 2. Explicit inner spacer in endSection splits islandGroups
                if ((liveWin.bar.islandGroups?.length ?? 0) < 3)
                    root.fails.push("islandGroups did not split across explicit flex spacers: len=" + (liveWin.bar.islandGroups?.length ?? 0));

                // 3. Bidirectional orphan spacer pruning on start, center, and end
                barEd.normalizeSectionSpacers("start");
                if (root.idsOf("start").indexOf("spacer") !== -1)
                    root.fails.push("start leading/trailing orphan spacers not pruned: " + root.idsOf("start").join(","));
                barEd.normalizeSectionSpacers("end");
                const normEnd = root.idsOf("end");
                if (normEnd[0] === "spacer" || normEnd[normEnd.length - 1] === "spacer")
                    root.fails.push("end leading/trailing orphan spacer not pruned: " + normEnd.join(","));
                if (normEnd.indexOf("spacer") === -1)
                    root.fails.push("end inner spacer was wrongly pruned: " + normEnd.join(","));

                // 4. Removing tray collapses remaining orphan inner spacer
                const trayIdx = root.idsOf("end").indexOf("tray");
                barEd.removeEntry("end", trayIdx);
                if (root.idsOf("end").indexOf("spacer") !== -1)
                    root.fails.push("end inner spacer not pruned after removing tray: " + root.idsOf("end").join(","));

                // 5. Auto-inline notch exposed as draggable placed item on top bar
                const autoN = barEd.placedItems.find(it => it.section === "autoNotch" && it.id === "notch");
                if (!autoN)
                    root.fails.push("OnBarEditOverlay did not expose live autoNotch");
            } else if (root.step === 2) {
                barEd.refreshLayout();
                // 6. Live-spring drag: dragging logo past workspaces populates editPreview, shifts workspaces, and hides floating dragGhost
                const logoIt = barEd.placedItems.find(it => it.section === "start" && it.id === "logo");
                const wsIt = barEd.placedItems.find(it => it.section === "start" && it.id === "workspaces");
                if (!logoIt || !wsIt) {
                    root.fails.push("missing logo or workspaces for live drag check");
                } else {
                    barEd.beginDrag("bar", "start", logoIt.configIndex, "logo", true, logoIt.pillX, logoIt.pillY, logoIt.pillW, logoIt.pillH, logoIt.x + logoIt.width * 0.5, logoIt.y + logoIt.height * 0.5, logoIt.width * 0.5, logoIt.height * 0.5);
                    barEd.updateDrag(wsIt.x + wsIt.width + 6, wsIt.y + wsIt.height * 0.5);
                    if (!bc.editPreview || !bc.editPreview.active)
                        root.fails.push("barContent.editPreview not active during drag");
                    // 6b. refreshLayout() mid-drag MUST NOT drop or corrupt active drag state
                    const revBefore = barEd.layoutRev;
                    barEd.refreshLayout();
                    if (!barEd.isDragging || !bc.editPreview || !bc.editPreview.active || barEd.layoutRev !== revBefore)
                        root.fails.push("refreshLayout() mutated or cleared active drag state");
                    const wsWrapper = bc.startSection.itemAt(wsIt.repeaterIndex);
                    if (!wsWrapper || wsWrapper.targetEditShiftAxis === 0)
                        root.fails.push("workspaces sibling did not shift during live logo drag");
                    if (root.hasVisibleText(barEd, "Logo"))
                        root.fails.push("floating dragGhost pill stayed visible while dragging bar item along bar");

                    // 7. Easy peel-off: just 34px below barPillBand detaches to Remove; moving within 10px re-attaches cleanly
                    const band = barEd.barPillBand;
                    barEd.updateDrag(wsIt.x + wsIt.width * 0.5, band.y + band.height + 34);
                    if (barEd.dropZone !== "remove" || !barEd.isRemovingOverTray)
                        root.fails.push("34px peel-off remove failed: zone=" + barEd.dropZone + " bandBottom=" + (band.y + band.height));
                    const logoWrapper = bc.startSection.itemAt(logoIt.repeaterIndex);
                    if (!logoWrapper || !logoWrapper.editHidden)
                        root.fails.push("dragged logo wrapper was not editHidden when removing off-bar");
                    barEd.updateDrag(wsIt.x + wsIt.width * 0.5, band.y + band.height + 10);
                    if (barEd.dropZone === "remove" || barEd.isRemovingOverTray)
                        root.fails.push("10px re-attach back to bar failed: zone=" + barEd.dropZone);

                    // Cancel restores cleanly
                    barEd.cancelDrag();
                    barEd.resetDragImmediate(true);
                    if (bc.editPreview !== null || barEd.isDragging)
                        root.fails.push("barContent.editPreview/isDragging not cleared after reset");
                    if (wsWrapper && wsWrapper.targetEditShiftAxis !== 0)
                        root.fails.push("sibling shift did not reset to 0 after cancel");

                    // 8. Dropping across zones never auto-injects spacers
                    const spBefore = root.totalSpacers();
                    barEd.beginDrag("bar", "start", logoIt.configIndex, "logo", true, logoIt.pillX, logoIt.pillY, logoIt.pillW, logoIt.pillH, logoIt.x + logoIt.width * 0.5, logoIt.y + logoIt.height * 0.5, logoIt.width * 0.5, logoIt.height * 0.5);
                    barEd.updateDrag(win.width * 0.25, wsIt.y + wsIt.height * 0.5);
                    barEd.commitDrag();
                    if (root.totalSpacers() !== spBefore)
                        root.fails.push("drag-and-drop unexpectedly injected spacer entries");
                    if (bc.editPreview !== null || barEd.isDragging)
                        root.fails.push("editPreview/isDragging not cleared after commitDrag");
                }
            } else if (root.step === 3) {
                barEd.refreshLayout();
                // 9. BarModuleInspector open + quick zone move + nudge
                const statusIt = barEd.placedItems.find(it => it.id === "statusIcons");
                if (!statusIt) {
                    root.fails.push("statusIcons missing for inspector check");
                } else {
                    barEd.openInspectorFor(statusIt);
                    if (!barEd.inspectorOpen)
                        root.fails.push("BarModuleInspector did not open");
                    if (!barEd.moveSelectedToSection("start"))
                        root.fails.push("moveSelectedToSection(start) failed");
                    if (root.idsOf("start").indexOf("statusIcons") === -1)
                        root.fails.push("statusIcons not moved into start");
                    if (!barEd.nudgeSelected(-1))
                        root.fails.push("nudgeSelected(-1) failed");
                    barEd.closeInspector();
                    if (barEd.inspectorOpen)
                        root.fails.push("BarModuleInspector did not close");
                }

                // 10. Reset button restores clean default layout with zero spacers
                tb.resetBarEntries();
                if (root.totalSpacers() !== 0)
                    root.fails.push("resetBarEntries left spacers behind");
                if (root.idsOf("start").join(",") !== "logo,workspaces")
                    root.fails.push("resetBarEntries unexpected start: " + root.idsOf("start").join(","));
                if (root.idsOf("end").indexOf("clock") !== -1)
                    root.fails.push("resetBarEntries duplicated clock alongside top-bar autoNotch clock");

                // 10b. Place [clock, notch, dock] in center to test zero-overlap editSlotRect
                const ctr = GlobalConfig.bar.entries.center;
                while (ctr.count > 0) ctr.remove(ctr.count - 1);
                ctr.insert({ id: "clock", enabled: true });
                ctr.insert({ id: "notch", enabled: true });
                ctr.insert({ id: "dock", enabled: true });
                GlobalConfig.save();
            } else if (root.step === 4) {
                barEd.refreshLayout();
                const clkIt = barEd.placedItems.find(it => it.section === "center" && it.id === "clock");
                const ntcIt = barEd.placedItems.find(it => it.section === "center" && it.id === "notch");
                const dckIt = barEd.placedItems.find(it => it.section === "center" && it.id === "dock");
                if (!clkIt || !ntcIt || !dckIt) {
                    root.fails.push("missing center items for slot overlap check (clk=" + !!clkIt + " ntc=" + !!ntcIt + " dck=" + !!dckIt + ")");
                } else {
                    const clkW = bc.centerSection.itemAt(clkIt.repeaterIndex);
                    const ntcW = bc.centerSection.itemAt(ntcIt.repeaterIndex);
                    // Drag dock into slot BEFORE clock (0), BETWEEN clock & notch (1), and verify zero overlap with shifted wrappers
                    barEd.beginDrag("bar", "center", dckIt.configIndex, "dock", true, dckIt.pillX, dckIt.pillY, dckIt.pillW, dckIt.pillH, dckIt.x + dckIt.width * 0.5, dckIt.y + dckIt.height * 0.5, dckIt.width * 0.5, dckIt.height * 0.5);
                    barEd.updateDrag(clkIt.x + 2, clkIt.y + clkIt.height * 0.5);
                    const slot0 = bc.editSlotRect;
                    if (!slot0.visible) {
                        root.fails.push("editSlotPill not visible while dragging dock in center");
                    } else {
                        const clkShift0 = bc.computeEditShiftAxis("center", clkIt.repeaterIndex, false);
                        const ntcShift0 = bc.computeEditShiftAxis("center", ntcIt.repeaterIndex, false);
                        const clkLeft0 = bc.centerSection.x + clkW.x + clkShift0;
                        const ntcLeft0 = bc.centerSection.x + ntcW.x + ntcShift0;
                        const s0Right = slot0.x + slot0.width;
                        if (s0Right > clkLeft0 + 1)
                            root.fails.push("slot0 overlapped shifted clock: slot0=[" + Math.round(slot0.x) + ".." + Math.round(s0Right) + "] clkLeft=" + Math.round(clkLeft0));
                        if (s0Right > ntcLeft0 + 1)
                            root.fails.push("slot0 overlapped shifted notch: slot0=[" + Math.round(slot0.x) + ".." + Math.round(s0Right) + "] ntcLeft=" + Math.round(ntcLeft0));
                    }
                    // Also check dragging dock BETWEEN clock and notch
                    barEd.updateDrag(ntcIt.x + 2, ntcIt.y + ntcIt.height * 0.5);
                    const slot1 = bc.editSlotRect;
                    if (slot1.visible) {
                        const clkShift1 = bc.computeEditShiftAxis("center", clkIt.repeaterIndex, false);
                        const ntcShift1 = bc.computeEditShiftAxis("center", ntcIt.repeaterIndex, false);
                        const clkRight1 = bc.centerSection.x + clkW.x + clkW.width + clkShift1;
                        const ntcLeft1 = bc.centerSection.x + ntcW.x + ntcShift1;
                        if (slot1.x < clkRight1 - 1 || (slot1.x + slot1.width) > ntcLeft1 + 1)
                            root.fails.push("slot1 overlapped clock or notch: slot1=[" + Math.round(slot1.x) + ".." + Math.round(slot1.x + slot1.width) + "] clkRight=" + Math.round(clkRight1) + " ntcLeft=" + Math.round(ntcLeft1));
                    }
                    barEd.resetDragImmediate(true);
                }
                tb.resetBarEntries();
                // 11. Sanity check drag across all 4 bar positions
                GlobalConfig.bar.position = "bottom";
            } else if (root.step === 5) {
                barEd.refreshLayout();
                if (barEd.isHorizontal !== true)
                    root.fails.push("bottom bar not horizontal");
                GlobalConfig.bar.position = "left";
            } else if (root.step === 6) {
                barEd.refreshLayout();
                if (barEd.isHorizontal !== false)
                    root.fails.push("left bar not vertical");
                GlobalConfig.bar.position = "right";
            } else if (root.step === 7) {
                barEd.refreshLayout();
                if (barEd.isHorizontal !== false)
                    root.fails.push("right bar not vertical");
                GlobalConfig.bar.position = "top";
            } else if (root.step === 9) {
                const sc = root.scr ? GlobalConfig.forScreen(root.scr.name) : null;
                if (sc) {
                    for (const sec of ["start", "center", "end"]) {
                        if (sc.bar.entries[sec].isOverride("values"))
                            root.fails.push("unwanted monitor override on bar.entries." + sec);
                    }
                }
                console.log("LIVE_SPRING_FAILS=" + root.fails.length);
                for (let i = 0; i < root.fails.length; i++)
                    console.log("LIVE_SPRING_FAIL: " + root.fails[i]);
                stop();
                Qt.callLater(() => Qt.quit());
            }
            root.step++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=30, seed_json=seed)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "live_spring_3zone_dnd_and_inspector")
    assert "LIVE_SPRING_FAILS=0" in out, out
    print("PASS: test_live_spring_3zone_dnd_and_inspector")


def test_dashboard_notch_opacity_and_bar_yield() -> None:
    """Verify Notch foreground opacity stays locked 1:1 to 1 - offsetScale when closing Dashboard (no blank pill flash), and colliding top-bar widgets morph out cleanly in both widgets and sections island modes while flanking items stay put."""
    seed = '{"appearance":{"islands":true,"islandMode":"widgets"},"bar":{"position":"top","entries":{"start":[{"id":"logo","enabled":true},{"id":"workspaces","enabled":true}],"center":[{"id":"clock","enabled":true},{"id":"notch","enabled":true},{"id":"dock","enabled":true}],"end":[{"id":"tray","enabled":true},{"id":"statusIcons","enabled":true},{"id":"power","enabled":true}]}},"notch":{"enabled":true,"placement":"auto","showClock":true,"showOnEmptyWorkspace":true,"showWithWindows":true}}\n'
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.drawers as Drawers

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []
    property bool samplingNotchClose: false
    property real maxNotchLag: 0
    property int closeSamples: 0

    Drawers.ContentWindow {
        id: win
        screen: root.scr
    }

    function findEntry(sec, compId) {
        if (!sec) return null;
        for (let i = 0; i < sec.count; i++) {
            const w = sec.itemAt(i);
            if (w && w.entryId === compId) return w;
        }
        return null;
    }

    Timer {
        interval: 16
        repeat: true
        running: root.samplingNotchClose
        onTriggered: {
            const n = win.interactionWrapper.panels.notch;
            const targetOp = Math.max(0, 1 - Math.min(1, n.offsetScale)) * n.editOpacity;
            const lag = Math.abs(n.opacity - targetOp);
            if (lag > root.maxNotchLag) root.maxNotchLag = lag;
            root.closeSamples++;
        }
    }

    property int step: 0

    Timer {
        interval: 420
        running: true
        repeat: true
        onTriggered: {
            const p = win.interactionWrapper.panels;
            const bc = win.bar.barContent;
            if (root.step === 0) {
                GlobalConfig.appearance.islands = true;
                GlobalConfig.appearance.islandMode = "widgets";
                GlobalConfig.bar.position = "top";
                GlobalConfig.notch.enabled = true;
                GlobalConfig.notch.showClock = true;
            } else if (root.step === 1) {
                if (p.notch.opacity < 0.95)
                    root.fails.push("initial notch opacity low: " + p.notch.opacity);
                win.screenState.dashboard = true;
            } else if (root.step === 3) {
                if (!win.dashboardInlineInTopBar)
                    root.fails.push("widgets: dashboardInlineInTopBar=false");
                if (!win.dashboardYielding)
                    root.fails.push("widgets: dashboardYielding=false");
                const clkW = root.findEntry(bc.centerSection, "clock");
                const dckW = root.findEntry(bc.centerSection, "dock");
                const logoW = root.findEntry(bc.startSection, "logo");
                const wsW = root.findEntry(bc.startSection, "workspaces");
                const stW = root.findEntry(bc.endSection, "statusIcons");
                const pwrW = root.findEntry(bc.endSection, "power");
                if (!clkW || !clkW.inDashboardPath || clkW.dashboardYieldProg < 0.95 || clkW.opacity > 0.05)
                    root.fails.push("widgets: clock did not morph out (inPath=" + (clkW?.inDashboardPath) + " prog=" + (clkW?.dashboardYieldProg) + " op=" + (clkW?.opacity) + ")");
                if (dckW && dckW.visible && dckW.width > 0 && (!dckW.inDashboardPath || dckW.dashboardYieldProg < 0.95))
                    root.fails.push("widgets: dock did not morph out (inPath=" + dckW.inDashboardPath + " prog=" + dckW.dashboardYieldProg + ")");
                for (const pair of [["logo", logoW], ["workspaces", wsW], ["statusIcons", stW], ["power", pwrW]]) {
                    const it = pair[1];
                    if (it && (it.inDashboardPath || it.dashboardYieldProg > 0.05 || it.opacity < 0.95))
                        root.fails.push("widgets: flanking " + pair[0] + " wrongly yielded (inPath=" + it.inDashboardPath + " prog=" + it.dashboardYieldProg + " op=" + it.opacity + ")");
                }

                // Close dashboard and sample Notch opacity 1:1 tracking
                root.maxNotchLag = 0;
                root.closeSamples = 0;
                root.samplingNotchClose = true;
                win.screenState.dashboard = false;
            } else if (root.step === 5) {
                root.samplingNotchClose = false;
                if (root.maxNotchLag > 0.02)
                    root.fails.push("notch opacity lagged behind 1-offsetScale on close: maxLag=" + root.maxNotchLag.toFixed(4));
                if (p.notch.opacity < 0.95)
                    root.fails.push("notch stayed dimmed/blank after dashboard close: opacity=" + p.notch.opacity);
                const clkW = root.findEntry(bc.centerSection, "clock");
                if (!clkW || clkW.dashboardYieldProg > 0.05 || clkW.opacity < 0.95)
                    root.fails.push("widgets: clock failed to morph back in (prog=" + (clkW?.dashboardYieldProg) + " op=" + (clkW?.opacity) + ")");

                // Repeat in sections mode
                GlobalConfig.appearance.islandMode = "sections";
            } else if (root.step === 6) {
                win.screenState.dashboard = true;
            } else if (root.step === 8) {
                const clkW = root.findEntry(bc.centerSection, "clock");
                if (!win.dashboardInlineInTopBar || !win.dashboardYielding)
                    root.fails.push("sections: dashboard inline/yielding false");
                if (!clkW || !clkW.inDashboardPath || clkW.dashboardYieldProg < 0.95)
                    root.fails.push("sections: clock did not morph out");
                win.screenState.dashboard = false;
            } else if (root.step === 10) {
                const clkW = root.findEntry(bc.centerSection, "clock");
                if (!clkW || clkW.dashboardYieldProg > 0.05 || clkW.opacity < 0.95)
                    root.fails.push("sections: clock failed to morph back in");
                console.log("DASH_YIELD_FAILS=" + root.fails.length + " NOTCH_MAX_LAG=" + root.maxNotchLag.toFixed(4) + " SAMPLES=" + root.closeSamples);
                for (let i = 0; i < root.fails.length; i++)
                    console.log("DASH_YIELD_FAIL: " + root.fails[i]);
                stop();
                Qt.callLater(() => Qt.quit());
            }
            root.step++;
        }
    }
}
"""
    rc, out = _run_isolated(qml, timeout=30, seed_json=seed)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "dashboard_notch_opacity_and_bar_yield")
    assert "DASH_YIELD_FAILS=0" in out, out
    print("PASS: test_dashboard_notch_opacity_and_bar_yield")


if __name__ == "__main__":
    test_studio_zero_outlines_audit()
    test_material_symbols_glyph_audit()
    test_nexus_modified_pages_audit()
    test_notch_bar_embedding_and_power_hub_anywhere()
    test_dashboard_notch_opacity_and_bar_yield()
    test_live_spring_3zone_dnd_and_inspector()
    test_live_desktop_edit_overlay_all_tabs()
    test_studio_top_bottom_dock_no_oval_regression()
    test_studio_animations_reliable_bottom_and_top()
    test_taskbar_unified_dnd_and_duplicate_guard()
    test_widgets_place_at_popovers_and_notch_clearance()
    test_popover_placement_exit_and_no_center_label()
    test_notch_entry_vertical_clipping_all_scales()
    test_drawers_12_combo_sidebar_and_side_panels_matrix()
    test_top_edge_hover_matrix()
    print("ALL TASKBAR/NOTCH STUDIO TESTS PASSED")
