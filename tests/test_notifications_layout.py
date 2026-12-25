"""Regression tests for notification popup geometry, padding, avatar scaling, and notch clock options."""
from __future__ import annotations

import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from qs_harness import run_qml

BAD_PATTERNS = (
    "ERROR:",
    "Failed to load configuration",
    "TypeError:",
    "ReferenceError:",
    "Invalid property assignment",
    "Cannot assign",
    "Property value set multiple times",
    "Binding loop detected",
    "is not a type",
    "Unable to assign [undefined]",
    "WARN scene:",
)


def _assert_no_bad_logs(out: str, label: str) -> None:
    bad = [line for line in out.splitlines() if any(p in line for p in BAD_PATTERNS)]
    assert not bad, f"[{label}] unexpected QML errors/warnings:\n" + "\n".join(bad) + f"\n\nFull output:\n{out}"


def _run_isolated(qml: str, cfg: dict, timeout: int = 15) -> tuple[int, str]:
    tmp_cfg = Path(tempfile.mkdtemp(prefix="vacuited-cfg-"))
    tmp_cache = Path(tempfile.mkdtemp(prefix="vacuited-cache-"))
    tmp_state = Path(tempfile.mkdtemp(prefix="vacuited-state-"))
    try:
        (tmp_cfg / "caelestia").mkdir(parents=True, exist_ok=True)
        (tmp_cfg / "caelestia" / "shell.json").write_text(json.dumps(cfg), encoding="utf-8")
        return run_qml(
            qml,
            timeout=timeout,
            extra_env={
                "XDG_CONFIG_HOME": str(tmp_cfg),
                "XDG_CACHE_HOME": str(tmp_cache),
                "XDG_STATE_HOME": str(tmp_state),
            },
        )
    finally:
        shutil.rmtree(tmp_cfg, ignore_errors=True)
        shutil.rmtree(tmp_cache, ignore_errors=True)
        shutil.rmtree(tmp_state, ignore_errors=True)


def test_islands_notification_geometry_and_scaled_avatar() -> None:
    cfg = {
        "appearance": {"islands": True, "scale": 0.75, "islandGap": 8},
        "border": {"thickness": 10},
        "bar": {"position": "top"},
    }
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Blobs
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.notifications as Notifications
import qs.components.widgets.notifs

ShellRoot {
    FloatingWindow {
        id: win
        implicitWidth: 600
        implicitHeight: 300
        visible: true

        Item {
            id: rootItem
            Config.screen: win.screen.name
            anchors.fill: parent

            BlobGroup { id: bg; color: "black"; smoothing: 1.5 }
            BlobRect {
                id: notifsBg
                Config.screen: win.screen.name
                group: bg
                x: notifs.x + panels.anchors.leftMargin
                y: notifs.y + panels.anchors.topMargin
                implicitWidth: notifs.width
                implicitHeight: notifs.height
                radius: Tokens.rounding.extraLarge
            }

            Item {
                id: panels
                Config.screen: win.screen.name
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                anchors.topMargin: 51
                anchors.bottomMargin: 8

                Item {
                    id: fakeSidebar
                    visible: false
                    width: 480
                    implicitWidth: 480
                    height: 200
                }

                Notifications.Wrapper {
                    id: notifs
                    anchors.top: parent.top
                    anchors.right: parent.right
                    screenState: ScreenState {}
                    fullscreen: false
                    sidebarPanel: fakeSidebar
                    osdPanel: fakeSidebar
                    sessionPanel: fakeSidebar
                    utilitiesPanel: fakeSidebar
                }
            }

            NotifAvatar {
                id: avatarProbe
                owner: avatarProbe
                image: ""
                icon: ""
                urgency: 1
                summary: "Test"
                lowFillColour: "gray"
                function isSameImage(s) { return false; }
                function isSameAppIcon(s) { return false; }
            }

            Timer {
                interval: 250
                running: true
                onTriggered: {
                    Notifs.addCustomNotification("Screenshot taken", "Copied to clipboard", "", [], false);
                    checkTimer.start();
                }
            }

            Timer {
                id: checkTimer
                interval: 1400
                running: false
                onTriggered: {
                    const content = notifs.children[0];
                    const clip = content.children[0];
                    const view = clip.children[0];
                    const list = view.contentItem.children[0];
                    const del = list.itemAtIndex(0);
                    const ic = del.children[0];
                    const ci = ic.children[0];
                    const area = ci.children[0];
                    const card = area.children[0];
                    const cardG = card.mapToItem(rootItem, 0, 0);
                    const pad = content.padding;
                    console.log("ISLANDS_CONTENT_Y=" + content.y + " H_MATCH=" + (content.height === notifs.height));
                    console.log("ISLANDS_CLIP_DEBUG x=" + clip.x + " y=" + clip.y + " w=" + clip.width + " h=" + clip.height + " notifsW=" + notifs.width + " notifsH=" + notifs.height + " layoutH=" + list.layoutHeight + " areaX=" + area.x + " pad=" + pad);
                    console.log("ISLANDS_CLIP_SYMM=" + (clip.x === pad && clip.y === pad && clip.width === notifs.width - pad * 2 && Math.abs(clip.height - list.layoutHeight) < 0.01));
                    console.log("ISLANDS_CARD_LEFT=" + (cardG.x - notifsBg.x) + " RIGHT=" + ((notifsBg.x + notifsBg.width) - (cardG.x + card.width)) + " TOP=" + (cardG.y - notifsBg.y) + " BOT=" + ((notifsBg.y + notifsBg.height) - (cardG.y + card.height)) + " PAD=" + pad);
                    console.log("ISLANDS_NO_SIDEBAR_BLEED=" + (notifs.width === Tokens.sizes.notifs.width && notifs.width < fakeSidebar.width));
                    console.log("ISLANDS_AVATAR_SIZE=" + avatarProbe.implicitWidth + " EXPECTED=" + Tokens.sizes.notifs.image);
                    Qt.quit();
                }
            }
        }
    }
}
"""
    rc, out = _run_isolated(qml, cfg)
    assert rc == 0, f"Islands probe failed (rc={rc}):\n{out}"
    _assert_no_bad_logs(out, "islands_notification_geometry")
    assert "ISLANDS_CONTENT_Y=0 H_MATCH=true" in out, out
    assert "ISLANDS_CLIP_SYMM=true" in out, out
    assert "ISLANDS_NO_SIDEBAR_BLEED=true" in out, out
    assert "ISLANDS_AVATAR_SIZE=32 EXPECTED=32" in out, out
    # Extract pad check
    for line in out.splitlines():
        if "ISLANDS_CARD_LEFT=" in line:
            parts = dict(p.split("=") for p in line.split("ISLANDS_CARD_")[1].split())
            pad = float(parts["PAD"])
            assert float(parts["LEFT"]) == pad, out
            assert float(parts["RIGHT"]) == pad, out
            assert float(parts["TOP"]) == pad, out
            assert float(parts["BOT"]) == pad, out
            break
    else:
        raise AssertionError(f"Missing ISLANDS_CARD_LEFT line:\n{out}")


def test_non_islands_notification_margins_all_bar_positions() -> None:
    for pos in ("left", "right", "top", "bottom"):
        cfg = {
            "appearance": {"islands": False, "scale": 1.0},
            "border": {"thickness": 10},
            "bar": {"position": pos},
        }
        qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.notifications as Notifications

ShellRoot {
    FloatingWindow {
        id: win
        implicitWidth: 600
        implicitHeight: 300
        visible: true

        Item {
            id: rootItem
            Config.screen: win.screen.name
            anchors.fill: parent

            Item {
                id: fakeSidebar
                visible: false
                width: 430
                height: 200
            }

            Notifications.Wrapper {
                id: notifs
                anchors.top: parent.top
                anchors.right: parent.right
                screenState: ScreenState {}
                fullscreen: false
                sidebarPanel: fakeSidebar
                osdPanel: fakeSidebar
                sessionPanel: fakeSidebar
                utilitiesPanel: fakeSidebar
            }

            Timer {
                interval: 200
                running: true
                onTriggered: {
                    Notifs.addCustomNotification("Test", "Body", "", [], false);
                    checkTimer.start();
                }
            }

            Timer {
                id: checkTimer
                interval: 1400
                running: false
                onTriggered: {
                    const content = notifs.children[0];
                    const clip = content.children[0];
                    const view = clip.children[0];
                    const list = view.contentItem.children[0];
                    const p = content.padding;
                    const cp = content.clampedPadding;
                    const leftM = clip.anchors.leftMargin;
                    const rightM = clip.anchors.rightMargin;
                    const topM = clip.anchors.topMargin;
                    const botM = clip.anchors.bottomMargin;
                    console.log("POS=" + Config.bar.position
                        + " CONTENT_Y=" + content.y
                        + " H_MATCH=" + (content.height === notifs.height)
                        + " CLIP_H=" + clip.height + " LAYOUT_H=" + list.layoutHeight
                        + " CLIP_H_MATCH=" + (Math.abs(clip.height - list.layoutHeight) < 0.5)
                        + " MARGINS=" + leftM + "," + rightM + "," + topM + "," + botM
                        + " P=" + p + " CP=" + cp);
                    Qt.quit();
                }
            }
        }
    }
}
"""
        rc, out = _run_isolated(qml, cfg)
        assert rc == 0, f"Non-islands probe failed for pos={pos} (rc={rc}):\n{out}"
        _assert_no_bad_logs(out, f"non_islands_{pos}")
        assert "CONTENT_Y=0 H_MATCH=true" in out and "CLIP_H_MATCH=true" in out, out
        if pos == "right":
            expected = "MARGINS=6,16,6,16 P=16 CP=6"
        elif pos == "bottom":
            expected = "MARGINS=16,6,16,6 P=16 CP=6"
        else:
            expected = "MARGINS=16,6,6,16 P=16 CP=6"
        assert expected in out, f"Expected {expected} for pos={pos}, got:\n{out}"


def test_notch_clock_and_nexus_page() -> None:
    cfg = {
        "appearance": {"islands": True, "scale": 1.0},
        "notch": {"showClock": True},
    }
    qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.notch
import qs.modules.nexus
import qs.modules.nexus.pages

ShellRoot {
    FloatingWindow {
        id: win
        implicitWidth: 960
        implicitHeight: 680
        visible: true

        Item {
            id: rootItem
            Config.screen: win.screen.name
            anchors.fill: parent

            Pill {
                id: pill
                showClock: true
                showMedia: false
                showFocus: false
                compact: false
            }

            property int step: 0
            property real hStackedDate: 0
            property real hStackedNoDate: 0
            property real wInlineDate: 0
            property real wStackedDate: 0
            property real wNoDate: 0

            Timer {
                interval: 250
                repeat: true
                running: true
                onTriggered: {
                    rootItem.step++;
                    if (rootItem.step === 1) {
                        rootItem.hStackedDate = pill.naturalCollapsedHeight;
                        rootItem.wStackedDate = pill.baseWidth;
                        pill.showDateOverride = undefined;
                        console.log("NOTCH_DEFAULTS showDate=" + pill.clockShowDate + " showSec=" + pill.clockShowSeconds + " layout=" + pill.clockLayoutMode + " fmt=" + pill.clockDateFormat);
                        console.log("NOTCH_STACKED_SHOW_DATE_LINE=" + pill.showDateLine + " H=" + pill.naturalCollapsedHeight + " W=" + pill.baseWidth);
                        Qt.quit();
                    }
                }
            }
        }
    }
}
"""
    # Avoid writing nonexistent property showDateOverride; keep clean
    qml = qml.replace("                        pill.showDateOverride = undefined;\n", "")
    rc, out = _run_isolated(qml, cfg)
    assert rc == 0, f"Notch pill probe failed (rc={rc}):\n{out}"
    _assert_no_bad_logs(out, "notch_clock_pill")
    assert "NOTCH_DEFAULTS showDate=true showSec=false layout=stacked fmt=ddd d MMM" in out, out
    assert "NOTCH_STACKED_SHOW_DATE_LINE=true" in out, out

    # Instantiate NotchPanel.qml directly inside FloatingWindow to audit warnings & geometry
    audit_qml = r"""
import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.nexus
import qs.modules.nexus.pages.panels

ShellRoot {
    FloatingWindow {
        id: win
        implicitWidth: 1000
        implicitHeight: 720
        visible: true

        NotchPanel {
            id: page
            Config.screen: win.screen.name
            anchors.fill: parent
            nState: NexusState {}
        }

        Timer {
            interval: 400
            running: true
            onTriggered: {
                console.log("NOTCH_PAGE_SIZE=" + page.width + "x" + page.height);
                Qt.quit();
            }
        }
    }
}
"""
    rc2, out2 = _run_isolated(audit_qml, cfg)
    assert rc2 == 0, f"NotchPanel audit failed (rc={rc2}):\n{out2}"
    _assert_no_bad_logs(out2, "notch_panel_audit")
    assert "NOTCH_PAGE_SIZE=1000x720" in out2, out2


def test_notifications_multi_scale_and_bar_position_alignment() -> None:
    """Guard against Content.width latching across bar.position toggles and live UI Scale sweeps."""
    # 1. Full ContentWindow Islands ("widgets") + sidebar left/right + bar top->right->top trigger
    #    followed by live scale sweep (0.85 -> 0.75 -> 1.00 -> 1.15 -> 1.25 -> 0.75) testing BOTH
    #    already-visible notifications resized in place AND brand-new notifications arriving post-scale.
    for sidebar_pos in ("left", "right"):
        cfg = {
            "appearance": {"islands": True, "islandMode": "widgets", "scale": 0.85, "islandGap": 8},
            "border": {"thickness": 10},
            "bar": {"position": "top"},
            "sidebar": {"position": sidebar_pos},
        }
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

    function findNotifsBg(n) {
        const kids = win.panelBlobs.children;
        for (let i = 0; i < kids.length; i++) {
            if (kids[i] && kids[i].panel === n)
                return kids[i];
        }
        return null;
    }

    function check(tag) {
        const panels = win.interactionWrapper.panels;
        const n = panels.notifications;
        const bg = findNotifsBg(n);
        const c = n.children[0];
        const clip = c.children[0];
        const view = clip.children[0];
        const list = view.contentItem.children[0];
        const del = list.itemAtIndex(0);
        const tw = c.Tokens.sizes.notifs.width;
        const pad = c.padding;
        if (!del || !bg) {
            console.log("FAIL " + tag + " missing del=" + !!del + " bg=" + !!bg);
            return;
        }
        const cr = del.children[0];
        const ci = cr.children[0];
        const area = ci.children[0];
        const card = area.children[0];
        const row = card.children[0];
        const col = row.children[1];
        const header = col.children[0];
        const timeTxt = header.children[1];
        const pillBtn = header.children[2];

        const bgTL = bg.mapToItem(win.contentItem, 0, 0);
        const cardTL = card.mapToItem(win.contentItem, 0, 0);
        const timeBR = timeTxt.mapToItem(win.contentItem, timeTxt.width, timeTxt.height);
        const pillBR = pillBtn.mapToItem(win.contentItem, pillBtn.width, pillBtn.height);

        const leftPad = cardTL.x - bgTL.x;
        const rightPad = (bgTL.x + bg.width) - (cardTL.x + card.width);
        const bgRight = bgTL.x + bg.width;
        const cardRight = cardTL.x + card.width;
        const ok = Math.abs(n.width - tw) < 0.5
            && Math.abs(c.width - tw) < 0.5
            && Math.abs(c.implicitWidth - tw) < 0.5
            && Math.abs(c.x) < 0.5
            && Math.abs(leftPad - pad) < 0.5
            && Math.abs(rightPad - pad) < 0.5
            && cardRight <= bgRight - pad + 0.5
            && timeBR.x <= cardRight + 0.5
            && pillBR.x <= cardRight + 0.5
            && pillBR.x <= bgRight - pad + 0.5
            && Math.abs(area.x) < 0.5;
        console.log((ok ? "PASS " : "FAIL ") + tag
            + " scale=" + GlobalConfig.appearance.scale
            + " pos=" + Config.bar.position
            + " tw=" + tw + " nw=" + n.width + " cw=" + c.width + " cx=" + c.x
            + " L=" + leftPad.toFixed(1) + " R=" + rightPad.toFixed(1) + " pad=" + pad
            + " pillR=" + pillBR.x.toFixed(1) + " cardR=" + cardRight.toFixed(1) + " bgR=" + bgRight.toFixed(1));
    }

    property int step: 0
    Timer {
        interval: 450
        repeat: true
        running: true
        onTriggered: {
            root.step++;
            if (root.step === 1) {
                // Trigger the historic double-anchor latch path: top -> right -> top at 0.85x
                GlobalConfig.bar.position = "right";
            } else if (root.step === 2) {
                GlobalConfig.bar.position = "top";
            } else if (root.step === 3) {
                Notifs.addCustomNotification("Screenshot taken", "Copied to clipboard", "", [], false);
            } else if (root.step === 5) {
                root.check("LIVE_TOP_085");
                GlobalConfig.appearance.scale = 0.75;
            } else if (root.step === 6) {
                root.check("LIVE_TOP_075");
                GlobalConfig.appearance.scale = 1.00;
            } else if (root.step === 7) {
                root.check("LIVE_TOP_100");
                GlobalConfig.appearance.scale = 1.15;
            } else if (root.step === 8) {
                root.check("LIVE_TOP_115");
                GlobalConfig.appearance.scale = 1.25;
            } else if (root.step === 9) {
                root.check("LIVE_TOP_125");
                GlobalConfig.appearance.scale = 0.75;
            } else if (root.step === 10) {
                root.check("LIVE_TOP_BACK_075");
                // Dismiss and fire a brand-new notification after scale change (1.15x)
                Notifs.store.closePopups();
                GlobalConfig.appearance.scale = 1.15;
            } else if (root.step === 12) {
                Notifs.addCustomNotification("Screenshot taken", "Copied to clipboard", "", [], false);
            } else if (root.step === 14) {
                root.check("FRESH_TOP_115");
                // Also test Islands with bar on right (left-anchored notifications) at 0.75x and 1.25x
                GlobalConfig.bar.position = "right";
                GlobalConfig.appearance.scale = 0.75;
            } else if (root.step === 15) {
                root.check("LIVE_RIGHT_075");
                GlobalConfig.appearance.scale = 1.25;
            } else if (root.step === 16) {
                root.check("LIVE_RIGHT_125");
                stop();
                Qt.quit();
            }
        }
    }
}
"""
        rc, out = _run_isolated(qml, cfg, timeout=25)
        assert rc == 0, f"Islands multi-scale probe failed (sidebar={sidebar_pos}, rc={rc}):\n{out}"
        _assert_no_bad_logs(out, f"islands_multi_scale_sidebar_{sidebar_pos}")
        expected_tags = (
            "LIVE_TOP_085",
            "LIVE_TOP_075",
            "LIVE_TOP_100",
            "LIVE_TOP_115",
            "LIVE_TOP_125",
            "LIVE_TOP_BACK_075",
            "FRESH_TOP_115",
            "LIVE_RIGHT_075",
            "LIVE_RIGHT_125",
        )
        for tag in expected_tags:
            assert f"PASS {tag} " in out, f"Missing PASS for {tag} (sidebar={sidebar_pos}):\n{out}"
        assert "FAIL " not in out, f"Alignment failure (sidebar={sidebar_pos}):\n{out}"

    # 2. Classic mode across all 4 bar positions (top, left, right, bottom) + scale sweep (0.85 -> 0.75 -> 1.15 -> 1.25)
    #    including top->right->top anchor toggle before sweeping scale.
    classic_cfg = {
        "appearance": {"islands": False, "scale": 0.85},
        "border": {"thickness": 10},
        "bar": {"position": "top"},
        "sidebar": {"position": "left"},
    }
    classic_qml = r"""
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

    function findNotifsBg(n) {
        const kids = win.panelBlobs.children;
        for (let i = 0; i < kids.length; i++) {
            if (kids[i] && kids[i].panel === n)
                return kids[i];
        }
        return null;
    }

    function check(tag) {
        const panels = win.interactionWrapper.panels;
        const n = panels.notifications;
        const bg = findNotifsBg(n);
        const c = n.children[0];
        const clip = c.children[0];
        const view = clip.children[0];
        const list = view.contentItem.children[0];
        const del = list.itemAtIndex(0);
        const tw = c.Tokens.sizes.notifs.width;
        const pad = c.padding;
        const cp = c.clampedPadding;
        const expLeft = Config.bar.position === "right" ? cp : pad;
        const expRight = Config.bar.position === "right" ? pad : cp;
        if (!del || !bg) {
            console.log("FAIL " + tag + " missing del=" + !!del + " bg=" + !!bg);
            return;
        }
        const cr = del.children[0];
        const ci = cr.children[0];
        const area = ci.children[0];
        const card = area.children[0];
        const row = card.children[0];
        const col = row.children[1];
        const header = col.children[0];
        const pillBtn = header.children[2];

        const bgTL = bg.mapToItem(win.contentItem, 0, 0);
        const cardTL = card.mapToItem(win.contentItem, 0, 0);
        const pillBR = pillBtn.mapToItem(win.contentItem, pillBtn.width, pillBtn.height);
        const leftPad = cardTL.x - bgTL.x;
        const rightPad = (bgTL.x + bg.width) - (cardTL.x + card.width);
        const cardRight = cardTL.x + card.width;
        const bgRight = bgTL.x + bg.width;
        const ok = Math.abs(n.width - tw) < 0.5
            && Math.abs(c.width - tw) < 0.5
            && Math.abs(c.implicitWidth - tw) < 0.5
            && Math.abs(c.x) < 0.5
            && Math.abs(leftPad - expLeft) < 0.5
            && Math.abs(rightPad - expRight) < 0.5
            && pillBR.x <= cardRight + 0.5
            && pillBR.x <= bgRight - expRight + 0.5;
        console.log((ok ? "PASS " : "FAIL ") + tag
            + " scale=" + GlobalConfig.appearance.scale
            + " pos=" + Config.bar.position
            + " tw=" + tw + " nw=" + n.width + " cw=" + c.width + " cx=" + c.x
            + " L=" + leftPad.toFixed(1) + "/" + expLeft + " R=" + rightPad.toFixed(1) + "/" + expRight);
    }

    property int step: 0
    Timer {
        interval: 450
        repeat: true
        running: true
        onTriggered: {
            root.step++;
            if (root.step === 1) {
                GlobalConfig.bar.position = "right";
            } else if (root.step === 2) {
                GlobalConfig.bar.position = "top";
                Notifs.addCustomNotification("Screenshot taken", "Copied to clipboard", "", [], false);
            } else if (root.step === 4) {
                root.check("CLASSIC_TOP_085");
                GlobalConfig.appearance.scale = 1.15;
            } else if (root.step === 5) {
                root.check("CLASSIC_TOP_115");
                GlobalConfig.bar.position = "left";
                GlobalConfig.appearance.scale = 0.75;
            } else if (root.step === 6) {
                root.check("CLASSIC_LEFT_075");
                GlobalConfig.bar.position = "right";
                GlobalConfig.appearance.scale = 1.25;
            } else if (root.step === 7) {
                root.check("CLASSIC_RIGHT_125");
                GlobalConfig.bar.position = "bottom";
                GlobalConfig.appearance.scale = 1.00;
            } else if (root.step === 8) {
                root.check("CLASSIC_BOTTOM_100");
                stop();
                Qt.quit();
            }
        }
    }
}
"""
    rc_c, out_c = _run_isolated(classic_qml, classic_cfg, timeout=25)
    assert rc_c == 0, f"Classic multi-scale probe failed (rc={rc_c}):\n{out_c}"
    _assert_no_bad_logs(out_c, "classic_multi_scale_all_bars")
    for tag in ("CLASSIC_TOP_085", "CLASSIC_TOP_115", "CLASSIC_LEFT_075", "CLASSIC_RIGHT_125", "CLASSIC_BOTTOM_100"):
        assert f"PASS {tag} " in out_c, f"Missing PASS for {tag}:\n{out_c}"
    assert "FAIL " not in out_c, f"Classic alignment failure:\n{out_c}"


if __name__ == "__main__":
    test_islands_notification_geometry_and_scaled_avatar()
    test_non_islands_notification_margins_all_bar_positions()
    test_notch_clock_and_nexus_page()
    test_notifications_multi_scale_and_bar_position_alignment()
    print("OK: test_notifications_layout passed")
