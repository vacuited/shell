pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Caelestia.Components
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

ColumnLayout {
    id: root

    property string screenName: ""
    property string targetSection: "center"

    // Exposed to StudioHudContent's Flickable (`interactive: !(tabLoader.item?.draggingItem ?? false)`)
    property bool draggingItem: false

    // Active pointer drag state
    property bool cancelingDrag: false
    property string dragSourceType: "" // "lane" | "available"
    property string dragSourceSection: ""
    property int dragSourceIndex: -1
    property string dragCompId: ""
    property bool dragEntryEnabled: true
    property real dragOriginX: 0
    property real dragOriginY: 0
    property real dragGrabOffX: 0
    property real dragGrabOffY: 0
    property real ghostX: 0
    property real ghostY: 0
    property real ghostW: 112
    property real ghostH: 28

    // Live drop target & insertion indicator state (in dragOverlay coordinates)
    property string dropZone: "" // "" | "start" | "center" | "end" | "available"
    property int dropIndex: -1
    property bool indicatorPositioned: false
    property real dropIndicatorX: 0
    property real dropIndicatorY: 0
    property real dropIndicatorH: 24

    readonly property string resolvedScreen: root.screenName !== "" ? root.screenName : (Config.screen || "")
    readonly property var scrCfg: resolvedScreen !== "" ? GlobalConfig.forScreen(resolvedScreen) : null
    readonly property var viewCfg: scrCfg ?? GlobalConfig

    readonly property string barPosition: root.viewCfg.bar.position
    readonly property bool isHorizontal: barPosition === "top" || barPosition === "bottom"
    readonly property bool barPersistent: root.viewCfg.bar.persistent
    readonly property bool powerHubEnabled: root.viewCfg.session.powerHub ?? true
    readonly property bool shadowEnabled: GlobalConfig.appearance.shadow !== false
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableHyprlandShadows)

    readonly property string activeStyleKey: {
        if (!GlobalConfig.appearance.islands)
            return "classic";
        return String(GlobalConfig.appearance.islandMode || "unified");
    }

    readonly property var startEntries: root.viewCfg.bar.entries.start.values
    readonly property var centerEntries: root.viewCfg.bar.entries.center.values
    readonly property var endEntries: root.viewCfg.bar.entries.end.values

    readonly property var placedIdMap: {
        const map = ({});
        const lists = [root.startEntries, root.centerEntries, root.endEntries];
        for (let l = 0; l < lists.length; l++) {
            const list = lists[l];
            if (!list)
                continue;
            for (let i = 0; i < list.length; i++) {
                const e = list[i];
                if (e && e.id)
                    map[String(e.id)] = true;
            }
        }
        return map;
    }

    readonly property var edgeOptions: [
        { key: "top", label: qsTr("Top"), icon: "border_top" },
        { key: "bottom", label: qsTr("Bottom"), icon: "border_bottom" },
        { key: "left", label: qsTr("Left"), icon: "border_left" },
        { key: "right", label: qsTr("Right"), icon: "border_right" }
    ]

    readonly property var styleOptions: [
        { key: "classic", label: qsTr("Classic"), icon: "web_asset" },
        { key: "unified", label: qsTr("Unified"), icon: "crop_16_9" },
        { key: "sections", label: qsTr("Sections"), icon: "view_column" },
        { key: "widgets", label: qsTr("Widgets"), icon: "grid_view" }
    ]

    readonly property var sectionChoices: [
        { key: "start", label: root.sectionLabel("start") },
        { key: "center", label: root.sectionLabel("center") },
        { key: "end", label: root.sectionLabel("end") }
    ]

    readonly property var componentCatalog: [
        { id: "logo", label: qsTr("Logo"), icon: "auto_awesome" },
        { id: "workspaces", label: qsTr("Workspaces"), icon: "workspaces" },
        { id: "activeWindow", label: qsTr("Active Window"), icon: "web_asset" },
        { id: "notch", label: qsTr("Notch"), icon: "graphic_eq" },
        { id: "pomodoro", label: qsTr("Pomodoro"), icon: "timer" },
        { id: "dock", label: qsTr("Dock"), icon: "dock" },
        { id: "clock", label: qsTr("Clock"), icon: "schedule" },
        { id: "tray", label: qsTr("Tray"), icon: "widgets" },
        { id: "statusIcons", label: qsTr("Status Icons"), icon: "signal_cellular_alt" },
        { id: "spotify", label: qsTr("Spotify"), icon: "music_note" },
        { id: "github", label: qsTr("GitHub"), icon: "code" },
        { id: "power", label: qsTr("Power"), icon: "power_settings_new" },
        { id: "spacer", label: qsTr("Spacer"), icon: "space_bar" }
    ]

    readonly property var componentMap: ({
        logo: { label: qsTr("Logo"), icon: "auto_awesome" },
        workspaces: { label: qsTr("Workspaces"), icon: "workspaces" },
        activeWindow: { label: qsTr("Active Window"), icon: "web_asset" },
        notch: { label: qsTr("Notch"), icon: "graphic_eq" },
        pomodoro: { label: qsTr("Pomodoro"), icon: "timer" },
        dock: { label: qsTr("Dock"), icon: "dock" },
        clock: { label: qsTr("Clock"), icon: "schedule" },
        tray: { label: qsTr("Tray"), icon: "widgets" },
        statusIcons: { label: qsTr("Status Icons"), icon: "signal_cellular_alt" },
        spotify: { label: qsTr("Spotify"), icon: "music_note" },
        github: { label: qsTr("GitHub"), icon: "code" },
        power: { label: qsTr("Power"), icon: "power_settings_new" },
        spacer: { label: qsTr("Spacer"), icon: "space_bar" }
    })

    // Single-instance filter: placed standard components disappear from Available; only `spacer` stays multi-addable.
    readonly property var availableCatalog: {
        const placed = root.placedIdMap;
        const out = [];
        for (let i = 0; i < root.componentCatalog.length; i++) {
            const item = root.componentCatalog[i];
            if (item.id === "spacer" || !placed[item.id])
                out.push(item);
        }
        return out;
    }

    readonly property bool isRemovingOverTray: root.draggingItem
        && root.dragSourceType === "lane"
        && root.dropZone === "available"

    Component.onDestruction: resetDragImmediate()

    function barPropTarget(propKey: string): var {
        if (root.scrCfg && root.scrCfg.bar.isOverride(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    function sessionPropTarget(propKey: string): var {
        if (root.scrCfg && root.scrCfg.session.isOverride(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    // Strict ListNode override check (`isOverride("values")`) to avoid shadowing GlobalConfig on un-overridden monitors.
    function sectionTarget(sec: string): var {
        if (root.scrCfg && root.scrCfg.bar.entries[sec].isOverride("values"))
            return root.scrCfg;
        return GlobalConfig;
    }

    function sectionLabel(sec: string): string {
        if (sec === "start")
            return root.isHorizontal ? qsTr("Start") : qsTr("Top");
        if (sec === "end")
            return root.isHorizontal ? qsTr("End") : qsTr("Bottom");
        return qsTr("Center");
    }

    function labelFor(compId: string): string {
        const meta = root.componentMap[compId];
        if (meta)
            return meta.label;
        const formatted = String(compId || "").replace(/([A-Z])/g, " $1").trim();
        return formatted.length > 0 ? formatted.charAt(0).toUpperCase() + formatted.slice(1) : qsTr("Item");
    }

    function iconFor(compId: string): string {
        const meta = root.componentMap[compId];
        return meta ? meta.icon : "widgets";
    }

    function isPlaced(compId: string): bool {
        return !!root.placedIdMap[String(compId || "")];
    }

    function setBarPosition(edge: string): void {
        const target = barPropTarget("position");
        target.bar.position = edge;
        target.save();
    }

    function setBarStyle(styleId: string): void {
        if (styleId === "classic") {
            GlobalConfig.appearance.islands = false;
        } else {
            GlobalConfig.appearance.islands = true;
            GlobalConfig.appearance.islandMode = styleId;
        }
        GlobalConfig.save();
    }

    function setPersistent(nextVal: bool): void {
        const target = barPropTarget("persistent");
        target.bar.persistent = nextVal;
        target.save();
    }

    function setPowerHub(nextVal: bool): void {
        const target = sessionPropTarget("powerHub");
        target.session.powerHub = nextVal;
        target.save();
    }

    function toggleEntry(sec: string, idx: int): void {
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || idx < 0 || idx >= list.count)
            return;
        const entry = list.at(idx);
        if (!entry)
            return;
        entry.enabled = !entry.enabled;
        target.save();
    }

    function removeEntry(sec: string, idx: int): void {
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || idx < 0 || idx >= list.count)
            return;
        list.remove(idx);
        target.save();
    }

    function insertEntryAt(sec: string, compId: string, idx: int): bool {
        if (!compId || (compId !== "spacer" && root.isPlaced(compId)))
            return false;
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list)
            return false;
        const payload = { id: compId, enabled: true };
        if (idx >= 0 && idx < list.count)
            list.insert(payload, idx);
        else
            list.insert(payload);
        target.save();
        root.targetSection = sec;
        return true;
    }

    function addEntry(compId: string, sec: string): bool {
        const dst = (sec && sec.length > 0) ? sec : root.targetSection;
        return insertEntryAt(dst, compId, -1);
    }

    function reorderEntry(sec: string, fromIdx: int, dropIdx: int): bool {
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || fromIdx < 0 || fromIdx >= list.count)
            return false;
        const clampedDrop = Math.max(0, Math.min(list.count, dropIdx));
        if (clampedDrop === fromIdx || clampedDrop === fromIdx + 1)
            return false;
        const targetIdx = clampedDrop > fromIdx
            ? Math.min(list.count - 1, clampedDrop - 1)
            : Math.max(0, clampedDrop);
        if (targetIdx === fromIdx)
            return false;
        list.move(fromIdx, targetIdx);
        target.save();
        root.targetSection = sec;
        return true;
    }

    function moveEntryAcross(fromSec: string, fromIdx: int, toSec: string, toIdx: int): bool {
        if (fromSec === toSec)
            return reorderEntry(fromSec, fromIdx, toIdx);
        const srcTarget = sectionTarget(fromSec);
        const dstTarget = sectionTarget(toSec);
        const srcList = srcTarget.bar.entries[fromSec];
        const dstList = dstTarget.bar.entries[toSec];
        if (!srcList || !dstList || fromIdx < 0 || fromIdx >= srcList.count)
            return false;
        const item = srcList.at(fromIdx);
        if (!item)
            return false;
        const payload = { id: item.id, enabled: item.enabled };
        srcList.remove(fromIdx);
        if (toIdx >= 0 && toIdx < dstList.count)
            dstList.insert(payload, toIdx);
        else
            dstList.insert(payload);
        srcTarget.save();
        if (dstTarget !== srcTarget)
            dstTarget.save();
        root.targetSection = toSec;
        return true;
    }

    function laneForKey(sec: string): Item {
        if (sec === "start")
            return startLane;
        if (sec === "center")
            return centerLane;
        if (sec === "end")
            return endLane;
        return null;
    }

    function resetDragImmediate(): void {
        cancelAnim.stop();
        root.draggingItem = false;
        root.cancelingDrag = false;
        root.dragSourceType = "";
        root.dragSourceSection = "";
        root.dragSourceIndex = -1;
        root.dragCompId = "";
        root.dragEntryEnabled = true;
        root.dropZone = "";
        root.dropIndex = -1;
        root.indicatorPositioned = false;
    }

    function beginDrag(
        sourceType: string,
        sourceSection: string,
        sourceIndex: int,
        compId: string,
        entryEnabled: bool,
        originX: real,
        originY: real,
        pillW: real,
        pillH: real,
        pointerX: real,
        pointerY: real,
        grabOffX: real,
        grabOffY: real
    ): void {
        cancelAnim.stop();
        root.cancelingDrag = false;
        root.dragSourceType = sourceType;
        root.dragSourceSection = sourceSection;
        root.dragSourceIndex = sourceIndex;
        root.dragCompId = compId;
        root.dragEntryEnabled = entryEnabled;
        root.dragOriginX = originX;
        root.dragOriginY = originY;
        root.ghostW = Math.max(76, Math.round(pillW));
        root.ghostH = Math.max(28, Math.round(pillH));
        root.dragGrabOffX = Math.max(8, Math.min(root.ghostW - 8, grabOffX));
        root.dragGrabOffY = Math.max(6, Math.min(root.ghostH - 6, grabOffY));
        root.ghostX = pointerX - root.dragGrabOffX;
        root.ghostY = pointerY - root.dragGrabOffY;
        root.indicatorPositioned = false;
        root.draggingItem = true;
        updateDrag(pointerX, pointerY);
    }

    function computeLaneInsertion(lane: Item, pointerX: real, pointerY: real): void {
        const flow = lane.pillFlow;
        const rep = lane.pillRepeater;
        const count = rep ? rep.count : 0;
        const lp = dragOverlay.mapToItem(flow, pointerX, pointerY);

        if (count === 0) {
            const pt = flow.mapToItem(dragOverlay, 2, 2);
            root.dropIndex = 0;
            root.dropIndicatorX = pt.x;
            root.dropIndicatorY = pt.y;
            root.dropIndicatorH = 24;
            root.indicatorPositioned = true;
            return;
        }

        // Group Flow items into contiguous visual rows
        const rows = [];
        let curRow = null;
        for (let i = 0; i < count; i++) {
            const it = rep.itemAt(i);
            if (!it)
                continue;
            if (!curRow || Math.abs(it.y - curRow.y) > 10) {
                curRow = { y: it.y, h: Math.max(24, it.height), items: [] };
                rows.push(curRow);
            }
            curRow.items.push({ idx: i, item: it });
        }

        if (rows.length === 0) {
            const pt = flow.mapToItem(dragOverlay, 2, 2);
            root.dropIndex = 0;
            root.dropIndicatorX = pt.x;
            root.dropIndicatorY = pt.y;
            root.dropIndicatorH = 24;
            root.indicatorPositioned = true;
            return;
        }

        // Select closest visual row to pointer Y
        let targetRow = rows[0];
        let bestDist = 1e9;
        for (let r = 0; r < rows.length; r++) {
            const row = rows[r];
            const midY = row.y + row.h * 0.5;
            const d = Math.abs(lp.y - midY);
            if (d < bestDist) {
                bestDist = d;
                targetRow = row;
            }
        }

        let slotIdx = targetRow.items[targetRow.items.length - 1].idx + 1;
        const lastEntry = targetRow.items[targetRow.items.length - 1].item;
        let ix = Math.min(flow.width - 3, lastEntry.x + lastEntry.width + 2);
        let iy = lastEntry.y + 2;
        let ih = Math.max(20, lastEntry.height - 4);

        for (let k = 0; k < targetRow.items.length; k++) {
            const cur = targetRow.items[k];
            const midX = cur.item.x + cur.item.width * 0.5;
            if (lp.x < midX) {
                slotIdx = cur.idx;
                if (k === 0) {
                    ix = Math.max(0, cur.item.x - 3);
                } else {
                    const prev = targetRow.items[k - 1].item;
                    ix = (prev.x + prev.width + cur.item.x) * 0.5 - 1.5;
                }
                iy = cur.item.y + 2;
                ih = Math.max(20, cur.item.height - 4);
                break;
            }
        }

        const mapped = flow.mapToItem(dragOverlay, ix, iy);
        root.dropIndex = slotIdx;
        root.dropIndicatorX = mapped.x;
        root.dropIndicatorY = mapped.y;
        root.dropIndicatorH = ih;
        root.indicatorPositioned = true;
    }

    function updateDrag(pointerX: real, pointerY: real): void {
        if (!root.draggingItem)
            return;

        root.ghostX = pointerX - root.dragGrabOffX;
        root.ghostY = pointerY - root.dragGrabOffY;

        const lanes = [startLane, centerLane, endLane];
        const pad = 4;
        for (let i = 0; i < lanes.length; i++) {
            const lane = lanes[i];
            if (!lane)
                continue;
            const tl = lane.mapToItem(dragOverlay, 0, 0);
            if (pointerX >= tl.x - pad && pointerX <= tl.x + lane.width + pad
                && pointerY >= tl.y - pad && pointerY <= tl.y + lane.height + pad) {
                if (root.dropZone !== lane.sectionKey)
                    root.indicatorPositioned = false;
                root.dropZone = lane.sectionKey;
                computeLaneInsertion(lane, pointerX, pointerY);
                return;
            }
        }

        if (root.dragSourceType === "lane") {
            const tr = availableTray.mapToItem(dragOverlay, 0, 0);
            const trayPad = 10;
            if (pointerX >= tr.x - trayPad && pointerX <= tr.x + availableTray.width + trayPad
                && pointerY >= tr.y - trayPad && pointerY <= tr.y + availableTray.height + trayPad) {
                root.dropZone = "available";
                root.dropIndex = -1;
                root.indicatorPositioned = false;
                return;
            }
        }

        root.dropZone = "";
        root.dropIndex = -1;
        root.indicatorPositioned = false;
    }

    function commitDrag(): void {
        if (!root.draggingItem)
            return;

        const srcType = root.dragSourceType;
        const srcSec = root.dragSourceSection;
        const srcIdx = root.dragSourceIndex;
        const compId = root.dragCompId;
        const zone = root.dropZone;
        const idx = root.dropIndex;

        if (zone === "start" || zone === "center" || zone === "end") {
            if (srcType === "available") {
                insertEntryAt(zone, compId, idx);
            } else if (srcType === "lane") {
                if (srcSec === zone) {
                    const moved = reorderEntry(srcSec, srcIdx, idx);
                    if (!moved) {
                        cancelDrag();
                        return;
                    }
                } else {
                    moveEntryAcross(srcSec, srcIdx, zone, idx);
                }
            }
            resetDragImmediate();
            return;
        }

        if (zone === "available" && srcType === "lane") {
            removeEntry(srcSec, srcIdx);
            resetDragImmediate();
            return;
        }

        cancelDrag();
    }

    function cancelDrag(): void {
        root.draggingItem = false;
        root.dropZone = "";
        root.dropIndex = -1;
        root.indicatorPositioned = false;
        root.cancelingDrag = true;
        cancelAnim.restart();
    }

    spacing: root.Tokens.spacing.medium

    // 1. Unified Borderless Interactive Drag-and-Drop Taskbar Builder
    StudioCard {
        Layout.topMargin: 2
        title: qsTr("Taskbar Builder")
        subtitle: qsTr("Drag components between lanes or into the tray · Tap a pill to toggle visibility")
        icon: "dock_to_bottom"
        contentSpacing: root.Tokens.spacing.medium

        Item {
            id: builderStage

            Layout.fillWidth: true
            implicitHeight: Math.round(stageCol.implicitHeight)

            ColumnLayout {
                id: stageCol

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: root.Tokens.spacing.medium

                // Live Miniature Taskbar Stage (3 equal borderless tonal drop lanes)
                StyledRect {
                    id: taskbarWell

                    Layout.fillWidth: true
                    implicitHeight: Math.max(92, Math.round(lanesRow.implicitHeight + root.Tokens.padding.small * 2))
                    radius: root.Tokens.rounding.large + 2
                    color: Colours.tPalette.surfaceContainerLow

                    RowLayout {
                        id: lanesRow

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: root.Tokens.padding.small
                        spacing: root.Tokens.spacing.small

                        DropLane {
                            id: startLane

                            sectionKey: "start"
                            entries: root.startEntries
                        }

                        DropLane {
                            id: centerLane

                            sectionKey: "center"
                            entries: root.centerEntries
                        }

                        DropLane {
                            id: endLane

                            sectionKey: "end"
                            entries: root.endEntries
                        }
                    }
                }

                // Integrated Available Components Tray (also serves as Drop-to-Remove zone)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.Tokens.spacing.small

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.Tokens.spacing.small

                        MaterialIcon {
                            Layout.alignment: Qt.AlignVCenter
                            text: root.draggingItem && root.dragSourceType === "lane"
                                ? (root.isRemovingOverTray ? "delete" : "remove_circle")
                                : "apps"
                            fill: root.isRemovingOverTray ? 1 : 0
                            fontStyle: root.Tokens.font.icon.small
                            color: root.isRemovingOverTray
                                ? Colours.palette.error
                                : (root.draggingItem && root.dragSourceType === "lane"
                                    ? Colours.palette.onErrorContainer
                                    : Colours.palette.primary)

                            Behavior on fill {
                                Anim {
                                    type: Anim.FastEffects
                                }
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignVCenter
                            text: {
                                if (root.isRemovingOverTray)
                                    return qsTr("Release to remove from taskbar");
                                if (root.draggingItem && root.dragSourceType === "lane")
                                    return qsTr("Drop into tray to remove");
                                return qsTr("Available Components");
                            }
                            color: root.isRemovingOverTray ? Colours.palette.error : Colours.palette.onSurface
                            font: root.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                            elide: Text.ElideRight
                        }

                        // Compact borderless tonal quick-tap lane selector
                        StyledRect {
                            visible: !(root.draggingItem && root.dragSourceType === "lane")
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredWidth: Math.round(quickTargetRow.implicitWidth + 6)
                            Layout.preferredHeight: 26
                            radius: root.Tokens.rounding.full
                            color: Colours.tPalette.surfaceContainerLow

                            Row {
                                id: quickTargetRow

                                anchors.centerIn: parent
                                spacing: 2

                                Repeater {
                                    model: root.sectionChoices

                                    delegate: StyledRect {
                                        id: targetChip

                                        required property var modelData
                                        readonly property bool active: root.targetSection === targetChip.modelData.key

                                        width: Math.round(targetChipLbl.implicitWidth + 14)
                                        height: 20
                                        radius: root.Tokens.rounding.full
                                        color: targetChip.active ? Colours.palette.primaryContainer : "transparent"

                                        StateLayer {
                                            radius: targetChip.radius
                                            color: targetChip.active
                                                ? Colours.palette.onPrimaryContainer
                                                : Colours.palette.onSurface
                                            onClicked: root.targetSection = targetChip.modelData.key
                                        }

                                        StyledText {
                                            id: targetChipLbl

                                            anchors.centerIn: parent
                                            text: targetChip.modelData.label
                                            color: targetChip.active
                                                ? Colours.palette.onPrimaryContainer
                                                : Colours.palette.onSurfaceVariant
                                            font: root.Tokens.font.label.builders.small.weight(
                                                targetChip.active ? Font.DemiBold : Font.Medium
                                            ).build()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Recessed borderless Available tray + drop-to-remove target
                    StyledRect {
                        id: availableTray

                        Layout.fillWidth: true
                        implicitHeight: Math.max(46, Math.round(availFlow.implicitHeight + root.Tokens.padding.small * 2))
                        radius: root.Tokens.rounding.large
                        color: {
                            if (root.isRemovingOverTray) {
                                return Qt.alpha(
                                    Colours.palette.errorContainer,
                                    Colours.mode === ColoursImpl.Light ? 0.78 : 0.56
                                );
                            }
                            if (root.draggingItem && root.dragSourceType === "lane") {
                                return Qt.alpha(
                                    Colours.palette.errorContainer,
                                    Colours.mode === ColoursImpl.Light ? 0.30 : 0.18
                                );
                            }
                            return Colours.tPalette.surfaceContainerLow;
                        }
                        scale: root.isRemovingOverTray ? 1.01 : 1.0

                        Behavior on scale {
                            Anim {
                                type: Anim.FastSpatial
                            }
                        }

                        Flow {
                            id: availFlow

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: root.Tokens.padding.small
                            spacing: root.Tokens.spacing.extraSmall + 2

                            move: Transition {
                                NumberAnimation {
                                    properties: "x,y"
                                    duration: root.Tokens.anim.durations.expressiveDefaultSpatial
                                    easing: root.Tokens.anim.expressiveDefaultSpatial
                                }
                            }

                            add: Transition {
                                ParallelAnimation {
                                    NumberAnimation {
                                        property: "opacity"
                                        from: 0.0
                                        to: 1.0
                                        duration: root.Tokens.anim.durations.expressiveFastEffects
                                        easing: root.Tokens.anim.expressiveFastEffects
                                    }
                                    NumberAnimation {
                                        property: "scale"
                                        from: 0.82
                                        to: 1.0
                                        duration: root.Tokens.anim.durations.expressiveDefaultSpatial
                                        easing: root.Tokens.anim.expressiveDefaultSpatial
                                    }
                                }
                            }

                            Repeater {
                                id: availRepeater

                                model: ScriptModel {
                                    values: root.availableCatalog
                                }

                                delegate: Item {
                                    id: availPill

                                    required property var modelData
                                    required property int index

                                    readonly property bool isBeingDragged: root.draggingItem
                                        && root.dragSourceType === "available"
                                        && root.dragCompId === availPill.modelData.id

                                    implicitWidth: Math.round(availRow.implicitWidth + root.Tokens.padding.medium * 2 - 4)
                                    implicitHeight: 30
                                    width: implicitWidth
                                    height: implicitHeight

                                    StyledRect {
                                        id: availBg

                                        anchors.fill: parent
                                        radius: root.Tokens.rounding.full
                                        color: availMouse.containsMouse
                                            ? Colours.palette.secondaryContainer
                                            : Colours.tPalette.surfaceContainerHigh
                                        opacity: availPill.isBeingDragged ? 0.25 : 1.0
                                        scale: {
                                            if (availPill.isBeingDragged)
                                                return 0.94;
                                            if (availMouse.pressed)
                                                return 0.95;
                                            if (availMouse.containsMouse && !root.draggingItem)
                                                return 1.025;
                                            return 1.0;
                                        }

                                        Behavior on opacity {
                                            Anim {
                                                type: Anim.FastEffects
                                            }
                                        }

                                        Behavior on scale {
                                            Anim {
                                                type: Anim.FastSpatial
                                            }
                                        }

                                        MouseArea {
                                            id: availMouse

                                            property bool pressActive: false
                                            property real pressX: 0
                                            property real pressY: 0
                                            property real grabX: 0
                                            property real grabY: 0

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            preventStealing: true
                                            acceptedButtons: Qt.LeftButton
                                            cursorShape: root.draggingItem ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                            onPressed: mouse => {
                                                const pt = availMouse.mapToItem(dragOverlay, mouse.x, mouse.y);
                                                pressActive = true;
                                                pressX = pt.x;
                                                pressY = pt.y;
                                                grabX = mouse.x;
                                                grabY = mouse.y;
                                            }

                                            onPositionChanged: mouse => {
                                                if (!pressActive)
                                                    return;
                                                const pt = availMouse.mapToItem(dragOverlay, mouse.x, mouse.y);
                                                if (!root.draggingItem) {
                                                    if (Math.hypot(pt.x - pressX, pt.y - pressY) > 6) {
                                                        const orig = availPill.mapToItem(dragOverlay, 0, 0);
                                                        root.beginDrag(
                                                            "available",
                                                            "",
                                                            -1,
                                                            availPill.modelData.id,
                                                            true,
                                                            orig.x,
                                                            orig.y,
                                                            availPill.width,
                                                            availPill.height,
                                                            pt.x,
                                                            pt.y,
                                                            grabX,
                                                            grabY
                                                        );
                                                    }
                                                } else {
                                                    root.updateDrag(pt.x, pt.y);
                                                }
                                            }

                                            onReleased: mouse => {
                                                if (!pressActive)
                                                    return;
                                                pressActive = false;
                                                if (root.draggingItem) {
                                                    const pt = availMouse.mapToItem(dragOverlay, mouse.x, mouse.y);
                                                    root.updateDrag(pt.x, pt.y);
                                                    root.commitDrag();
                                                } else {
                                                    root.addEntry(availPill.modelData.id, root.targetSection);
                                                }
                                            }

                                            onCanceled: {
                                                pressActive = false;
                                                if (root.draggingItem)
                                                    root.resetDragImmediate();
                                            }
                                        }

                                        RowLayout {
                                            id: availRow

                                            anchors.centerIn: parent
                                            spacing: root.Tokens.spacing.extraSmall + 1

                                            MaterialIcon {
                                                Layout.alignment: Qt.AlignVCenter
                                                text: availPill.modelData.icon
                                                fill: availMouse.containsMouse ? 1 : 0
                                                fontStyle: root.Tokens.font.icon.small
                                                color: availMouse.containsMouse
                                                    ? Colours.palette.onSecondaryContainer
                                                    : Colours.palette.primary

                                                Behavior on fill {
                                                    Anim {
                                                        type: Anim.FastEffects
                                                    }
                                                }
                                            }

                                            StyledText {
                                                Layout.alignment: Qt.AlignVCenter
                                                text: availPill.modelData.label
                                                color: availMouse.containsMouse
                                                    ? Colours.palette.onSecondaryContainer
                                                    : Colours.palette.onSurface
                                                font: root.Tokens.font.label.builders.small.weight(Font.Medium).build()
                                            }

                                            MaterialIcon {
                                                Layout.alignment: Qt.AlignVCenter
                                                text: availMouse.containsMouse ? "drag_indicator" : "add"
                                                fontStyle: root.Tokens.font.icon.size(13).build()
                                                color: availMouse.containsMouse
                                                    ? Colours.palette.onSecondaryContainer
                                                    : Colours.palette.onSurfaceVariant
                                                opacity: availMouse.containsMouse ? 0.85 : 0.55
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // High-Z Pointer-Tracked Drag Overlay (smooth 144 FPS Wayland-safe DnD)
            Item {
                id: dragOverlay

                anchors.fill: parent
                z: 100

                // Glowing M3 Insertion Indicator Bar inside hovered DropLane
                Item {
                    id: dropIndicator

                    readonly property bool active: root.draggingItem
                        && root.indicatorPositioned
                        && (root.dropZone === "start" || root.dropZone === "center" || root.dropZone === "end")

                    x: Math.round(root.dropIndicatorX - 3)
                    y: Math.round(root.dropIndicatorY)
                    width: 9
                    height: Math.round(root.dropIndicatorH)
                    opacity: active ? 1.0 : 0.0
                    scale: active ? 1.0 : 0.6
                    visible: opacity > 0.01

                    Behavior on x {
                        enabled: dropIndicator.active
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on y {
                        enabled: dropIndicator.active
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on height {
                        enabled: dropIndicator.active
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on opacity {
                        Anim {
                            type: Anim.FastEffects
                        }
                    }

                    Behavior on scale {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    StyledRect {
                        anchors.fill: parent
                        radius: root.Tokens.rounding.full
                        color: Qt.alpha(Colours.palette.primary, 0.28)
                    }

                    StyledRect {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 3
                        radius: root.Tokens.rounding.full
                        color: Colours.palette.primary
                    }
                }

                // Floating Elevated Drag Ghost Pill (shadow layer separated from foreground text for razor-sharp rendering)
                Item {
                    id: dragGhost

                    x: Math.round(root.ghostX)
                    y: Math.round(root.ghostY)
                    width: Math.max(76, Math.round(Math.max(root.ghostW, ghostRow.implicitWidth + 24)))
                    height: Math.round(root.ghostH)
                    visible: root.draggingItem || root.cancelingDrag
                    opacity: root.draggingItem ? 0.96 : 0.0
                    scale: root.draggingItem ? 1.06 : 0.95

                    Behavior on opacity {
                        Anim {
                            type: Anim.FastEffects
                        }
                    }

                    Behavior on scale {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    // Soft drop-shadow silhouette layer only
                    Item {
                        anchors.fill: parent
                        anchors.margins: -14
                        layer.enabled: root.shadowEnabled && dragGhost.visible
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            autoPaddingEnabled: false
                            blurMax: 16
                            shadowBlur: 0.68
                            shadowVerticalOffset: 5
                            shadowOpacity: 0.42
                            shadowColor: "black"
                        }

                        StyledRect {
                            anchors.fill: parent
                            anchors.margins: 14
                            radius: root.Tokens.rounding.full
                            color: root.isRemovingOverTray
                                ? Colours.palette.errorContainer
                                : Colours.palette.primaryContainer
                        }
                    }

                    // Crisp native foreground pill + text
                    StyledRect {
                        anchors.fill: parent
                        radius: root.Tokens.rounding.full
                        color: root.isRemovingOverTray
                            ? Colours.palette.errorContainer
                            : Colours.palette.primaryContainer

                        RowLayout {
                            id: ghostRow

                            anchors.centerIn: parent
                            spacing: 5

                            MaterialIcon {
                                Layout.alignment: Qt.AlignVCenter
                                text: root.isRemovingOverTray ? "delete" : root.iconFor(root.dragCompId)
                                fill: 1
                                fontStyle: root.Tokens.font.icon.small
                                color: root.isRemovingOverTray
                                    ? Colours.palette.onErrorContainer
                                    : Colours.palette.onPrimaryContainer
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignVCenter
                                text: root.labelFor(root.dragCompId)
                                color: root.isRemovingOverTray
                                    ? Colours.palette.onErrorContainer
                                    : Colours.palette.onPrimaryContainer
                                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                            }
                        }
                    }
                }

                ParallelAnimation {
                    id: cancelAnim

                    NumberAnimation {
                        target: root
                        property: "ghostX"
                        to: root.dragOriginX
                        duration: root.Tokens.anim.durations.expressiveFastSpatial
                        easing: root.Tokens.anim.expressiveFastSpatial
                    }

                    NumberAnimation {
                        target: root
                        property: "ghostY"
                        to: root.dragOriginY
                        duration: root.Tokens.anim.durations.expressiveFastSpatial
                        easing: root.Tokens.anim.expressiveFastSpatial
                    }

                    onFinished: {
                        if (!root.draggingItem) {
                            root.cancelingDrag = false;
                            root.dragSourceType = "";
                            root.dragSourceSection = "";
                            root.dragSourceIndex = -1;
                            root.dragCompId = "";
                            root.dragEntryEnabled = true;
                        }
                    }
                }
            }
        }
    }

    // 2. Bar Edge, Style & Behavior (100% Borderless)
    StudioCard {
        title: qsTr("Edge, Style & Behavior")
        icon: "tune"
        contentSpacing: root.Tokens.spacing.small + 2

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            StyledText {
                text: qsTr("Bar Edge")
                color: Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.small
            }

            StudioSegmentedRow {
                options: root.edgeOptions
                currentKey: root.barPosition
                onSelected: key => root.setBarPosition(key)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            StyledText {
                text: qsTr("Bar Style")
                color: Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.small
            }

            StudioSegmentedRow {
                options: root.styleOptions
                currentKey: root.activeStyleKey
                onSelected: key => root.setBarStyle(key)
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: root.Tokens.spacing.small
            rowSpacing: root.Tokens.spacing.small

            StudioSwitchTile {
                compact: true
                icon: "push_pin"
                label: qsTr("Persistent")
                sublabel: qsTr("Keep bar pinned visible")
                checked: root.barPersistent
                onToggled: nextVal => root.setPersistent(nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "power_settings_new"
                label: qsTr("Power Hub")
                sublabel: qsTr("Radial power menu")
                checked: root.powerHubEnabled
                onToggled: nextVal => root.setPowerHub(nextVal)
            }
        }
    }

    // Bottom breathing room for scroll edge fade
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: root.Tokens.padding.medium
    }

    component DropLane: StyledRect {
        id: lane

        required property string sectionKey
        required property var entries

        readonly property alias pillFlow: laneFlow
        readonly property alias pillRepeater: laneRepeater

        readonly property bool isDropTarget: root.draggingItem && root.dropZone === lane.sectionKey
        readonly property bool isActiveTarget: !root.draggingItem && root.targetSection === lane.sectionKey

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        implicitHeight: Math.max(76, Math.round(laneCol.implicitHeight + root.Tokens.padding.small * 2))
        radius: root.Tokens.rounding.large
        color: {
            if (lane.isDropTarget) {
                return Qt.alpha(
                    Colours.palette.primary,
                    Colours.mode === ColoursImpl.Light ? 0.18 : 0.22
                );
            }
            if (lane.isActiveTarget) {
                return Qt.alpha(
                    Colours.palette.primaryContainer,
                    Colours.mode === ColoursImpl.Light ? 0.36 : 0.24
                );
            }
            return Colours.tPalette.surfaceContainerHigh;
        }
        scale: lane.isDropTarget ? 1.015 : 1.0

        Behavior on scale {
            Anim {
                type: Anim.FastSpatial
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.targetSection = lane.sectionKey
        }

        ColumnLayout {
            id: laneCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.Tokens.padding.small
            spacing: root.Tokens.spacing.extraSmall + 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.sectionLabel(lane.sectionKey)
                    color: (lane.isDropTarget || lane.isActiveTarget)
                        ? Colours.palette.primary
                        : Colours.palette.onSurfaceVariant
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                    elide: Text.ElideRight
                }

                StyledRect {
                    implicitWidth: Math.max(20, Math.round(laneCountLbl.implicitWidth + 10))
                    implicitHeight: 18
                    radius: root.Tokens.rounding.full
                    color: (lane.isDropTarget || lane.isActiveTarget)
                        ? Colours.palette.primary
                        : Colours.tPalette.surfaceContainerHighest

                    StyledText {
                        id: laneCountLbl

                        anchors.centerIn: parent
                        text: String(lane.entries ? lane.entries.length : 0)
                        color: (lane.isDropTarget || lane.isActiveTarget)
                            ? Colours.palette.onPrimary
                            : Colours.palette.onSurfaceVariant
                        font: root.Tokens.font.label.small
                    }
                }
            }

            Flow {
                id: laneFlow

                Layout.fillWidth: true
                spacing: 5

                move: Transition {
                    NumberAnimation {
                        properties: "x,y"
                        duration: root.Tokens.anim.durations.expressiveDefaultSpatial
                        easing: root.Tokens.anim.expressiveDefaultSpatial
                    }
                }

                add: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            from: 0.0
                            to: 1.0
                            duration: root.Tokens.anim.durations.expressiveFastEffects
                            easing: root.Tokens.anim.expressiveFastEffects
                        }
                        NumberAnimation {
                            property: "scale"
                            from: 0.80
                            to: 1.0
                            duration: root.Tokens.anim.durations.expressiveDefaultSpatial
                            easing: root.Tokens.anim.expressiveDefaultSpatial
                        }
                    }
                }

                Repeater {
                    id: laneRepeater

                    model: ScriptModel {
                        values: lane.entries
                    }

                    delegate: Item {
                        id: barPill

                        required property var modelData
                        required property int index

                        readonly property bool entryEnabled: barPill.modelData?.enabled ?? true
                        readonly property string compId: String(barPill.modelData?.id ?? "")
                        readonly property bool isBeingDragged: root.draggingItem
                            && root.dragSourceType === "lane"
                            && root.dragSourceSection === lane.sectionKey
                            && root.dragSourceIndex === barPill.index
                        readonly property bool hovered: pillMouse.containsMouse || removeMouse.containsMouse

                        implicitWidth: Math.min(Math.max(48, Math.round(laneCol.width)), Math.round(pillRow.implicitWidth + 16))
                        implicitHeight: 28
                        width: implicitWidth
                        height: implicitHeight

                        StyledRect {
                            id: pillBg

                            anchors.fill: parent
                            radius: root.Tokens.rounding.full
                            color: {
                                if (barPill.isBeingDragged)
                                    return Qt.alpha(Colours.palette.primary, 0.16);
                                if (!barPill.entryEnabled) {
                                    return barPill.hovered
                                        ? Colours.tPalette.surfaceContainerHighest
                                        : Qt.alpha(Colours.palette.surfaceContainerHighest, 0.62);
                                }
                                return barPill.hovered
                                    ? Colours.palette.primaryContainer
                                    : Colours.palette.secondaryContainer;
                            }
                            opacity: {
                                if (barPill.isBeingDragged)
                                    return 0.25;
                                return barPill.entryEnabled ? 1.0 : 0.66;
                            }
                            scale: {
                                if (barPill.isBeingDragged)
                                    return 0.94;
                                if (pillMouse.pressed)
                                    return 0.95;
                                if (barPill.hovered && !root.draggingItem)
                                    return 1.02;
                                return 1.0;
                            }
                            clip: true

                            Behavior on opacity {
                                Anim {
                                    type: Anim.FastEffects
                                }
                            }

                            Behavior on scale {
                                Anim {
                                    type: Anim.FastSpatial
                                }
                            }

                            MouseArea {
                                id: pillMouse

                                property bool pressActive: false
                                property real pressX: 0
                                property real pressY: 0
                                property real grabX: 0
                                property real grabY: 0

                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: root.draggingItem ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                onPressed: mouse => {
                                    if (mouse.button !== Qt.LeftButton)
                                        return;
                                    const pt = pillMouse.mapToItem(dragOverlay, mouse.x, mouse.y);
                                    pressActive = true;
                                    pressX = pt.x;
                                    pressY = pt.y;
                                    grabX = mouse.x;
                                    grabY = mouse.y;
                                }

                                onPositionChanged: mouse => {
                                    if (!pressActive)
                                        return;
                                    const pt = pillMouse.mapToItem(dragOverlay, mouse.x, mouse.y);
                                    if (!root.draggingItem) {
                                        if (Math.hypot(pt.x - pressX, pt.y - pressY) > 6) {
                                            const orig = barPill.mapToItem(dragOverlay, 0, 0);
                                            root.beginDrag(
                                                "lane",
                                                lane.sectionKey,
                                                barPill.index,
                                                barPill.compId,
                                                barPill.entryEnabled,
                                                orig.x,
                                                orig.y,
                                                barPill.width,
                                                barPill.height,
                                                pt.x,
                                                pt.y,
                                                grabX,
                                                grabY
                                            );
                                        }
                                    } else {
                                        root.updateDrag(pt.x, pt.y);
                                    }
                                }

                                onReleased: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        root.targetSection = lane.sectionKey;
                                        root.toggleEntry(lane.sectionKey, barPill.index);
                                        return;
                                    }
                                    if (!pressActive)
                                        return;
                                    pressActive = false;
                                    if (root.draggingItem) {
                                        const pt = pillMouse.mapToItem(dragOverlay, mouse.x, mouse.y);
                                        root.updateDrag(pt.x, pt.y);
                                        root.commitDrag();
                                    } else {
                                        root.targetSection = lane.sectionKey;
                                        root.toggleEntry(lane.sectionKey, barPill.index);
                                    }
                                }

                                onCanceled: {
                                    pressActive = false;
                                    if (root.draggingItem)
                                        root.resetDragImmediate();
                                }
                            }

                            RowLayout {
                                id: pillRow

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                spacing: 4

                                MaterialIcon {
                                    Layout.alignment: Qt.AlignVCenter
                                    text: barPill.entryEnabled ? root.iconFor(barPill.compId) : "visibility_off"
                                    fill: barPill.entryEnabled ? 1 : 0
                                    fontStyle: root.Tokens.font.icon.size(14).build()
                                    color: {
                                        if (!barPill.entryEnabled)
                                            return Colours.palette.onSurfaceVariant;
                                        return barPill.hovered
                                            ? Colours.palette.onPrimaryContainer
                                            : Colours.palette.onSecondaryContainer;
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.alignment: Qt.AlignVCenter
                                    text: root.labelFor(barPill.compId)
                                    color: {
                                        if (!barPill.entryEnabled)
                                            return Colours.palette.onSurfaceVariant;
                                        return barPill.hovered
                                            ? Colours.palette.onPrimaryContainer
                                            : Colours.palette.onSecondaryContainer;
                                    }
                                    font: root.Tokens.font.label.builders.small.weight(Font.Medium).build()
                                    elide: Text.ElideRight
                                }

                                // 1-click inline remove button
                                StyledRect {
                                    id: removeBtn

                                    Layout.alignment: Qt.AlignVCenter
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    radius: root.Tokens.rounding.full
                                    color: removeMouse.containsMouse
                                        ? Colours.palette.errorContainer
                                        : "transparent"
                                    opacity: barPill.hovered ? 0.96 : 0.44
                                    scale: removeMouse.pressed ? 0.88 : 1.0

                                    Behavior on opacity {
                                        Anim {
                                            type: Anim.FastEffects
                                        }
                                    }

                                    Behavior on scale {
                                        Anim {
                                            type: Anim.FastSpatial
                                        }
                                    }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "close"
                                        fontStyle: root.Tokens.font.icon.size(11).build()
                                        color: removeMouse.containsMouse
                                            ? Colours.palette.onErrorContainer
                                            : (barPill.hovered
                                                ? Colours.palette.onPrimaryContainer
                                                : Colours.palette.onSecondaryContainer)
                                    }

                                    MouseArea {
                                        id: removeMouse

                                        anchors.fill: parent
                                        anchors.margins: -2
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.removeEntry(lane.sectionKey, barPill.index)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            StyledRect {
                visible: !lane.entries || lane.entries.length === 0
                Layout.fillWidth: true
                implicitHeight: 28
                radius: root.Tokens.rounding.full
                color: lane.isDropTarget
                    ? Qt.alpha(Colours.palette.primary, 0.16)
                    : "transparent"

                StyledText {
                    anchors.centerIn: parent
                    text: lane.isDropTarget ? qsTr("Drop here") : qsTr("Empty")
                    color: lane.isDropTarget ? Colours.palette.primary : Colours.palette.outline
                    font: root.Tokens.font.label.builders.small.weight(
                        lane.isDropTarget ? Font.DemiBold : Font.Normal
                    ).build()
                }
            }
        }
    }
}
