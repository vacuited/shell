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

    function setNotchProp(propKey: string, value: var): void {
        const target = notchTarget(propKey);
        if (propKey in target.notch) {
            target.notch[propKey] = value;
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
        setNotchProp("placement", placementMode);
    }

    spacing: root.Tokens.spacing.medium

    // Master & Placement Row
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        StyledText {
            text: qsTr("Notch & Placement")
            font: root.Tokens.font.label.medium
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            EditChip {
                text: qsTr("Enabled")
                icon: "power_settings_new"
                active: root.notchEnabled
                onClicked: root.setNotchProp("enabled", !root.notchEnabled)
            }

            EditChip {
                text: qsTr("Auto Inline")
                icon: "align_horizontal_center"
                active: !root.embeddedInBar && root.notchPlacement === "auto"
                disabled: !root.notchEnabled
                onClicked: root.detachNotchFromBar("auto")
            }

            EditChip {
                text: qsTr("Always Below")
                icon: "vertical_align_top"
                active: !root.embeddedInBar && root.notchPlacement === "below"
                disabled: !root.notchEnabled
                onClicked: root.detachNotchFromBar("below")
            }

            EditChip {
                text: qsTr("In Taskbar")
                icon: "dock_to_bottom"
                active: root.embeddedInBar
                disabled: !root.notchEnabled
                onClicked: root.embedNotchInBar()
            }
        }
    }

    // Behaviour & Expand Row
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        StyledText {
            text: qsTr("Expand & Sizing")
            font: root.Tokens.font.label.medium
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            EditChip {
                text: qsTr("Hover")
                icon: "mouse"
                active: root.expandMode === "hover"
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("expandMode", "hover")
            }

            EditChip {
                text: qsTr("Click")
                icon: "touch_app"
                active: root.expandMode === "click"
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("expandMode", "click")
            }

            EditChip {
                text: qsTr("Off")
                icon: "block"
                active: root.expandMode === "none"
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("expandMode", "none")
            }

            EditChip {
                text: qsTr("Always Compact")
                icon: "compress"
                active: root.alwaysCompact
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("alwaysCompact", !root.alwaysCompact)
            }

            EditChip {
                text: qsTr("Compact w/ Windows")
                icon: "view_compact"
                active: root.compactWithWindows
                disabled: !root.notchEnabled || root.alwaysCompact
                onClicked: root.setNotchProp("compactWithWindows", !root.compactWithWindows)
            }
        }
    }

    // Live Activities / Modules Flow
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        StyledText {
            text: qsTr("Live Modules")
            font: root.Tokens.font.label.medium
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            EditChip {
                text: qsTr("Clock")
                icon: "schedule"
                active: root.showClock
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showClock", !root.showClock)
            }

            EditChip {
                text: qsTr("Music")
                icon: "music_note"
                active: root.showMusic
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showMusic", !root.showMusic)
            }

            EditChip {
                text: qsTr("Pomodoro")
                icon: "timer"
                active: root.showFocus
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showFocus", !root.showFocus)
            }

            EditChip {
                text: qsTr("Recording")
                icon: "screen_record"
                active: root.showRecording
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showRecording", !root.showRecording)
            }

            EditChip {
                text: qsTr("Mic Indicator")
                icon: "mic"
                active: root.showMic
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showMic", !root.showMic)
            }
        }
    }

    // Clock Sub-Options
    ColumnLayout {
        visible: root.showClock
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        StyledText {
            text: qsTr("Clock Options")
            font: root.Tokens.font.label.medium
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            EditChip {
                compact: true
                text: qsTr("Date")
                icon: "calendar_today"
                active: root.showDate
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showDate", !root.showDate)
            }

            EditChip {
                compact: true
                text: qsTr("Seconds")
                icon: "av_timer"
                active: root.showClockSeconds
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showClockSeconds", !root.showClockSeconds)
            }

            EditChip {
                compact: true
                text: qsTr("Stacked")
                icon: "view_agenda"
                active: root.clockLayout === "stacked"
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("clockLayout", "stacked")
            }

            EditChip {
                compact: true
                text: qsTr("Inline")
                icon: "view_column"
                active: root.clockLayout === "inline"
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("clockLayout", "inline")
            }
        }
    }

    // Quick Controls Flow
    ColumnLayout {
        visible: root.expandMode !== "none"
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        StyledText {
            text: qsTr("Quick Controls")
            font: root.Tokens.font.label.medium
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            EditChip {
                compact: true
                text: qsTr("Media Controls")
                icon: "play_circle"
                active: root.showMediaControls
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showMediaControls", !root.showMediaControls)
            }

            EditChip {
                compact: true
                text: qsTr("Focus Controls")
                icon: "timer"
                active: root.showFocusControls
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showFocusControls", !root.showFocusControls)
            }

            EditChip {
                compact: true
                text: qsTr("Recording Controls")
                icon: "stop_circle"
                active: root.showRecordingControls
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showRecordingControls", !root.showRecordingControls)
            }

            EditChip {
                compact: true
                text: qsTr("Mic Controls")
                icon: "mic_off"
                active: root.showMicControls
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showMicControls", !root.showMicControls)
            }
        }
    }

    // Title Options Row
    ColumnLayout {
        visible: root.showMusic
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        StyledText {
            text: qsTr("Title Options")
            font: root.Tokens.font.label.medium
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            EditChip {
                compact: true
                text: qsTr("Show Artist")
                icon: "person"
                active: root.showArtist
                disabled: !root.notchEnabled
                onClicked: root.setNotchProp("showArtist", !root.showArtist)
            }

            EditChip {
                compact: true
                text: qsTr("Artist First")
                icon: "swap_horiz"
                active: root.artistFirst
                disabled: !root.notchEnabled || !root.showArtist
                onClicked: root.setNotchProp("artistFirst", !root.artistFirst)
            }

            // Compact maxTitleWidth stepper pill (100..600 step 20)
            StyledRect {
                implicitWidth: Math.round(stepperRow.implicitWidth + root.Tokens.padding.small * 2)
                implicitHeight: 28
                radius: root.Tokens.rounding.full
                color: Colours.tPalette.surfaceContainerHigh
                border.width: 1
                border.color: Colours.palette.outlineVariant
                opacity: root.notchEnabled ? 1.0 : 0.45

                RowLayout {
                    id: stepperRow

                    anchors.centerIn: parent
                    spacing: root.Tokens.spacing.extraSmall

                    StepperBtn {
                        iconName: "remove"
                        disabled: !root.notchEnabled || root.maxTitleWidth <= 100
                        onClicked: root.setNotchProp("maxTitleWidth", Math.max(100, root.maxTitleWidth - 20))
                    }

                    StyledText {
                        text: root.maxTitleWidth + "px"
                        font: root.Tokens.font.mono.small
                        color: Colours.palette.onSurface
                        horizontalAlignment: Text.AlignHCenter
                        Layout.minimumWidth: 44
                    }

                    StepperBtn {
                        iconName: "add"
                        disabled: !root.notchEnabled || root.maxTitleWidth >= 600
                        onClicked: root.setNotchProp("maxTitleWidth", Math.min(600, root.maxTitleWidth + 20))
                    }
                }
            }
        }
    }

    component StepperBtn: StyledRect {
        id: sBtn

        required property string iconName
        property bool disabled: false

        signal clicked()

        implicitWidth: 22
        implicitHeight: 22
        radius: root.Tokens.rounding.full
        color: sState.containsMouse && !disabled
            ? Qt.alpha(Colours.palette.secondaryContainer, 0.85)
            : "transparent"
        opacity: disabled ? 0.3 : 1.0

        StateLayer {
            id: sState

            radius: sBtn.radius
            disabled: sBtn.disabled
            onClicked: sBtn.clicked()
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: sBtn.iconName
            fontStyle: root.Tokens.font.icon.small
            color: Colours.palette.onSurfaceVariant
        }
    }
}
