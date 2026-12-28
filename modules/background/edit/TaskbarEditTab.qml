pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

ColumnLayout {
    id: root

    property Item hudHost: null
    property string screenName: ""
    property bool draggingItem: false

    readonly property alias availableTrayItem: availableTray
    readonly property string resolvedScreen: root.screenName !== "" ? root.screenName : (Config.screen || "")
    readonly property var scrCfg: resolvedScreen !== "" ? GlobalConfig.forScreen(resolvedScreen) : null
    readonly property var viewCfg: scrCfg ?? GlobalConfig

    readonly property string barPosition: root.viewCfg.bar.position
    readonly property bool isHorizontal: barPosition === "top" || barPosition === "bottom"
    readonly property bool barPersistent: root.viewCfg.bar.persistent
    readonly property bool powerHubEnabled: root.viewCfg.session.powerHub ?? true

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

    readonly property var hiddenEntries: {
        const out = [];
        const secs = [
            { key: "start", list: root.startEntries },
            { key: "center", list: root.centerEntries },
            { key: "end", list: root.endEntries }
        ];
        for (let s = 0; s < secs.length; s++) {
            const list = secs[s].list;
            if (!list)
                continue;
            for (let i = 0; i < list.length; i++) {
                const e = list[i];
                if (e && !e.enabled)
                    out.push({ section: secs[s].key, index: i, id: String(e.id) });
            }
        }
        return out;
    }

    readonly property var edgeOptions: [
        { key: "top", label: qsTr("Top"), icon: "border_top" },
        { key: "bottom", label: qsTr("Bottom"), icon: "border_bottom" },
        { key: "left", label: qsTr("Left"), icon: "border_left" },
        { key: "right", label: qsTr("Right"), icon: "border_right" }
    ]

    readonly property var styleOptions: [
        { key: "classic", label: qsTr("Classic") },
        { key: "unified", label: qsTr("Unified") },
        { key: "sections", label: qsTr("Sections") },
        { key: "widgets", label: qsTr("Widgets") }
    ]

    readonly property bool notchAutoInlineOnBar: root.barPosition === "top"
        && Boolean(root.viewCfg.notch.enabled ?? true)
        && String(root.viewCfg.notch.placement ?? "auto") !== "below"
        && !root.isPlaced("notch")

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

    // Single-instance filter: placed standard components (and live auto-inline Notch) disappear from Available; only `spacer` stays multi-addable.
    property var _frozenAvailable: []
    readonly property var liveAvailableCatalog: {
        const placed = root.placedIdMap;
        const out = [];
        for (let i = 0; i < root.componentCatalog.length; i++) {
            const item = root.componentCatalog[i];
            if (item.id === "notch" && root.notchAutoInlineOnBar)
                continue;
            if (item.id === "spacer" || !placed[item.id])
                out.push(item);
        }
        return out;
    }
    readonly property var availableCatalog: root.draggingItem ? root._frozenAvailable : root.liveAvailableCatalog

    readonly property bool isRemovingOverTray: Boolean(root.hudHost?.isBarRemovingOverTray ?? false)
    readonly property bool barItemDragging: Boolean((root.hudHost?.isBarDragging ?? false)
        && ((root.hudHost?.barDragSourceType ?? "") === "bar" || (root.hudHost?.barDragSourceType ?? "") === "autoNotch"))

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

    function notchPropTarget(propKey: string): var {
        if (root.scrCfg && root.scrCfg.notch.isOverride(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    // Strict ListNode override check (`isOverride("values")`) to avoid shadowing GlobalConfig on un-overridden monitors.
    function sectionTarget(sec: string): var {
        if (root.scrCfg && root.scrCfg.bar.entries[sec].isOverride("values"))
            return root.scrCfg;
        return GlobalConfig;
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
        if (compId === "notch") {
            const ntEn = notchPropTarget("enabled");
            ntEn.notch.enabled = true;
            ntEn.save();
            if (root.barPosition === "top" && String(root.viewCfg.notch.placement ?? "auto") === "below") {
                const ntPl = notchPropTarget("placement");
                ntPl.notch.placement = "auto";
                ntPl.save();
            }
        }
        return true;
    }

    function defaultAddPlacement(compId: string): var {
        if (compId === "logo" || compId === "workspaces")
            return { section: "start", index: -1 };
        if (compId === "activeWindow" || compId === "dock" || compId === "notch")
            return { section: "center", index: -1 };
        if (compId === "spacer")
            return { section: "end", index: -1 };
        const endVals = root.viewCfg.bar.entries.end.values;
        if (endVals && endVals.length > 0 && String(endVals[endVals.length - 1].id) === "power")
            return { section: "end", index: endVals.length - 1 };
        return { section: "end", index: -1 };
    }

    function addEntry(compId: string, sec = ""): bool {
        if (sec && sec.length > 0)
            return insertEntryAt(sec, compId, -1);
        const pos = defaultAddPlacement(compId);
        return insertEntryAt(pos.section, compId, pos.index);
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
        return true;
    }

    function resetBarEntries(): void {
        const notchEnabled = Boolean(root.viewCfg.notch.enabled ?? true);
        const notchInlineClock = root.barPosition === "top"
            && notchEnabled
            && String(root.viewCfg.notch.placement ?? "auto") !== "below"
            && Boolean(root.viewCfg.notch.showClock ?? false);
        const defaults = {
            start: [{ id: "logo", enabled: true }, { id: "workspaces", enabled: true }],
            center: (root.barPosition === "top" && notchEnabled)
                ? []
                : [{ id: "activeWindow", enabled: true }],
            end: notchInlineClock
                ? [{ id: "tray", enabled: true }, { id: "statusIcons", enabled: true }, { id: "power", enabled: true }]
                : [{ id: "tray", enabled: true }, { id: "clock", enabled: true }, { id: "statusIcons", enabled: true }, { id: "power", enabled: true }]
        };
        const secs = ["start", "center", "end"];
        for (let s = 0; s < secs.length; s++) {
            const sec = secs[s];
            const target = sectionTarget(sec);
            const list = target.bar.entries[sec];
            if (!list)
                continue;
            while (list.count > 0)
                list.remove(list.count - 1);
            const items = defaults[sec];
            for (let i = 0; i < items.length; i++)
                list.insert(items[i]);
            target.save();
        }
    }

    spacing: root.Tokens.spacing.medium

    // 1. Available Components (Drag directly onto the live taskbar, or click to add)
    StudioCard {
        Layout.topMargin: 2
        title: root.isRemovingOverTray
            ? qsTr("Drop to Remove")
            : (root.barItemDragging ? qsTr("Drop Here to Remove") : qsTr("Components"))
        icon: root.barItemDragging ? (root.isRemovingOverTray ? "delete" : "remove_circle") : "apps"
        contentSpacing: root.Tokens.spacing.small

        headerAccessory: [
            IconTextButton {
                visible: !root.barItemDragging
                icon: "restart_alt"
                text: qsTr("Reset")
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                horizontalPadding: root.Tokens.padding.small + 3
                verticalPadding: root.Tokens.padding.extraSmall + 2
                inactiveColour: Colours.palette.errorContainer
                inactiveOnColour: Colours.palette.onErrorContainer
                activeColour: Colours.palette.error
                activeOnColour: Colours.palette.onError
                onClicked: root.resetBarEntries()
            }
        ]

        StyledRect {
            id: availableTray

            Layout.fillWidth: true
            implicitHeight: Math.max(46, Math.round(availFlow.implicitHeight + root.Tokens.padding.small * 2))
            radius: root.Tokens.rounding.large
            color: {
                if (root.isRemovingOverTray)
                    return Qt.alpha(Colours.palette.errorContainer, Colours.mode === ColoursImpl.Light ? 0.78 : 0.56);
                if (root.barItemDragging)
                    return Qt.alpha(Colours.palette.errorContainer, Colours.mode === ColoursImpl.Light ? 0.30 : 0.18);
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

                Repeater {
                    model: ScriptModel {
                        values: root.availableCatalog
                    }

                    delegate: Item {
                        id: availPill

                        required property var modelData
                        required property int index

                        readonly property bool isBeingDragged: Boolean(
                            root.hudHost?.isBarDragging
                            && root.hudHost?.barDragSourceType === "available"
                            && root.hudHost?.barDragCompId === availPill.modelData.id
                        )

                        implicitWidth: Math.round(availRow.implicitWidth + root.Tokens.padding.medium * 2 - 4)
                        implicitHeight: 30
                        width: implicitWidth
                        height: implicitHeight

                        StyledRect {
                            anchors.fill: parent
                            radius: root.Tokens.rounding.full
                            color: availMouse.containsMouse
                                ? Colours.palette.secondaryContainer
                                : Colours.tPalette.surfaceContainerHigh
                            opacity: availPill.isBeingDragged ? 0.25 : 1.0
                            scale: availPill.isBeingDragged ? 0.94 : (availMouse.pressed ? 0.95 : 1.0)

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
                                property bool dragStarted: false
                                property real pressX: 0
                                property real pressY: 0
                                property real grabX: 0
                                property real grabY: 0

                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: dragStarted ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                onPressed: mouse => {
                                    pressActive = true;
                                    dragStarted = false;
                                    root.hudHost?.setDragArmed?.(true);
                                    grabX = mouse.x;
                                    grabY = mouse.y;
                                    if (root.hudHost) {
                                        const pt = availMouse.mapToItem(root.hudHost, mouse.x, mouse.y);
                                        pressX = pt.x;
                                        pressY = pt.y;
                                    } else {
                                        pressX = mouse.x;
                                        pressY = mouse.y;
                                    }
                                }

                                Component.onDestruction: {
                                    if (pressActive || dragStarted) {
                                        pressActive = false;
                                        dragStarted = false;
                                        root.draggingItem = false;
                                        root.hudHost?.setDragArmed?.(false);
                                        root.hudHost?.cancelBarDrag?.();
                                    }
                                }

                                onPositionChanged: mouse => {
                                    if (!pressActive || !root.hudHost || typeof root.hudHost.beginBarDrag !== "function")
                                        return;
                                    const pt = availMouse.mapToItem(root.hudHost, mouse.x, mouse.y);
                                    if (!dragStarted) {
                                        if (Math.hypot(pt.x - pressX, pt.y - pressY) > 4) {
                                            root._frozenAvailable = root.liveAvailableCatalog.slice();
                                            dragStarted = true;
                                            root.draggingItem = true;
                                            const orig = availPill.mapToItem(root.hudHost, 0, 0);
                                            root.hudHost.beginBarDrag(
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
                                        root.hudHost.updateBarDrag(pt.x, pt.y);
                                    }
                                }

                                onReleased: mouse => {
                                    if (!pressActive)
                                        return;
                                    pressActive = false;
                                    root.hudHost?.setDragArmed?.(false);
                                    if (dragStarted && root.hudHost) {
                                        dragStarted = false;
                                        root.draggingItem = false;
                                        const pt = availMouse.mapToItem(root.hudHost, mouse.x, mouse.y);
                                        root.hudHost.updateBarDrag(pt.x, pt.y);
                                        root.hudHost.commitBarDrag();
                                    } else {
                                        root.addEntry(availPill.modelData.id);
                                    }
                                }

                                onCanceled: {
                                    pressActive = false;
                                    root.hudHost?.setDragArmed?.(false);
                                    if (dragStarted) {
                                        dragStarted = false;
                                        root.draggingItem = false;
                                        root.hudHost?.cancelBarDrag?.();
                                    }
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

        // Hidden/Disabled placed entries (only visible if any exist)
        Flow {
            visible: root.hiddenEntries.length > 0
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall + 2

            Repeater {
                model: root.hiddenEntries

                delegate: StyledRect {
                    id: hiddenChip

                    required property var modelData

                    width: Math.round(hidRow.implicitWidth + 16)
                    height: 26
                    radius: root.Tokens.rounding.full
                    color: Colours.tPalette.surfaceContainerHigh

                    RowLayout {
                        id: hidRow

                        anchors.centerIn: parent
                        spacing: 4

                        MaterialIcon {
                            text: "visibility_off"
                            fontStyle: root.Tokens.font.icon.size(13).build()
                            color: Colours.palette.onSurfaceVariant
                        }

                        StyledText {
                            text: root.labelFor(hiddenChip.modelData.id)
                            color: Colours.palette.onSurfaceVariant
                            font: root.Tokens.font.label.small
                        }

                        MaterialIcon {
                            text: "close"
                            fontStyle: root.Tokens.font.icon.size(12).build()
                            color: Colours.palette.error

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.removeEntry(hiddenChip.modelData.section, hiddenChip.modelData.index)
                            }
                        }
                    }

                    StateLayer {
                        radius: hiddenChip.radius
                        onClicked: root.toggleEntry(hiddenChip.modelData.section, hiddenChip.modelData.index)
                    }
                }
            }
        }
    }

    // 2. Edge & Style (Mini Visual Schematic Cards)
    StudioCard {
        title: qsTr("Edge & Style")
        icon: "tune"
        contentSpacing: root.Tokens.spacing.small + 2

        StudioSegmentedRow {
            compact: true
            options: root.edgeOptions
            currentKey: root.barPosition
            onSelected: key => root.setBarPosition(key)
        }

        // 4-Column Borderless Bar Style Schematic Cards
        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            Repeater {
                model: root.styleOptions

                delegate: BarStyleCard {
                    required property var modelData
                    styleKey: modelData.key
                    label: modelData.label
                    active: root.activeStyleKey === modelData.key
                    onClicked: root.setBarStyle(modelData.key)
                }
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
                checked: root.barPersistent
                onToggled: nextVal => root.setPersistent(nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "power_settings_new"
                label: qsTr("Power Hub")
                checked: root.powerHubEnabled
                onToggled: nextVal => root.setPowerHub(nextVal)
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: root.Tokens.padding.extraSmall
    }

    component BarStyleCard: StyledRect {
        id: sCard

        required property string styleKey
        required property string label
        property bool active: false

        signal clicked()

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        implicitHeight: 62
        radius: root.Tokens.rounding.large
        color: sCard.active
            ? Colours.palette.primaryContainer
            : (sState.containsMouse ? Colours.tPalette.surfaceContainerHighest : Colours.tPalette.surfaceContainerHigh)
        scale: sState.pressed ? 0.96 : 1.0

        Behavior on scale {
            Anim {
                type: Anim.FastSpatial
            }
        }

        StateLayer {
            id: sState

            radius: sCard.radius
            color: sCard.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
            onClicked: sCard.clicked()
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 6

            // Crisp Mini Bar Schematic
            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 58
                height: 16

                readonly property color pillCol: sCard.active ? Colours.palette.primary : Colours.palette.onSurfaceVariant

                // Classic (flush full-width strip)
                Rectangle {
                    visible: sCard.styleKey === "classic"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 10
                    radius: 2
                    color: parent.pillCol
                    opacity: sCard.active ? 0.92 : 0.45
                }

                // Unified (single floating capsule)
                Rectangle {
                    visible: sCard.styleKey === "unified"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 3
                    anchors.rightMargin: 3
                    height: 10
                    radius: 5
                    color: parent.pillCol
                    opacity: sCard.active ? 0.92 : 0.45
                }

                // Sections (3 floating section islands)
                Row {
                    visible: sCard.styleKey === "sections"
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle { width: 16; height: 10; radius: 5; color: parent.parent.pillCol; opacity: sCard.active ? 0.92 : 0.45 }
                    Rectangle { width: 14; height: 10; radius: 5; color: parent.parent.pillCol; opacity: sCard.active ? 0.92 : 0.45 }
                    Rectangle { width: 16; height: 10; radius: 5; color: parent.parent.pillCol; opacity: sCard.active ? 0.92 : 0.45 }
                }

                // Widgets (individual round pills)
                Row {
                    visible: sCard.styleKey === "widgets"
                    anchors.centerIn: parent
                    spacing: 3

                    Rectangle { width: 9; height: 9; radius: 4.5; color: parent.parent.pillCol; opacity: sCard.active ? 0.92 : 0.45 }
                    Rectangle { width: 12; height: 9; radius: 4.5; color: parent.parent.pillCol; opacity: sCard.active ? 0.92 : 0.45 }
                    Rectangle { width: 9; height: 9; radius: 4.5; color: parent.parent.pillCol; opacity: sCard.active ? 0.92 : 0.45 }
                    Rectangle { width: 9; height: 9; radius: 4.5; color: parent.parent.pillCol; opacity: sCard.active ? 0.92 : 0.45 }
                    Rectangle { width: 9; height: 9; radius: 4.5; color: parent.parent.pillCol; opacity: sCard.active ? 0.92 : 0.45 }
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: sCard.label
                color: sCard.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                font: root.Tokens.font.label.builders.small.weight(sCard.active ? Font.DemiBold : Font.Medium).build()
            }
        }
    }
}
