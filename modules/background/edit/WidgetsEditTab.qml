pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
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
        { key: "glass", label: qsTr("Glass") },
        { key: "blur", label: qsTr("Blur") },
        { key: "frosted", label: qsTr("Frosted") },
        { key: "material", label: qsTr("Material") }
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

    function toggleBgBool(subObj: string, propKey: string): void {
        const target = targetForBgProp(subObj, propKey);
        target.background[subObj][propKey] = !root.effectiveBg[subObj][propKey];
        target.save();
    }

    function setSurfaceStyle(style: string): void {
        const target = targetForBgProp("desktopWidgets", "surfaceStyle");
        target.background.desktopWidgets.surfaceStyle = style;
        target.save();
    }

    function setWidgetScale(nextScale: real): void {
        const clamped = Math.max(0.70, Math.min(1.50, Math.round(nextScale * 20) / 20));
        const target = targetForBgProp("desktopWidgets", "scale");
        target.background.desktopWidgets.scale = clamped;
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

    spacing: Tokens.spacing.medium

    // Canvas controls
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small

        StyledText {
            text: qsTr("Canvas")
            color: Colours.palette.onSurfaceVariant
            font: root.Tokens.font.label.small
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            EditChip {
                text: qsTr("Desktop Clock")
                icon: "schedule"
                compact: true
                active: root.effectiveBg.desktopClock.enabled
                onClicked: root.toggleBgBool("desktopClock", "enabled")
            }

            EditChip {
                text: qsTr("Desktop Lyrics")
                icon: "lyrics"
                compact: true
                active: root.effectiveBg.desktopLyrics.enabled
                onClicked: root.toggleBgBool("desktopLyrics", "enabled")
            }

            EditChip {
                text: qsTr("Desktop Widgets")
                icon: "widgets"
                compact: true
                active: root.effectiveWidgets.enabled
                onClicked: root.toggleBgBool("desktopWidgets", "enabled")
            }

            EditChip {
                text: qsTr("Hide w/ Windows")
                icon: "visibility_off"
                compact: true
                active: root.effectiveWidgets.hideWithWindows
                onClicked: root.toggleBgBool("desktopWidgets", "hideWithWindows")
            }

            EditChip {
                text: qsTr("Reset Positions")
                icon: "restart_alt"
                compact: true
                danger: true
                onClicked: root.resetAllPositions()
            }
        }
    }

    // Style & Scale controls
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small

        StyledText {
            text: qsTr("Surface Style & Scale")
            color: Colours.palette.onSurfaceVariant
            font: root.Tokens.font.label.small
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            Flow {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: root.Tokens.spacing.small

                Repeater {
                    model: root.surfaceStyles

                    delegate: EditChip {
                        required property var modelData

                        text: modelData.label
                        compact: true
                        active: root.activeSurfaceStyle === modelData.key
                        onClicked: root.setSurfaceStyle(modelData.key)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: false
                Layout.alignment: Qt.AlignVCenter
                spacing: root.Tokens.spacing.extraSmall

                EditChip {
                    icon: "remove"
                    compact: true
                    disabled: root.widgetScale <= 0.701
                    onClicked: root.setWidgetScale(root.widgetScale - 0.05)
                }

                EditChip {
                    text: root.widgetScale.toFixed(2) + "×"
                    compact: true
                    active: Math.abs(root.widgetScale - 1.0) > 0.005
                    onClicked: root.setWidgetScale(1.0)
                }

                EditChip {
                    icon: "add"
                    compact: true
                    disabled: root.widgetScale >= 1.499
                    onClicked: root.setWidgetScale(root.widgetScale + 0.05)
                }
            }
        }
    }

    // Add / Toggle Desktop Widgets Gallery
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            StyledText {
                text: qsTr("Add or Toggle Widgets")
                color: Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.small
            }

            Item {
                Layout.fillWidth: true
            }

            StyledText {
                text: qsTr("%1 active").arg(root.totalActiveWidgets)
                color: Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.small
            }
        }

        Flow {
            id: galleryFlow

            readonly property int cols: Math.max(2, Math.floor((width + spacing) / 146))
            readonly property int tileWidth: Math.max(110, Math.floor((width - spacing * (cols - 1)) / cols))

            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            Repeater {
                model: root.widgetTypes

                delegate: StyledRect {
                    id: tile

                    required property string modelData

                    readonly property var meta: WidgetMetrics.metaFor(modelData)
                    readonly property bool isMulti: WidgetMetrics.isMultiInstance(modelData)
                    readonly property int activeCount: root.enabledCountByType[modelData] ?? 0
                    readonly property bool isActive: activeCount > 0
                    readonly property color tileFg: isActive
                        ? Colours.palette.onPrimaryContainer
                        : Colours.palette.onSurface

                    width: galleryFlow.tileWidth
                    height: 46
                    radius: root.Tokens.rounding.large
                    color: isActive
                        ? Colours.palette.primaryContainer
                        : Colours.palette.surfaceContainerHigh
                    border.width: isActive ? 0 : 1
                    border.color: Qt.alpha(Colours.palette.outlineVariant, 0.45)
                    clip: true

                    StateLayer {
                        color: tile.tileFg
                        onClicked: root.activateOrToggleWidget(tile.modelData)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.Tokens.padding.medium
                        anchors.rightMargin: root.Tokens.padding.small + 2
                        spacing: root.Tokens.spacing.small

                        MaterialIcon {
                            text: tile.meta.icon
                            fill: tile.isActive ? 1 : 0
                            color: tile.tileFg
                            fontStyle: root.Tokens.font.icon.small
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0

                            StyledText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: tile.meta.label
                                color: tile.tileFg
                                font: root.Tokens.font.label.medium
                                elide: Text.ElideRight
                            }

                            StyledText {
                                visible: tile.isMulti
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: tile.activeCount > 0
                                    ? qsTr("%1 · + Add").arg(tile.activeCount)
                                    : qsTr("+ Add")
                                color: tile.isActive
                                    ? Qt.alpha(Colours.palette.onPrimaryContainer, 0.8)
                                    : Colours.palette.onSurfaceVariant
                                font: root.Tokens.font.label.small
                                elide: Text.ElideRight
                            }
                        }

                        MaterialIcon {
                            visible: tile.isMulti || tile.isActive
                            text: tile.isMulti ? "add" : "check_circle"
                            fill: tile.isMulti ? 0 : 1
                            color: tile.tileFg
                            fontStyle: root.Tokens.font.icon.small
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }
            }
        }
    }
}
