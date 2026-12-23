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


if __name__ == "__main__":
    test_islands_notification_geometry_and_scaled_avatar()
    test_non_islands_notification_margins_all_bar_positions()
    test_notch_clock_and_nexus_page()
    print("OK: test_notifications_layout passed")
