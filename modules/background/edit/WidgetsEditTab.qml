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

    property string screenName: ""

    readonly property var effectiveConfig: root.screenName !== "" ? GlobalConfig.forScreen(root.screenName) : GlobalConfig
    readonly property var effectiveBg: effectiveConfig.background
    readonly property var effectiveWidgets: effectiveBg.desktopWidgets
    readonly property real widgetScale: Math.max(0.7, Math.min(1.5, Number(effectiveWidgets.scale ?? 1.0)))
    readonly property string activeSurfaceStyle: String(effectiveWidgets.surfaceStyle || "glass")

    readonly property list<var> surfaceStyles: [
        { key: "glass", label: qsTr("Glass"), icon: "lens_blur" },
        { key: "blur", label: qsTr("Blur"), icon: "blur_on" },
        { key: "frosted", label: qsTr("Frosted"), icon: "gradient" },
        { key: "material", label: qsTr("Material"), icon: "layers" }
    ]

    readonly property list<string> widgetTypes: [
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

        let existingIndex = -1;
        for (let i = 0; i < entries.values.length; i++) {
            const e = entries.values[i];
            if (!e)
                continue;
            const norm = WidgetMetrics.normalizeType((e.type && e.type !== "") ? e.type : e.id);
            if (norm === type) {
                existingIndex = i;
                break;
            }
        }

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

    spacing: root.Tokens.spacing.medium

    // 1. Canvas Layers Hero Card
    StudioCard {
        Layout.topMargin: 2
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

    // 2. Surface Style & Global Widget Scale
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
    }

    // 3. Rich 3-Column Visual Widget Cards Grid
    StudioCard {
        title: qsTr("Widget Gallery")
        icon: "widgets"

        headerAccessory: [
            StyledRect {
                implicitWidth: Math.round(activeCountLbl.implicitWidth + root.Tokens.padding.medium * 2)
                implicitHeight: 26
                radius: root.Tokens.rounding.full
                color: Colours.palette.primaryContainer

                StyledText {
                    id: activeCountLbl

                    anchors.centerIn: parent
                    text: qsTr("%1 active").arg(root.totalActiveWidgets)
                    color: Colours.palette.onPrimaryContainer
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                }
            }
        ]

        GridLayout {
            id: galleryGrid

            Layout.fillWidth: true
            columns: 3
            columnSpacing: root.Tokens.spacing.small
            rowSpacing: root.Tokens.spacing.small

            Repeater {
                model: root.widgetTypes

                delegate: StyledRect {
                    id: tile

                    required property string modelData

                    readonly property var meta: WidgetMetrics.metaFor(tile.modelData)
                    readonly property bool isMulti: WidgetMetrics.isMultiInstance(tile.modelData)
                    readonly property int activeCount: root.enabledCountByType[tile.modelData] ?? 0
                    readonly property bool isActive: tile.activeCount > 0
                    readonly property int badgeShapeEnum: WidgetMetrics.resolveShapeEnum(tile.meta.defaultShape, "Rounded")
                    readonly property string sizeTag: tile.isMulti
                        ? (tile.activeCount > 0 ? qsTr("%1 placed · Multi").arg(tile.activeCount) : qsTr("Multi"))
                        : WidgetMetrics.formatSizeLabel(tile.meta.defaultSize)

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    implicitHeight: 66
                    radius: root.Tokens.rounding.large
                    color: tile.isActive
                        ? Colours.palette.primaryContainer
                        : (tileState.containsMouse ? Colours.tPalette.surfaceContainerHighest : Colours.tPalette.surfaceContainerHigh)
                    scale: tileState.pressed ? 0.96 : (tileState.containsMouse ? 1.015 : 1.0)
                    clip: true

                    Behavior on scale {
                        Anim {
                            type: Anim.DefaultSpatial
                        }
                    }

                    StateLayer {
                        id: tileState

                        radius: tile.radius
                        color: tile.isActive ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                        onClicked: root.activateOrToggleWidget(tile.modelData)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.Tokens.padding.small + 2
                        anchors.rightMargin: root.Tokens.padding.small + 2
                        spacing: root.Tokens.spacing.small

                        Item {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            Layout.alignment: Qt.AlignVCenter

                            MaterialShape {
                                anchors.fill: parent
                                visible: tile.badgeShapeEnum >= 0
                                shape: tile.badgeShapeEnum >= 0 ? tile.badgeShapeEnum : MaterialShape.Circle
                                color: tile.isActive
                                    ? Colours.palette.primary
                                    : Colours.palette.secondaryContainer

                                Behavior on color {
                                    CAnim {}
                                }
                            }

                            StyledRect {
                                anchors.fill: parent
                                visible: tile.badgeShapeEnum < 0
                                radius: root.Tokens.rounding.medium
                                color: tile.isActive
                                    ? Colours.palette.primary
                                    : Colours.palette.secondaryContainer
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: tile.meta.icon
                                fill: tile.isActive ? 1 : 0
                                fontStyle: root.Tokens.font.icon.small
                                color: tile.isActive
                                    ? Colours.palette.onPrimary
                                    : Colours.palette.onSecondaryContainer

                                Behavior on fill {
                                    Anim {
                                        type: Anim.DefaultEffects
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1

                            StyledText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: tile.meta.label
                                color: tile.isActive ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                                font: root.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: tile.sizeTag
                                color: tile.isActive
                                    ? Qt.alpha(Colours.palette.onPrimaryContainer, 0.8)
                                    : Colours.palette.onSurfaceVariant
                                font: root.Tokens.font.label.small
                                elide: Text.ElideRight
                            }
                        }

                        StyledRect {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            Layout.alignment: Qt.AlignVCenter
                            radius: root.Tokens.rounding.full
                            color: tile.isActive
                                ? Colours.palette.primary
                                : (tile.isMulti
                                    ? Colours.palette.secondaryContainer
                                    : Qt.alpha(Colours.palette.onSurface, tileState.containsMouse ? 0.14 : 0.08))

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: tile.isMulti ? "add" : (tile.isActive ? "check" : "add")
                                fill: tile.isActive ? 1 : 0
                                fontStyle: root.Tokens.font.icon.small
                                color: tile.isActive
                                    ? Colours.palette.onPrimary
                                    : (tile.isMulti ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant)

                                Behavior on fill {
                                    Anim {
                                        type: Anim.DefaultEffects
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: root.Tokens.padding.medium
    }
}
