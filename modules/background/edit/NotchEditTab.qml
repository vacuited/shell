pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

ColumnLayout {
    id: root

    property string screenName: ""

    readonly property string resolvedScreen: root.screenName !== "" ? root.screenName : (Config.screen || "")
    readonly property var scrCfg: resolvedScreen !== "" ? GlobalConfig.forScreen(resolvedScreen) : null
    readonly property var viewCfg: scrCfg ?? GlobalConfig

    readonly property bool notchEnabled: root.viewCfg.notch.enabled ?? true
    readonly property string notchPlacement: root.viewCfg.notch.placement ?? "auto"
    readonly property string expandMode: root.viewCfg.notch.expandMode ?? "hover"
    readonly property bool alwaysCompact: root.viewCfg.notch.alwaysCompact ?? false
    readonly property bool compactWithWindows: root.viewCfg.notch.compactWithWindows ?? true
    readonly property bool showClock: root.viewCfg.notch.showClock ?? false
    readonly property bool showMusic: root.viewCfg.notch.showMusic ?? true
    readonly property bool showFocus: root.viewCfg.notch.showFocus ?? true
    readonly property bool showRecording: root.viewCfg.notch.showRecording ?? true
    readonly property bool showMic: root.viewCfg.notch.showMic ?? true
    readonly property bool showDate: root.viewCfg.notch.showDate ?? true
    readonly property bool showClockSeconds: root.viewCfg.notch.showClockSeconds ?? false
    readonly property string clockLayout: root.viewCfg.notch.clockLayout ?? "stacked"
    readonly property bool showMediaControls: root.viewCfg.notch.showMediaControls ?? true
    readonly property bool showFocusControls: root.viewCfg.notch.showFocusControls ?? true
    readonly property bool showRecordingControls: root.viewCfg.notch.showRecordingControls ?? true
    readonly property bool showMicControls: root.viewCfg.notch.showMicControls ?? true
    readonly property bool showArtist: root.viewCfg.notch.showArtist ?? true
    readonly property bool artistFirst: root.viewCfg.notch.artistFirst ?? true
    readonly property int maxTitleWidth: Math.round(root.viewCfg.notch.maxTitleWidth ?? 260)

    readonly property var expandOptions: [
        { key: "hover", label: qsTr("Hover"), icon: "mouse" },
        { key: "click", label: qsTr("Click"), icon: "touch_app" },
        { key: "none", label: qsTr("Off"), icon: "block" }
    ]

    readonly property var clockLayoutOptions: [
        { key: "stacked", label: qsTr("Stacked"), icon: "view_agenda" },
        { key: "inline", label: qsTr("Inline"), icon: "view_column" }
    ]

    readonly property bool embeddedInBar: {
        const entries = root.viewCfg.bar.entries;
        const secs = [entries.start.values, entries.center.values, entries.end.values];
        for (let s = 0; s < secs.length; s++) {
            const list = secs[s];
            for (let i = 0; i < list.length; i++) {
                if (list[i].id === "notch" && list[i].enabled)
                    return true;
            }
        }
        return false;
    }

    function hasEmbeddedNotch(): bool {
        return root.embeddedInBar;
    }

    function notchTarget(propKey: string): var {
        if (root.scrCfg && root.scrCfg.notch.isOverride(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    function setNotchProp(propKey: string, value: var, commit = true): void {
        const target = notchTarget(propKey);
        if (propKey in target.notch) {
            target.notch[propKey] = value;
            if (commit)
                target.save();
        }
    }

    function barSectionTarget(sec: string): var {
        if (root.scrCfg && root.scrCfg.bar.entries[sec].isOverride("values"))
            return root.scrCfg;
        return GlobalConfig;
    }

    function embedNotchInBar(): void {
        const secNames = ["start", "center", "end"];
        for (let s = 0; s < secNames.length; s++) {
            const sec = secNames[s];
            const target = barSectionTarget(sec);
            const list = target.bar.entries[sec];
            for (let i = 0; i < list.count; i++) {
                const entry = list.at(i);
                if (entry && entry.id === "notch") {
                    if (!entry.enabled) {
                        entry.enabled = true;
                        target.save();
                    }
                    return;
                }
            }
        }
        const centerTarget = barSectionTarget("center");
        centerTarget.bar.entries.center.insert({ id: "notch", enabled: true });
        centerTarget.save();
    }

    function detachNotchFromBar(placementMode: string): void {
        const secNames = ["start", "center", "end"];
        for (let s = 0; s < secNames.length; s++) {
            const sec = secNames[s];
            const target = barSectionTarget(sec);
            const list = target.bar.entries[sec];
            let changed = false;
            for (let i = list.count - 1; i >= 0; i--) {
                const entry = list.at(i);
                if (entry && entry.id === "notch") {
                    list.remove(i);
                    changed = true;
                }
            }
            if (changed)
                target.save();
        }
        setNotchProp("placement", placementMode, true);
    }

    spacing: root.Tokens.spacing.medium

    // 1. Master Switch & Expressive Placement Mode Cards
    StudioCard {
        Layout.topMargin: 2
        title: qsTr("Placement Mode")
        subtitle: qsTr("Choose how the Dynamic Notch integrates with your desktop")
        icon: "graphic_eq"

        StudioSwitchTile {
            compact: true
            icon: "power_settings_new"
            label: qsTr("Dynamic Notch")
            sublabel: qsTr("Show live activities pill & quick controls")
            checked: root.notchEnabled
            onToggled: nextVal => root.setNotchProp("enabled", nextVal)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            PlacementCard {
                title: qsTr("Auto Inline")
                subtitle: qsTr("Blends into top bar")
                icon: "align_horizontal_center"
                active: !root.embeddedInBar && root.notchPlacement === "auto"
                disabled: !root.notchEnabled
                onClicked: root.detachNotchFromBar("auto")
            }

            PlacementCard {
                title: qsTr("Always Below")
                subtitle: qsTr("Floats under top edge")
                icon: "vertical_align_top"
                active: !root.embeddedInBar && root.notchPlacement === "below"
                disabled: !root.notchEnabled
                onClicked: root.detachNotchFromBar("below")
            }

            PlacementCard {
                title: qsTr("In Taskbar")
                subtitle: qsTr("Pinned bar module")
                icon: "dock_to_bottom"
                active: root.embeddedInBar
                disabled: !root.notchEnabled
                onClicked: root.embedNotchInBar()
            }
        }
    }

    // 2. Expand Mode & Compact Behavior
    StudioCard {
        title: qsTr("Expand & Compactness")
        icon: "touch_app"
        contentSpacing: root.Tokens.spacing.small + 2

        StudioSegmentedRow {
            options: root.expandOptions
            currentKey: root.expandMode
            disabled: !root.notchEnabled
            onSelected: key => root.setNotchProp("expandMode", key)
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: root.Tokens.spacing.small
            rowSpacing: root.Tokens.spacing.small

            StudioSwitchTile {
                compact: true
                icon: "compress"
                label: qsTr("Always Compact")
                sublabel: qsTr("Keep pill minimal")
                checked: root.alwaysCompact
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("alwaysCompact", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "view_compact"
                label: qsTr("Compact w/ Apps")
                sublabel: qsTr("Shrink when tiled")
                checked: root.compactWithWindows
                disabled: !root.notchEnabled || root.alwaysCompact
                onToggled: nextVal => root.setNotchProp("compactWithWindows", nextVal)
            }
        }
    }

    // 3. Live Activities Modules
    StudioCard {
        title: qsTr("Live Activities")
        icon: "sensors"
        contentSpacing: root.Tokens.spacing.small + 2

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: root.Tokens.spacing.small
            rowSpacing: root.Tokens.spacing.small

            StudioSwitchTile {
                compact: true
                icon: "schedule"
                label: qsTr("Clock")
                sublabel: qsTr("Time & optional date")
                checked: root.showClock
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showClock", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "music_note"
                label: qsTr("Music")
                sublabel: qsTr("Now playing & spectrum")
                checked: root.showMusic
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showMusic", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "timer"
                label: qsTr("Pomodoro")
                sublabel: qsTr("Active focus session")
                checked: root.showFocus
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showFocus", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "screen_record"
                label: qsTr("Recording")
                sublabel: qsTr("Live capture timer")
                checked: root.showRecording
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showRecording", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "mic"
                label: qsTr("Mic Indicator")
                sublabel: qsTr("Active voice input")
                checked: root.showMic
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showMic", nextVal)
            }
        }

        // Clock sub-options when Clock is enabled
        ColumnLayout {
            visible: root.showClock
            Layout.fillWidth: true
            Layout.topMargin: root.Tokens.spacing.extraSmall
            spacing: root.Tokens.spacing.small

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: root.Tokens.spacing.small
                rowSpacing: root.Tokens.spacing.small

                StudioSwitchTile {
                    compact: true
                    icon: "calendar_today"
                    label: qsTr("Show Date")
                    checked: root.showDate
                    disabled: !root.notchEnabled
                    onToggled: nextVal => root.setNotchProp("showDate", nextVal)
                }

                StudioSwitchTile {
                    compact: true
                    icon: "av_timer"
                    label: qsTr("Show Seconds")
                    checked: root.showClockSeconds
                    disabled: !root.notchEnabled
                    onToggled: nextVal => root.setNotchProp("showClockSeconds", nextVal)
                }
            }

            StudioSegmentedRow {
                compact: true
                options: root.clockLayoutOptions
                currentKey: root.clockLayout
                disabled: !root.notchEnabled
                onSelected: key => root.setNotchProp("clockLayout", key)
            }
        }
    }

    // 4. Quick Controls & Media Title Slider
    StudioCard {
        visible: root.expandMode !== "none" || root.showMusic
        title: qsTr("Quick Controls & Title")
        icon: "tune"
        contentSpacing: root.Tokens.spacing.small + 2

        GridLayout {
            visible: root.expandMode !== "none"
            Layout.fillWidth: true
            columns: 2
            columnSpacing: root.Tokens.spacing.small
            rowSpacing: root.Tokens.spacing.small

            StudioSwitchTile {
                compact: true
                icon: "play_circle"
                label: qsTr("Media Controls")
                checked: root.showMediaControls
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showMediaControls", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "timer"
                label: qsTr("Focus Controls")
                checked: root.showFocusControls
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showFocusControls", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "stop_circle"
                label: qsTr("Recording Controls")
                checked: root.showRecordingControls
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showRecordingControls", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "mic_off"
                label: qsTr("Mic Controls")
                checked: root.showMicControls
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("showMicControls", nextVal)
            }
        }

        ColumnLayout {
            visible: root.showMusic
            Layout.fillWidth: true
            Layout.topMargin: root.expandMode !== "none" ? root.Tokens.spacing.extraSmall : 0
            spacing: root.Tokens.spacing.small + 2

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: root.Tokens.spacing.small
                rowSpacing: root.Tokens.spacing.small

                StudioSwitchTile {
                    compact: true
                    icon: "person"
                    label: qsTr("Show Artist")
                    checked: root.showArtist
                    disabled: !root.notchEnabled
                    onToggled: nextVal => root.setNotchProp("showArtist", nextVal)
                }

                StudioSwitchTile {
                    compact: true
                    icon: "swap_horiz"
                    label: qsTr("Artist First")
                    checked: root.artistFirst
                    disabled: !root.notchEnabled || !root.showArtist
                    onToggled: nextVal => root.setNotchProp("artistFirst", nextVal)
                }
            }

            StudioSliderRow {
                icon: "short_text"
                label: qsTr("Max Title Width")
                value: root.maxTitleWidth
                minVal: 100
                maxVal: 600
                step: 20
                defaultVal: 260
                hasDefault: true
                disabled: !root.notchEnabled
                valueText: root.maxTitleWidth + "px"
                onValueEdited: (nextVal, commit) => root.setNotchProp("maxTitleWidth", Math.round(nextVal), commit)
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: root.Tokens.padding.medium
    }

    component PlacementCard: StyledRect {
        id: card

        required property string title
        required property string subtitle
        required property string icon
        property bool active: false
        property bool disabled: false

        signal clicked()

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        implicitHeight: Math.max(92, Math.round(cardCol.implicitHeight + root.Tokens.padding.medium * 2))
        radius: root.Tokens.rounding.large
        color: card.active
            ? Colours.palette.primaryContainer
            : ((cardState.containsMouse && !card.disabled) ? Colours.tPalette.surfaceContainerHighest : Colours.tPalette.surfaceContainerHigh)
        opacity: card.disabled ? 0.45 : 1.0
        scale: cardState.pressed ? 0.96 : ((cardState.containsMouse && !card.disabled) ? 1.015 : 1.0)
        clip: true

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        Behavior on scale {
            Anim {
                type: Anim.DefaultSpatial
            }
        }

        StateLayer {
            id: cardState

            disabled: card.disabled
            radius: card.radius
            color: card.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
            onClicked: card.clicked()
        }

        ColumnLayout {
            id: cardCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: root.Tokens.padding.medium
            anchors.rightMargin: root.Tokens.padding.medium
            spacing: root.Tokens.spacing.small

            RowLayout {
                Layout.fillWidth: true
                spacing: root.Tokens.spacing.small

                StyledRect {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: root.Tokens.rounding.medium
                    color: card.active ? Colours.palette.primary : Colours.palette.secondaryContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: card.icon
                        fill: card.active ? 1 : 0
                        fontStyle: root.Tokens.font.icon.small
                        color: card.active ? Colours.palette.onPrimary : Colours.palette.onSecondaryContainer

                        Behavior on fill {
                            Anim {
                                type: Anim.DefaultEffects
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                MaterialIcon {
                    visible: card.active
                    text: "check_circle"
                    fill: 1
                    fontStyle: root.Tokens.font.icon.small
                    color: Colours.palette.onPrimaryContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: card.title
                    color: card.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                    font: root.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: card.subtitle
                    color: card.active
                        ? Qt.alpha(Colours.palette.onPrimaryContainer, 0.8)
                        : Colours.palette.onSurfaceVariant
                    font: root.Tokens.font.label.small
                    elide: Text.ElideRight
                }
            }
        }
    }
}
