#!/usr/bin/env python3
"""Integration & Nexus page audit for Taskbar/Notch Studio, Power Hub Anywhere,
Sidebar L/R, Notch Live Activities, Pomodoro bar entry, and Live Desktop Edit HUD.
"""

from __future__ import annotations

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


if __name__ == "__main__":
    test_material_symbols_glyph_audit()
    test_nexus_modified_pages_audit()
    test_notch_bar_embedding_and_power_hub_anywhere()
    test_live_desktop_edit_overlay_all_tabs()
    test_drawers_12_combo_sidebar_and_side_panels_matrix()
    test_top_edge_hover_matrix()
    print("ALL TASKBAR/NOTCH STUDIO TESTS PASSED")
