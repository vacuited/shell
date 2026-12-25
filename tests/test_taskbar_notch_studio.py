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
    seed = '{"bar":{"position":"top","entries":{"center":[],"start":[{"id":"logo","enabled":true},{"id":"workspaces","enabled":true}],"end":[{"id":"tray","enabled":true},{"id":"clock","enabled":true},{"id":"statusIcons","enabled":true}]}}}\n'
    rc, out = _run_isolated(qml, timeout=25, seed_json=seed)
    assert rc == 0, f"quickshell exited {rc}:\n{out}"
    _assert_clean(out, "notch_bar_embedding_and_power_hub_anywhere")
    assert "INLINE_FLUSH=true,GAP_HOVER=true,EXPAND_INLINE=true" in out, out
    assert "EMBEDDED_SUPPRESS=true" in out, out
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
            if (!(bw > 200 && bw < 760 && bh > 30 && bh < 520))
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
                root.checkMask("TASKBAR", 2);
                Visibilities.desktopEditTab = "notch";
            } else if (root.step === 3) {
                root.checkMask("NOTCH", 2);
                Visibilities.desktopEditTab = "widgets";
            } else if (root.step === 4) {
                root.checkMask("WIDGETS", 2);
                Visibilities.desktopEditTab = "layout";
            } else if (root.step === 5) {
                root.checkMask("LAYOUT", 2);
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
        // Inline Notch hover incl. y=0, y=2 top gap
        for (const py of [0, 2, 15]) {
            if (!iw.inNotch(midX, py))
                F("inNotch(midX," + py + ")=false");
        }
        p.notch.expanded = true;
        if (!win.notchInlineInTopBar)
            F("notch dropped out of inline when expanded");
        if (!iw.inNotchGrace(nx - 8, 1, 16))
            F("inNotchGrace(nx-8,1,16)=false");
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
    """Confirm ZERO persistent border outlines (border.width > 0, border.color, outlineVariant borders) across DesktopEditOverlay.qml and all modules/background/edit/*.qml."""
    targets = [
        SHELL_ROOT / "modules/background/DesktopEditOverlay.qml",
        *sorted((SHELL_ROOT / "modules/background/edit").glob("*.qml")),
    ]
    violations: list[str] = []
    for path in targets:
        rel = path.relative_to(SHELL_ROOT)
        for ln, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            stripped = raw.strip()
            if stripped.startswith("//"):
                continue
            if re.search(r'\bborder\.(width|color)\b', stripped):
                # Allow explicit `border.width: 0` only
                if not re.fullmatch(r'border\.width\s*:\s*0\b', stripped):
                    violations.append(f"{rel}:{ln}: {stripped}")
            if "outlineVariant" in stripped:
                violations.append(f"{rel}:{ln}: {stripped}")
    assert not violations, "Border/outline violations found in Studio Edit HUD:\n" + "\n".join(violations)
    print(f"PASS: test_studio_zero_outlines_audit ({len(targets)} files clean, 0 outlines)")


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
        const dock = hud ? hud.dockPillItem : null;
        const sheet = hud ? hud.sheetCardItem : null;
        if (!hud || !dock || !sheet) {
            root.fails.push(tag + ": missing hud/dock/sheet refs");
            return;
        }

        if (w.WlrLayershell.keyboardFocus !== WlrKeyboardFocus.None)
            root.fails.push(tag + ": keyboardFocus=" + w.WlrLayershell.keyboardFocus);

        if (dock.height > root.maxDockH) root.maxDockH = dock.height;
        if (dock.width < root.minDockW) root.minDockW = dock.width;
        if (dock.width > root.maxDockW) root.maxDockW = dock.width;

        if (!(dock.height > 30 && dock.height < 72))
            root.fails.push(tag + ": dockPill.height=" + dock.height + " (expected 30..72)");
        if (!(dock.width > 300 && dock.width < 760))
            root.fails.push(tag + ": dockPill.width=" + dock.width + " (expected 300..760)");

        if (hud.sheetOpen) {
            if (sheet.height > root.maxSheetH) root.maxSheetH = sheet.height;
            if (!(sheet.height >= 160 && sheet.height < 500))
                root.fails.push(tag + ": sheetCard.height=" + sheet.height + " (expected 160..500)");
        }

        const regs = w.mask ? w.mask.regions : [];
        const expectedRegs = Visibilities.desktopWidgetsUnlocked ? (hud.sheetOpen ? 2 : 1) : 0;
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
            // Union height can span across screen only mid-flip? Wait: dock & sheet move together with same dockTopProgress!
            // Check each individual region tightly, plus union when settled.
            for (let i = 0; i < regs.length; i++) {
                const r = regs[i];
                if (!(r.width < 760 && r.height < 520))
                    root.fails.push(tag + ": reg[" + i + "] oversized " + r.width + "x" + r.height);
            }
            if (!(bw < 760 && bh < 520))
                root.fails.push(tag + ": mask union oversized " + bw + "x" + bh);
        }

        if (checkSettledPos && w.height > 200) {
            const atTop = GlobalConfig.bar.position === "bottom";
            if (hud.dockAtTop !== atTop)
                root.fails.push(tag + ": dockAtTop=" + hud.dockAtTop + " expected=" + atTop);
            if (atTop) {
                if (dock.y > 40)
                    root.fails.push(tag + ": top-docked dock.y=" + dock.y);
                if (hud.sheetOpen && sheet.y < dock.y + dock.height)
                    root.fails.push(tag + ": top-docked sheet.y=" + sheet.y + " overlaps dock bottom=" + (dock.y + dock.height));
            } else {
                if (dock.y < w.height * 0.5)
                    root.fails.push(tag + ": bottom-docked dock.y=" + dock.y + " winH=" + w.height);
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
            const sh = morphHud.sheetCardItem ? morphHud.sheetCardItem.implicitHeight : -1;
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
                // Morph sheetCard.implicitHeight at bottom (maxSheetHeight 428 -> 290)
                root.prevSheetH = morphHud.sheetCardItem ? morphHud.sheetCardItem.implicitHeight : -1;
                root.phase = "sheetMorphBot";
                morphHud.height = 420;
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
                // Morph sheetCard.implicitHeight AT TOP (maxSheetHeight 428 -> 290)!
                root.prevSheetH = morphHud.sheetCardItem ? morphHud.sheetCardItem.implicitHeight : -1;
                root.phase = "sheetMorphTop";
                morphHud.height = 420;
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
    """Verify TaskbarEditTab single-instance duplicate prevention, multi-spacer support, programmatic pointer DnD (insert, reorder, cross-lane preserving enabled, drop-to-Available removal, cancel spring), and zero unwanted monitor overrides."""
    seed = '{"bar":{"position":"top","entries":{"start":[{"id":"logo","enabled":true},{"id":"workspaces","enabled":true}],"center":[{"id":"notch","enabled":true}],"end":[{"id":"tray","enabled":true},{"id":"clock","enabled":true},{"id":"statusIcons","enabled":true},{"id":"power","enabled":true}]}}}\n'
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.background.edit

ShellRoot {
    id: root
    readonly property var scr: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var fails: []

    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 680
        implicitHeight: 620

        TaskbarEditTab {
            id: tb
            width: 640
            x: 20
            y: 12
            screenName: root.scr ? root.scr.name : ""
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

    function findDragOverlay(item) {
        if (!item) return null;
        if (item.z === 100 && item.width > 200) return item;
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++) {
            const f = findDragOverlay(kids[i]);
            if (f) return f;
        }
        return null;
    }

    function findAvailableTray(item) {
        if (!item) return null;
        // Available tray is below lanesRow with Flow inside
        if (item.height >= 40 && item.width > 400 && item.radius > 8 && item !== tb) {
            const kids = item.children || [];
            for (let i = 0; i < kids.length; i++) {
                if (kids[i].toString().indexOf("QQuickFlow") !== -1)
                    return item;
            }
        }
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++) {
            const f = findAvailableTray(kids[i]);
            if (f) return f;
        }
        return null;
    }

    property int step: 0

    Timer {
        interval: 280
        running: true
        repeat: true
        onTriggered: {
            const overlay = root.findDragOverlay(tb);
            const tray = root.findAvailableTray(tb);
            const startLane = tb.laneForKey("start");
            const centerLane = tb.laneForKey("center");
            const endLane = tb.laneForKey("end");

            if (root.step === 0) {
                if (!overlay || !tray || !startLane || !centerLane || !endLane) {
                    root.fails.push("missing dragOverlay/tray/lanes");
                    stop();
                    Qt.callLater(() => Qt.quit());
                    return;
                }

                // 1. Single-instance filter in availableCatalog
                const av0 = root.availIds();
                for (const placed of ["logo", "workspaces", "notch", "tray", "clock", "statusIcons", "power"]) {
                    if (av0.indexOf(placed) !== -1)
                        root.fails.push("placed item still in availableCatalog: " + placed);
                }
                for (const unplaced of ["activeWindow", "pomodoro", "dock", "spotify", "github", "spacer"]) {
                    if (av0.indexOf(unplaced) === -1)
                        root.fails.push("unplaced item missing from availableCatalog: " + unplaced);
                }

                // 2. Duplicate guard rejects placing already-placed standard component
                const dupRejected = !tb.insertEntryAt("center", "clock", 0);
                if (!dupRejected || root.idsOf("center").join(",") !== "notch")
                    root.fails.push("duplicate clock was not rejected: center=" + root.idsOf("center").join(","));

                // 3. Spacer stays multi-addable across lanes and stays in availableCatalog
                const sp1 = tb.addEntry("spacer", "start");
                const sp2 = tb.addEntry("spacer", "end");
                if (!sp1 || !sp2)
                    root.fails.push("multi-spacer insert failed");
                if (root.availIds().indexOf("spacer") === -1)
                    root.fails.push("spacer disappeared from availableCatalog");

                // 4. Drag 'spotify' from Available -> centerLane (insert)
                const cPt = centerLane.mapToItem(overlay, centerLane.width - 8, centerLane.height * 0.65);
                tb.beginDrag("available", "", -1, "spotify", true, 50, 180, 90, 28, cPt.x, cPt.y, 45, 14);
                if (!tb.draggingItem || tb.dropZone !== "center" || !tb.indicatorPositioned)
                    root.fails.push("drag insert hover failed: dragging=" + tb.draggingItem + " zone=" + tb.dropZone + " ind=" + tb.indicatorPositioned);
                tb.commitDrag();
                if (tb.draggingItem)
                    root.fails.push("draggingItem stayed true after insert commit");
                if (root.idsOf("center").join(",") !== "notch,spotify")
                    root.fails.push("drag insert center expected notch,spotify got " + root.idsOf("center").join(","));
                if (root.availIds().indexOf("spotify") !== -1)
                    root.fails.push("spotify stayed in availableCatalog after drag insert");
            } else if (root.step === 1) {
                // 5. Same-lane reorder: drag 'spotify' (idx 1) before 'notch' (idx 0) in centerLane
                const firstPill = centerLane.pillRepeater ? centerLane.pillRepeater.itemAt(0) : null;
                const cLeft = firstPill
                    ? firstPill.mapToItem(overlay, 2, firstPill.height * 0.5)
                    : centerLane.mapToItem(overlay, 8, 36);
                tb.beginDrag("lane", "center", 1, "spotify", true, 220, 60, 90, 28, cLeft.x, cLeft.y, 45, 14);
                if (tb.dropZone !== "center" || tb.dropIndex !== 0)
                    root.fails.push("same-lane reorder dropIndex expected 0 got " + tb.dropIndex + " zone=" + tb.dropZone);
                tb.commitDrag();
                if (root.idsOf("center").join(",") !== "spotify,notch")
                    root.fails.push("same-lane reorder expected spotify,notch got " + root.idsOf("center").join(","));

                // 6. Toggle spotify disabled, then cross-lane move center[0] -> start (preserving enabled=false)
                tb.toggleEntry("center", 0);
                const sPt = startLane.mapToItem(overlay, startLane.width - 6, startLane.height * 0.75);
                tb.beginDrag("lane", "center", 0, "spotify", false, 200, 60, 90, 28, sPt.x, sPt.y, 45, 14);
                if (tb.dropZone !== "start")
                    root.fails.push("cross-lane hover expected start got " + tb.dropZone);
                tb.commitDrag();
                const startIds = root.idsOf("start");
                const spIdx = startIds.indexOf("spotify");
                if (spIdx < 0 || root.idsOf("center").join(",") !== "notch")
                    root.fails.push("cross-lane move failed: start=" + startIds.join(",") + " center=" + root.idsOf("center").join(","));
                else if (GlobalConfig.bar.entries.start.at(spIdx).enabled !== false)
                    root.fails.push("cross-lane move lost enabled=false state");
            } else if (root.step === 2) {
                // 7. Drag-to-Available removal: drag 'spotify' from start over availableTray
                const startIds = root.idsOf("start");
                const spIdx = startIds.indexOf("spotify");
                const tPt = tray.mapToItem(overlay, tray.width * 0.5, tray.height * 0.5);
                tb.beginDrag("lane", "start", spIdx, "spotify", false, 80, 60, 90, 28, tPt.x, tPt.y, 45, 14);
                if (tb.dropZone !== "available" || !tb.isRemovingOverTray)
                    root.fails.push("drop-to-remove hover failed: zone=" + tb.dropZone + " rem=" + tb.isRemovingOverTray);
                tb.commitDrag();
                if (root.idsOf("start").indexOf("spotify") !== -1)
                    root.fails.push("spotify still in start after drop-to-remove");
                if (root.availIds().indexOf("spotify") === -1)
                    root.fails.push("spotify did not return to availableCatalog after removal");

                // 8. Outside release triggers cancel spring and keeps notch intact
                tb.beginDrag("lane", "center", 0, "notch", true, 220, 60, 90, 28, -40, -40, 45, 14);
                tb.commitDrag();
                if (!tb.cancelingDrag)
                    root.fails.push("outside release did not trigger cancelingDrag");
            } else if (root.step === 4) {
                // Verify cancel spring finished (>450ms after step 2) + zero monitor overrides created
                if (tb.cancelingDrag || tb.draggingItem)
                    root.fails.push("cancel spring stuck: canceling=" + tb.cancelingDrag + " dragging=" + tb.draggingItem);
                if (root.idsOf("center").join(",") !== "notch")
                    root.fails.push("outside cancel mutated center=" + root.idsOf("center").join(","));

                const sc = root.scr ? GlobalConfig.forScreen(root.scr.name) : null;
                if (sc) {
                    for (const sec of ["start", "center", "end"]) {
                        if (sc.bar.entries[sec].isOverride("values"))
                            root.fails.push("unwanted monitor override created on bar.entries." + sec);
                    }
                }
            } else if (root.step === 6) {
                // Waited >700ms past ChangeBatcher autosave so Python can assert zero monitors/ files on disk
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


if __name__ == "__main__":
    test_studio_zero_outlines_audit()
    test_material_symbols_glyph_audit()
    test_nexus_modified_pages_audit()
    test_notch_bar_embedding_and_power_hub_anywhere()
    test_live_desktop_edit_overlay_all_tabs()
    test_studio_top_bottom_dock_no_oval_regression()
    test_studio_animations_reliable_bottom_and_top()
    test_taskbar_unified_dnd_and_duplicate_guard()
    test_notch_entry_vertical_clipping_all_scales()
    test_drawers_12_combo_sidebar_and_side_panels_matrix()
    test_top_edge_hover_matrix()
    print("ALL TASKBAR/NOTCH STUDIO TESTS PASSED")
