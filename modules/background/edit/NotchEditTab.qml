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
        if (String(root.viewCfg.notch.placement ?? "auto") === "below")
            setNotchProp("placement", "auto", true);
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

    // 1. Placement Schematic Cards + Master Switch
    StudioCard {
        Layout.topMargin: 2
        title: qsTr("Placement")
        icon: "graphic_eq"

        headerAccessory: [
            StyledSwitch {
                checked: root.notchEnabled
                cLayer: 2
                onToggled: root.setNotchProp("enabled", checked)
            }
        ]

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            PlacementCard {
                modeKey: "auto"
                title: qsTr("Auto Inline")
                active: !root.embeddedInBar && root.notchPlacement === "auto"
                disabled: !root.notchEnabled
                onClicked: root.detachNotchFromBar("auto")
            }

            PlacementCard {
                modeKey: "below"
                title: qsTr("Always Below")
                active: !root.embeddedInBar && root.notchPlacement === "below"
                disabled: !root.notchEnabled
                onClicked: root.detachNotchFromBar("below")
            }

            PlacementCard {
                modeKey: "bar"
                title: qsTr("In Taskbar")
                active: root.embeddedInBar
                disabled: !root.notchEnabled
                onClicked: root.embedNotchInBar()
            }
        }
    }

    // 2. Expand Mode & Compact Behavior
    StudioCard {
        title: qsTr("Expand")
        icon: "touch_app"
        contentSpacing: root.Tokens.spacing.small + 2

        StudioSegmentedRow {
            compact: true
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
                checked: root.alwaysCompact
                disabled: !root.notchEnabled
                onToggled: nextVal => root.setNotchProp("alwaysCompact", nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "view_compact"
                label: qsTr("Compact w/ Apps")
                checked: root.compactWithWindows
                disabled: !root.notchEnabled || root.alwaysCompact
                onToggled: nextVal => root.setNotchProp("compactWithWindows", nextVal)
            }
        }
    }

    // 3. Live Activities Chip Grid
    StudioCard {
        title: qsTr("Live Activities")
        icon: "sensors"
        contentSpacing: root.Tokens.spacing.small

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            ActivityChip {
                icon: "schedule"
                label: qsTr("Clock")
                active: root.showClock
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showClock", !root.showClock)
            }

            ActivityChip {
                icon: "music_note"
                label: qsTr("Music")
                active: root.showMusic
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showMusic", !root.showMusic)
            }

            ActivityChip {
                icon: "timer"
                label: qsTr("Pomodoro")
                active: root.showFocus
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showFocus", !root.showFocus)
            }

            ActivityChip {
                icon: "screen_record"
                label: qsTr("Recording")
                active: root.showRecording
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showRecording", !root.showRecording)
            }

            ActivityChip {
                icon: "mic"
                label: qsTr("Mic")
                active: root.showMic
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showMic", !root.showMic)
            }
        }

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

    // 4. Quick Controls & Media Title
    StudioCard {
        visible: root.expandMode !== "none" || root.showMusic
        title: qsTr("Controls & Title")
        icon: "tune"
        contentSpacing: root.Tokens.spacing.small + 2

        Flow {
            visible: root.expandMode !== "none"
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            ActivityChip {
                icon: "play_circle"
                label: qsTr("Media")
                active: root.showMediaControls
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showMediaControls", !root.showMediaControls)
            }

            ActivityChip {
                icon: "timer"
                label: qsTr("Focus")
                active: root.showFocusControls
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showFocusControls", !root.showFocusControls)
            }

            ActivityChip {
                icon: "stop_circle"
                label: qsTr("Recording")
                active: root.showRecordingControls
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showRecordingControls", !root.showRecordingControls)
            }

            ActivityChip {
                icon: "mic_off"
                label: qsTr("Mic")
                active: root.showMicControls
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showMicControls", !root.showMicControls)
            }
        }

        ColumnLayout {
            visible: root.showMusic
            Layout.fillWidth: true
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
        Layout.preferredHeight: root.Tokens.padding.extraSmall
    }

    component ActivityChip: StyledRect {
        id: aChip

        required property string icon
        required property string label
        property bool active: false
        property bool disabled: false

        signal clicked()

        width: Math.round(aRow.implicitWidth + root.Tokens.padding.medium * 2 - 4)
        height: 32
        radius: root.Tokens.rounding.full
        color: aChip.active
            ? Colours.palette.primaryContainer
            : Colours.tPalette.surfaceContainerHigh
        opacity: aChip.disabled ? 0.45 : 1.0
        scale: aState.pressed ? 0.96 : 1.0

        Behavior on scale {
            Anim {
                type: Anim.FastSpatial
            }
        }

        StateLayer {
            id: aState

            disabled: aChip.disabled
            radius: aChip.radius
            color: aChip.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
            onClicked: aChip.clicked()
        }

        RowLayout {
            id: aRow

            anchors.centerIn: parent
            spacing: 5

            MaterialIcon {
                text: aChip.icon
                fill: aChip.active ? 1 : 0
                fontStyle: root.Tokens.font.icon.small
                color: aChip.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant
            }

            StyledText {
                text: aChip.label
                color: aChip.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                font: root.Tokens.font.label.builders.small.weight(aChip.active ? Font.DemiBold : Font.Medium).build()
            }
        }
    }

    component PlacementCard: StyledRect {
        id: card

        required property string modeKey
        required property string title
        property bool active: false
        property bool disabled: false

        signal clicked()

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        implicitHeight: 74
        radius: root.Tokens.rounding.large
        color: card.active
            ? Colours.palette.primaryContainer
            : ((cardState.containsMouse && !card.disabled) ? Colours.tPalette.surfaceContainerHighest : Colours.tPalette.surfaceContainerHigh)
        opacity: card.disabled ? 0.45 : 1.0
        scale: cardState.pressed ? 0.96 : 1.0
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

        StateLayer {
            id: cardState

            disabled: card.disabled
            radius: card.radius
            color: card.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
            onClicked: card.clicked()
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 6

            // Crisp Mini Placement Schematic
            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 68
                height: 28

                readonly property color barCol: Qt.alpha(card.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant, 0.30)
                readonly property color notchCol: card.active ? Colours.palette.primary : Colours.palette.onSurfaceVariant

                // Screen edge frame
                StyledRect {
                    anchors.fill: parent
                    radius: 7
                    color: Qt.alpha(card.active ? Colours.palette.primary : Colours.palette.onSurface, 0.08)
                }

                // Auto Inline: left bar pill, center notch pill, right bar pill
                Row {
                    visible: card.modeKey === "auto"
                    anchors.top: parent.top
                    anchors.topMargin: 4
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Rectangle { width: 14; height: 6; radius: 3; color: parent.parent.barCol }
                    Rectangle { width: 22; height: 8; radius: 4; color: parent.parent.notchCol }
                    Rectangle { width: 14; height: 6; radius: 3; color: parent.parent.barCol }
                }

                // Always Below: full top bar strip + notch floating underneath
                Column {
                    visible: card.modeKey === "below"
                    anchors.top: parent.top
                    anchors.topMargin: 4
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Rectangle { width: 56; height: 6; radius: 3; color: parent.parent.barCol }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 24; height: 7; radius: 3.5; color: parent.parent.notchCol }
                }

                // In Taskbar: unified bar strip containing highlighted notch module
                Rectangle {
                    visible: card.modeKey === "bar"
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 56
                    height: 9
                    radius: 4.5
                    color: parent.barCol

                    Rectangle {
                        anchors.centerIn: parent
                        width: 22
                        height: 5
                        radius: 2.5
                        color: parent.parent.notchCol
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 4

                StyledText {
                    text: card.title
                    color: card.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                    font: root.Tokens.font.label.builders.small.weight(card.active ? Font.DemiBold : Font.Medium).build()
                }

                MaterialIcon {
                    visible: card.active
                    text: "check_circle"
                    fill: 1
                    fontStyle: root.Tokens.font.icon.size(13).build()
                    color: Colours.palette.onPrimaryContainer
                }
            }
        }
    }
}
