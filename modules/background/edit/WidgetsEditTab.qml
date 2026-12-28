pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.modules.background.components

ColumnLayout {
    id: root

    property Item hudHost: null
    property string screenName: ""
    property string subView: "gallery" // "gallery" | "style"
    property string selectedCategory: "all"
    property bool draggingItem: false

    readonly property var effectiveConfig: root.screenName !== "" ? GlobalConfig.forScreen(root.screenName) : GlobalConfig
    readonly property var effectiveBg: effectiveConfig.background
    readonly property var effectiveWidgets: effectiveBg.desktopWidgets
    readonly property real widgetScale: Math.max(0.7, Math.min(1.5, Number(effectiveWidgets.scale ?? 1.0)))
    readonly property real widgetOpacity: Math.max(0.2, Math.min(1.0, Number(effectiveWidgets.opacity ?? 0.7)))
    readonly property string activeSurfaceStyle: String(effectiveWidgets.surfaceStyle || "glass")

    readonly property list<var> subViewOptions: [
        { key: "gallery", label: qsTr("Add Widgets"), icon: "widgets" },
        { key: "style", label: qsTr("Canvas & Style"), icon: "palette" }
    ]

    readonly property list<var> categories: [
        { key: "all", label: qsTr("All") },
        { key: "essentials", label: qsTr("Essentials") },
        { key: "focus", label: qsTr("Focus & Media") },
        { key: "system", label: qsTr("System") },
        { key: "custom", label: qsTr("Custom") }
    ]

    readonly property var categoryMap: ({
        essentials: ["atAGlance", "calendar", "weather", "weatherPill"],
        focus: ["timers", "countdown", "media", "todo", "notes"],
        system: ["resources", "battery", "usercard"],
        custom: ["customImage", "sticker", "customText"]
    })

    readonly property list<var> surfaceStyles: [
        { key: "glass", label: qsTr("Glass"), icon: "lens_blur" },
        { key: "blur", label: qsTr("Blur"), icon: "blur_on" },
        { key: "frosted", label: qsTr("Frosted"), icon: "gradient" },
        { key: "material", label: qsTr("Material"), icon: "layers" }
    ]

    readonly property list<string> allWidgetTypes: [
        "atAGlance",
        "calendar",
        "weather",
        "weatherPill",
        "timers",
        "countdown",
        "resources",
        "media",
        "todo",
        "notes",
        "usercard",
        "battery",
        "customImage",
        "sticker",
        "customText"
    ]

    readonly property var filteredWidgetTypes: {
        if (root.selectedCategory === "all")
            return root.allWidgetTypes;
        return root.categoryMap[root.selectedCategory] ?? root.allWidgetTypes;
    }

    readonly property var enabledCountByType: {
        const entries = root.effectiveWidgets.entries.values;
        const counts = {};
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i];
            if (!e)
                continue;
            const t = WidgetMetrics.normalizeType((e.type && e.type !== "") ? e.type : e.id);
            if (e.enabled)
                counts[t] = (counts[t] || 0) + 1;
        }
        return counts;
    }

    readonly property int totalActiveWidgets: {
        let total = 0;
        const counts = enabledCountByType;
        const keys = Object.keys(counts);
        for (let i = 0; i < keys.length; i++)
            total += counts[keys[i]];
        return total;
    }

    function useScreenEntriesOverride(): bool {
        if (root.screenName === "")
            return false;
        const scrCfg = GlobalConfig.forScreen(root.screenName);
        if (!scrCfg)
            return false;
        const entries = scrCfg.background.desktopWidgets.entries;
        if (entries.isOverride("values"))
            return true;
        const keys = ["id", "type", "enabled", "col", "row", "right", "x", "y", "style", "sizeMode", "options"];
        return entries.values.some(e => e && keys.some(k => e.isOverride(k)));
    }

    function entriesTargetConfig(): var {
        return useScreenEntriesOverride() ? GlobalConfig.forScreen(root.screenName) : GlobalConfig;
    }

    function targetForBgProp(subObj: string, propKey: string): var {
        if (root.screenName === "")
            return GlobalConfig;
        const scrCfg = GlobalConfig.forScreen(root.screenName);
        if (!scrCfg)
            return GlobalConfig;
        const node = scrCfg.background[subObj];
        return (node && node.isOverride(propKey)) ? scrCfg : GlobalConfig;
    }

    function targetForPosition(subObj: string): var {
        if (root.screenName === "")
            return GlobalConfig;
        const scrCfg = GlobalConfig.forScreen(root.screenName);
        if (!scrCfg)
            return GlobalConfig;
        const node = scrCfg.background[subObj];
        return (node && (node.isOverride("x") || node.isOverride("y"))) ? scrCfg : GlobalConfig;
    }

    function ensureDesktopWidgetsEnabled(): void {
        if (!root.effectiveWidgets.enabled) {
            const target = targetForBgProp("desktopWidgets", "enabled");
            target.background.desktopWidgets.enabled = true;
            target.save();
        }
    }

    function setBgBool(subObj: string, propKey: string, nextVal: bool): void {
        const target = targetForBgProp(subObj, propKey);
        target.background[subObj][propKey] = nextVal;
        target.save();
    }

    function setSurfaceStyle(style: string): void {
        const target = targetForBgProp("desktopWidgets", "surfaceStyle");
        target.background.desktopWidgets.surfaceStyle = style;
        target.save();
    }

    function setWidgetScale(nextScale: real, commit = true): void {
        const clamped = Math.max(0.70, Math.min(1.50, Math.round(nextScale * 20) / 20));
        const target = targetForBgProp("desktopWidgets", "scale");
        target.background.desktopWidgets.scale = clamped;
        if (commit)
            target.save();
    }

    function setWidgetOpacity(nextOp: real, commit = true): void {
        const clamped = Math.max(0.20, Math.min(1.00, Math.round(nextOp * 20) / 20));
        const target = targetForBgProp("desktopWidgets", "opacity");
        target.background.desktopWidgets.opacity = clamped;
        if (commit)
            target.save();
    }

    function resetAllPositions(): void {
        const entriesTarget = entriesTargetConfig();
        const list = entriesTarget.background.desktopWidgets.entries;
        for (let i = 0; i < list.values.length; i++) {
            const entry = list.at(i);
            entry.x = -1;
            entry.y = -1;
            entry.col = -1;
            entry.row = -1;
            entry.right = false;
        }
        entriesTarget.save();

        if (root.effectiveBg.desktopClock.x >= 0 || root.effectiveBg.desktopClock.y >= 0) {
            const clockTarget = targetForPosition("desktopClock");
            clockTarget.background.desktopClock.x = -1;
            clockTarget.background.desktopClock.y = -1;
            clockTarget.save();
        }

        if (root.effectiveBg.desktopLyrics.x >= 0 || root.effectiveBg.desktopLyrics.y >= 0) {
            const lyricsTarget = targetForPosition("desktopLyrics");
            lyricsTarget.background.desktopLyrics.x = -1;
            lyricsTarget.background.desktopLyrics.y = -1;
            lyricsTarget.save();
        }
    }

    function findEntryIndex(entries: var, type: string): int {
        for (let i = 0; i < entries.values.length; i++) {
            const e = entries.values[i];
            if (!e)
                continue;
            const norm = WidgetMetrics.normalizeType((e.type && e.type !== "") ? e.type : e.id);
            if (norm === type)
                return i;
        }
        return -1;
    }

    function activateOrToggleWidget(type: string): void {
        const target = entriesTargetConfig();
        const entries = target.background.desktopWidgets.entries;

        if (WidgetMetrics.isMultiInstance(type)) {
            let suffix = Date.now();
            while (entries.values.some(e => e && e.id === `${type}-${suffix}`))
                suffix++;
            entries.insert({
                id: `${type}-${suffix}`,
                type: type,
                enabled: true,
                sizeMode: WidgetMetrics.defaultSizeFor(type)
            });
            target.save();
            ensureDesktopWidgetsEnabled();
            return;
        }

        const existingIndex = findEntryIndex(entries, type);
        if (existingIndex >= 0) {
            const entry = entries.at(existingIndex);
            const nextEnabled = !entry.enabled;
            entry.enabled = nextEnabled;
            target.save();
            if (nextEnabled)
                ensureDesktopWidgetsEnabled();
        } else {
            entries.insert({
                id: type,
                type: type,
                enabled: true,
                sizeMode: WidgetMetrics.defaultSizeFor(type)
            });
            target.save();
            ensureDesktopWidgetsEnabled();
        }
    }

    function placeWidgetAt(type: string, dropX: real, dropY: real): bool {
        if (!type)
            return false;
        const normType = WidgetMetrics.normalizeType(type);
        const target = entriesTargetConfig();
        const entries = target.background.desktopWidgets.entries;
        const rx = Math.max(0, Math.round(dropX));
        const ry = Math.max(0, Math.round(dropY));

        if (WidgetMetrics.isMultiInstance(normType)) {
            let suffix = Date.now();
            while (entries.values.some(e => e && e.id === `${normType}-${suffix}`))
                suffix++;
            entries.insert({
                id: `${normType}-${suffix}`,
                type: normType,
                enabled: true,
                sizeMode: WidgetMetrics.defaultSizeFor(normType),
                x: rx,
                y: ry
            });
            target.save();
            ensureDesktopWidgetsEnabled();
            return true;
        }

        const existingIndex = findEntryIndex(entries, normType);
        if (existingIndex >= 0) {
            const entry = entries.at(existingIndex);
            entry.enabled = true;
            entry.x = rx;
            entry.y = ry;
            target.save();
            ensureDesktopWidgetsEnabled();
            return true;
        }

        entries.insert({
            id: normType,
            type: normType,
            enabled: true,
            sizeMode: WidgetMetrics.defaultSizeFor(normType),
            x: rx,
            y: ry
        });
        target.save();
        ensureDesktopWidgetsEnabled();
        return true;
    }

    spacing: root.Tokens.spacing.small + 2

    // Top Sub-View Switcher + Active Count Badge
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 2
        spacing: root.Tokens.spacing.small

        StudioSegmentedRow {
            compact: true
            options: root.subViewOptions
            currentKey: root.subView
            onSelected: key => root.subView = key
        }

        StyledRect {
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.round(activeCountLbl.implicitWidth + root.Tokens.padding.medium * 2 - 4)
            implicitHeight: 30
            radius: root.Tokens.rounding.full
            color: Colours.palette.primaryContainer

            StyledText {
                id: activeCountLbl

                anchors.centerIn: parent
                text: qsTr("%1 on").arg(root.totalActiveWidgets)
                color: Colours.palette.onPrimaryContainer
                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
            }
        }
    }

    // --- 1. GALLERY-FIRST VIEW (Drag onto desktop or click to toggle/add) ---
    ColumnLayout {
        visible: root.subView === "gallery"
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small + 2

        // Category Filter Pills
        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall + 2

            Repeater {
                model: root.categories

                delegate: StyledRect {
                    id: catChip

                    required property var modelData
                    readonly property bool active: root.selectedCategory === modelData.key

                    width: Math.round(catLbl.implicitWidth + root.Tokens.padding.medium * 2 - 4)
                    height: 28
                    radius: root.Tokens.rounding.full
                    color: active ? Colours.palette.secondaryContainer : Colours.tPalette.surfaceContainer

                    StyledText {
                        id: catLbl

                        anchors.centerIn: parent
                        text: catChip.modelData.label
                        color: catChip.active ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant
                        font: root.Tokens.font.label.builders.small.weight(catChip.active ? Font.DemiBold : Font.Medium).build()
                    }

                    StateLayer {
                        radius: catChip.radius
                        color: catChip.active ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface
                        onClicked: root.selectedCategory = catChip.modelData.key
                    }
                }
            }
        }

        // 3-Column Visual Preview Cards
        GridLayout {
            id: galleryGrid

            Layout.fillWidth: true
            columns: 3
            columnSpacing: root.Tokens.spacing.small
            rowSpacing: root.Tokens.spacing.small

            Repeater {
                model: root.filteredWidgetTypes

                delegate: StyledRect {
                    id: tile

                    required property string modelData

                    readonly property var meta: WidgetMetrics.metaFor(tile.modelData)
                    readonly property bool isMulti: WidgetMetrics.isMultiInstance(tile.modelData)
                    readonly property int activeCount: root.enabledCountByType[tile.modelData] ?? 0
                    readonly property bool isActive: tile.activeCount > 0
                    readonly property string defSize: String(tile.meta.defaultSize || "1x1")
                    readonly property bool isWide: defSize === "1x2" || defSize === "1x3"
                    readonly property bool isTall: defSize === "2x1"
                    readonly property bool isPill: tile.modelData === "weatherPill"
                    readonly property int badgeShapeEnum: WidgetMetrics.effectiveShapeKey(tile.modelData, defSize, "") === "Rounded"
                        ? -1
                        : WidgetMetrics.resolveShapeEnum(tile.meta.defaultShape, "Rounded")

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    implicitHeight: 92
                    radius: root.Tokens.rounding.large + 2
                    color: tile.isActive
                        ? Colours.palette.primaryContainer
                        : (tileMouse.containsMouse ? Colours.tPalette.surfaceContainerHighest : Colours.tPalette.surfaceContainer)
                    scale: tileMouse.pressed ? 0.96 : (tileMouse.containsMouse && !root.draggingItem ? 1.015 : 1.0)
                    clip: true

                    Behavior on scale {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    MouseArea {
                        id: tileMouse

                        property bool pressActive: false
                        property bool dragStarted: false
                        property real startX: 0
                        property real startY: 0

                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        acceptedButtons: Qt.LeftButton
                        cursorShape: dragStarted ? Qt.ClosedHandCursor : (root.hudHost ? Qt.OpenHandCursor : Qt.PointingHandCursor)

                        onPressed: mouse => {
                            pressActive = true;
                            dragStarted = false;
                            root.hudHost?.setDragArmed?.(true);
                            if (root.hudHost) {
                                const pt = tileMouse.mapToItem(root.hudHost, mouse.x, mouse.y);
                                startX = pt.x;
                                startY = pt.y;
                            } else {
                                startX = mouse.x;
                                startY = mouse.y;
                            }
                        }

                        onPositionChanged: mouse => {
                            if (!pressActive || !root.hudHost || typeof root.hudHost.beginWidgetDrag !== "function")
                                return;
                            const pt = tileMouse.mapToItem(root.hudHost, mouse.x, mouse.y);
                            if (!dragStarted) {
                                if (Math.hypot(pt.x - startX, pt.y - startY) > 8) {
                                    dragStarted = true;
                                    root.draggingItem = true;
                                    const gw = WidgetMetrics.widthFor(tile.defSize, root.widgetScale);
                                    const gh = WidgetMetrics.heightFor(tile.defSize, tile.modelData, root.widgetScale);
                                    root.hudHost.beginWidgetDrag(
                                        tile.modelData,
                                        tile.meta.label,
                                        tile.meta.icon,
                                        tile.badgeShapeEnum,
                                        gw,
                                        gh,
                                        pt.x,
                                        pt.y
                                    );
                                }
                            } else {
                                root.hudHost.updateWidgetDrag(pt.x, pt.y);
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
                                const pt = tileMouse.mapToItem(root.hudHost, mouse.x, mouse.y);
                                root.hudHost.commitWidgetDrag(pt.x, pt.y);
                            } else {
                                root.activateOrToggleWidget(tile.modelData);
                            }
                        }

                        onCanceled: {
                            pressActive = false;
                            root.hudHost?.setDragArmed?.(false);
                            if (dragStarted) {
                                dragStarted = false;
                                root.draggingItem = false;
                                root.hudHost?.cancelWidgetDrag?.();
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: root.Tokens.padding.small + 2
                        spacing: root.Tokens.spacing.extraSmall + 2

                        // Miniature Visual Preview Stage
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // 1x1 Shaped Preview Emblem
                            Item {
                                visible: !tile.isWide && !tile.isTall && !tile.isPill
                                anchors.centerIn: parent
                                width: 40
                                height: 40

                                MaterialShape {
                                    anchors.fill: parent
                                    visible: tile.badgeShapeEnum >= 0
                                    shape: tile.badgeShapeEnum >= 0 ? tile.badgeShapeEnum : MaterialShape.Circle
                                    color: tile.isActive ? Colours.palette.primary : Colours.palette.secondaryContainer
                                }

                                StyledRect {
                                    anchors.fill: parent
                                    visible: tile.badgeShapeEnum < 0
                                    radius: root.Tokens.rounding.medium
                                    color: tile.isActive ? Colours.palette.primary : Colours.palette.secondaryContainer
                                }

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: tile.meta.icon
                                    fill: tile.isActive ? 1 : 0
                                    fontStyle: root.Tokens.font.icon.small
                                    color: tile.isActive ? Colours.palette.onPrimary : Colours.palette.onSecondaryContainer
                                }
                            }

                            // Pill Preview (Weather Pill)
                            StyledRect {
                                visible: tile.isPill
                                anchors.centerIn: parent
                                width: 78
                                height: 28
                                radius: root.Tokens.rounding.full
                                color: tile.isActive ? Colours.palette.primary : Colours.palette.secondaryContainer

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    MaterialIcon {
                                        text: tile.meta.icon
                                        fill: tile.isActive ? 1 : 0
                                        fontStyle: root.Tokens.font.icon.size(14).build()
                                        color: tile.isActive ? Colours.palette.onPrimary : Colours.palette.onSecondaryContainer
                                    }

                                    Rectangle {
                                        width: 28
                                        height: 5
                                        radius: 3
                                        color: Qt.alpha(tile.isActive ? Colours.palette.onPrimary : Colours.palette.onSecondaryContainer, 0.55)
                                    }
                                }
                            }

                            // Wide Card Schematic (1x2 / 1x3)
                            StyledRect {
                                visible: tile.isWide && !tile.isPill
                                anchors.centerIn: parent
                                width: Math.min(parent.width - 10, 92)
                                height: 38
                                radius: root.Tokens.rounding.medium
                                color: tile.isActive
                                    ? Qt.alpha(Colours.palette.primary, 0.24)
                                    : Colours.tPalette.surfaceContainerHighest

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 7

                                    StyledRect {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: root.Tokens.rounding.small
                                        color: tile.isActive ? Colours.palette.primary : Colours.palette.secondaryContainer

                                        MaterialIcon {
                                            anchors.centerIn: parent
                                            text: tile.meta.icon
                                            fill: tile.isActive ? 1 : 0
                                            fontStyle: root.Tokens.font.icon.size(14).build()
                                            color: tile.isActive ? Colours.palette.onPrimary : Colours.palette.onSecondaryContainer
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Rectangle {
                                            width: parent.width * 0.85
                                            height: 5
                                            radius: 3
                                            color: Qt.alpha(tile.isActive ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant, 0.55)
                                        }

                                        Rectangle {
                                            width: parent.width * 0.55
                                            height: 4
                                            radius: 2
                                            color: Qt.alpha(tile.isActive ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant, 0.30)
                                        }
                                    }
                                }
                            }

                            // Tall Card Schematic (2x1)
                            StyledRect {
                                visible: tile.isTall
                                anchors.centerIn: parent
                                width: 48
                                height: 42
                                radius: root.Tokens.rounding.medium
                                color: tile.isActive
                                    ? Qt.alpha(Colours.palette.primary, 0.24)
                                    : Colours.tPalette.surfaceContainerHighest

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    spacing: 3

                                    MaterialIcon {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: tile.meta.icon
                                        fill: tile.isActive ? 1 : 0
                                        fontStyle: root.Tokens.font.icon.size(13).build()
                                        color: tile.isActive ? Colours.palette.primary : Colours.palette.onSecondaryContainer
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 4
                                        radius: 2
                                        color: Qt.alpha(tile.isActive ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant, 0.45)
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 4
                                        radius: 2
                                        color: Qt.alpha(tile.isActive ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant, 0.28)
                                    }
                                }
                            }

                            // Top-right status pill (✓ or + / ×N)
                            StyledRect {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                implicitWidth: tile.isMulti && tile.activeCount > 0 ? Math.round(statusRow.implicitWidth + 10) : 20
                                implicitHeight: 20
                                radius: root.Tokens.rounding.full
                                color: tile.isActive
                                    ? Colours.palette.primary
                                    : (tile.isMulti ? Colours.palette.secondaryContainer : Qt.alpha(Colours.palette.onSurface, 0.10))

                                Row {
                                    id: statusRow

                                    anchors.centerIn: parent
                                    spacing: 2

                                    StyledText {
                                        visible: tile.isMulti && tile.activeCount > 0
                                        text: String(tile.activeCount)
                                        color: Colours.palette.onPrimary
                                        font: root.Tokens.font.label.builders.small.weight(Font.Bold).build()
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    MaterialIcon {
                                        text: tile.isMulti ? "add" : (tile.isActive ? "check" : "add")
                                        fill: tile.isActive ? 1 : 0
                                        fontStyle: root.Tokens.font.icon.size(13).build()
                                        color: tile.isActive
                                            ? Colours.palette.onPrimary
                                            : (tile.isMulti ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }

                        // Compact Footer: Name + Size Tag
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            StyledText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: tile.meta.label
                                color: tile.isActive ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                                elide: Text.ElideRight
                            }

                            StyledText {
                                text: WidgetMetrics.formatSizeLabel(tile.defSize)
                                color: tile.isActive
                                    ? Qt.alpha(Colours.palette.onPrimaryContainer, 0.72)
                                    : Colours.palette.onSurfaceVariant
                                font: root.Tokens.font.mono.builders.small.weight(Font.Medium).build()
                            }
                        }
                    }
                }
            }
        }
    }

    // --- 2. CANVAS & STYLE VIEW ---
    ColumnLayout {
        visible: root.subView === "style"
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.medium

        StudioCard {
            title: qsTr("Canvas Layers")
            icon: "layers"

            headerAccessory: [
                IconTextButton {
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
                    onClicked: root.resetAllPositions()
                }
            ]

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: root.Tokens.spacing.small
                rowSpacing: root.Tokens.spacing.small

                StudioSwitchTile {
                    compact: true
                    icon: "schedule"
                    label: qsTr("Desktop Clock")
                    checked: root.effectiveBg.desktopClock.enabled
                    onToggled: nextVal => root.setBgBool("desktopClock", "enabled", nextVal)
                }

                StudioSwitchTile {
                    compact: true
                    icon: "lyrics"
                    label: qsTr("Desktop Lyrics")
                    checked: root.effectiveBg.desktopLyrics.enabled
                    onToggled: nextVal => root.setBgBool("desktopLyrics", "enabled", nextVal)
                }

                StudioSwitchTile {
                    compact: true
                    icon: "widgets"
                    label: qsTr("Desktop Widgets")
                    checked: root.effectiveWidgets.enabled
                    onToggled: nextVal => root.setBgBool("desktopWidgets", "enabled", nextVal)
                }

                StudioSwitchTile {
                    compact: true
                    icon: "visibility_off"
                    label: qsTr("Hide w/ Windows")
                    checked: root.effectiveWidgets.hideWithWindows
                    onToggled: nextVal => root.setBgBool("desktopWidgets", "hideWithWindows", nextVal)
                }
            }
        }

        StudioCard {
            title: qsTr("Surface & Scale")
            icon: "palette"
            contentSpacing: root.Tokens.spacing.small + 2

            StudioSegmentedRow {
                options: root.surfaceStyles
                currentKey: root.activeSurfaceStyle
                onSelected: key => root.setSurfaceStyle(key)
            }

            StudioSliderRow {
                icon: "aspect_ratio"
                label: qsTr("Widget Scale")
                value: root.widgetScale
                minVal: 0.70
                maxVal: 1.50
                step: 0.05
                defaultVal: 1.0
                hasDefault: true
                valueText: root.widgetScale.toFixed(2) + "×"
                onValueEdited: (nextVal, commit) => root.setWidgetScale(nextVal, commit)
            }

            StudioSliderRow {
                icon: "gradient"
                label: qsTr("Opacity")
                value: root.widgetOpacity
                minVal: 0.20
                maxVal: 1.00
                step: 0.05
                defaultVal: 0.70
                hasDefault: true
                valueText: Math.round(root.widgetOpacity * 100) + "%"
                onValueEdited: (nextVal, commit) => root.setWidgetOpacity(nextVal, commit)
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: root.Tokens.padding.extraSmall
    }
}
