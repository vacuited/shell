pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.components.widgets
import qs.services

Item {
    id: root

    required property PopoutState popouts

    readonly property bool showRecCard: Recorder.running && (Config.notch.showRecordingControls ?? true)
    readonly property bool showMicCard: (Audio.micInUse ?? false) && (Config.notch.showMicControls ?? true)
    readonly property bool showFocusCard: FocusTimer.active && Config.notch.showFocusControls
    readonly property bool showMediaCard: Players.recentPlayer !== null && Config.notch.showMediaControls
    readonly property bool hasAnyControlCard: showRecCard || showMicCard || showFocusCard || showMediaCard

    readonly property bool micMuted: Audio.sourceMuted ?? false
    readonly property string micAppName: Audio.micAppName ?? ""
    readonly property color focusColour: FocusTimer.phase === "focus" ? Colours.palette.primary : Colours.palette.tertiary
    readonly property string clockDateFormat: (Config.notch.dateFormat && Config.notch.dateFormat.length > 0) ? Config.notch.dateFormat : "ddd d MMM"
    readonly property bool clockShowSeconds: Config.notch.showClockSeconds ?? false
    readonly property string timeDisplayText: clockShowSeconds
        ? `${Time.hourStr}:${Time.minuteStr}:${String(Time.seconds).padStart(2, "0")}`
        : `${Time.hourStr}:${Time.minuteStr}`

    function formatElapsed(sec: real): string {
        const total = Math.max(0, Math.floor(sec));
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        const s = (total % 60).toString().padStart(2, "0");
        if (h > 0)
            return `${h}:${m.toString().padStart(2, "0")}:${s}`;
        return `${m.toString().padStart(2, "0")}:${s}`;
    }

    function toggleMicMute(): void {
        if (typeof Audio.toggleSourceMute === "function") {
            Audio.toggleSourceMute();
        } else if (Audio.source?.ready && Audio.source?.audio) {
            Audio.source.audio.muted = !Audio.source.audio.muted;
        }
    }

    implicitWidth: 300
    implicitHeight: mainCol.implicitHeight
    width: implicitWidth

    ServiceRef {
        service: Recorder.running ? Recorder : null
    }

    ColumnLayout {
        id: mainCol

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.small

    // 1. Recording controls card
    StyledRect {
        visible: root.showRecCard
        Layout.fillWidth: true
        implicitHeight: recCol.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.surfaceContainer

        ColumnLayout {
            id: recCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.small

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                StyledRect {
                    radius: Tokens.rounding.full
                    color: Recorder.paused ? Colours.palette.tertiary : Colours.palette.error
                    implicitWidth: recBadgeText.implicitWidth + Tokens.padding.medium * 2
                    implicitHeight: recBadgeText.implicitHeight + Tokens.padding.extraSmall * 2

                    StyledText {
                        id: recBadgeText

                        anchors.centerIn: parent
                        text: Recorder.paused ? Tr.trCtx("PAUSED", "recording status") : Tr.trCtx("REC", "recording status")
                        color: Recorder.paused ? Colours.palette.onTertiary : Colours.palette.onError
                        font: Tokens.font.mono.builders.small.weight(Font.Bold).build()
                    }

                    SequentialAnimation on opacity {
                        running: root.showRecCard && !Recorder.paused && !GameMode.enabled
                        alwaysRunToEnd: true
                        loops: Animation.Infinite

                        Anim {
                            from: 1
                            to: 0.3
                            duration: Tokens.anim.durations.large
                            easing: Tokens.anim.emphasizedAccel
                        }
                        Anim {
                            from: 0.3
                            to: 1
                            duration: Tokens.anim.durations.extraLarge
                            easing: Tokens.anim.emphasizedDecel
                        }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.formatElapsed(Recorder.elapsed)
                    color: Colours.palette.onSurface
                    font: Tokens.font.title.small
                    elide: Text.ElideRight
                }
            }

            ButtonRow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                IconButton {
                    fillWidth: true
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    isToggle: true
                    checked: Recorder.paused
                    icon: Recorder.paused ? "play_arrow" : "pause"
                    onClicked: {
                        Recorder.togglePause();
                        internalChecked = Recorder.paused;
                    }
                }

                IconButton {
                    type: IconButton.Filled
                    isRound: true
                    shapeMorph: true
                    icon: "stop"
                    inactiveColour: Colours.palette.error
                    inactiveOnColour: Colours.palette.onError
                    onClicked: Recorder.stopRecording()
                }
            }
        }
    }

    // 2. Microphone indicator & mute toggle card
    StyledRect {
        visible: root.showMicCard
        Layout.fillWidth: true
        implicitHeight: micRow.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.surfaceContainer

        RowLayout {
            id: micRow

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.medium

            StyledRect {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 36
                implicitHeight: 36
                radius: Tokens.rounding.full
                color: root.micMuted ? Colours.palette.errorContainer : Colours.palette.tertiaryContainer

                MaterialIcon {
                    anchors.centerIn: parent
                    text: root.micMuted ? "mic_off" : "mic"
                    color: root.micMuted ? Colours.palette.onErrorContainer : Colours.palette.onTertiaryContainer
                    fontStyle: Tokens.font.icon.medium
                    fill: 1
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.micMuted ? Tr.tr("Microphone muted") : Tr.tr("Microphone active")
                    color: Colours.palette.onSurface
                    font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.micAppName !== "" ? root.micAppName : Tr.tr("Audio input in use")
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.label.small
                    elide: Text.ElideRight
                }
            }

            IconButton {
                Layout.alignment: Qt.AlignVCenter
                type: root.micMuted ? IconButton.Filled : IconButton.Tonal
                isRound: true
                shapeMorph: true
                icon: root.micMuted ? "mic_off" : "mic"
                inactiveColour: root.micMuted ? Colours.palette.error : Colours.palette.secondaryContainer
                inactiveOnColour: root.micMuted ? Colours.palette.onError : Colours.palette.onSecondaryContainer
                onClicked: root.toggleMicMute()
            }
        }
    }

    // 3. Focus Timer card
    StyledRect {
        visible: root.showFocusCard
        Layout.fillWidth: true
        implicitHeight: focusCol.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.surfaceContainer

        ColumnLayout {
            id: focusCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.small

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.medium

                CircularProgress {
                    Layout.alignment: Qt.AlignVCenter
                    implicitSize: 44
                    strokeWidth: 4
                    value: FocusTimer.progress
                    fgColour: root.focusColour
                    bgColour: Colours.palette.surfaceContainerHighest

                    Behavior on clampedVal {
                        Anim {}
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: FocusTimer.running ? FocusTimer.phaseIcon : "pause"
                        color: root.focusColour
                        fontStyle: Tokens.font.icon.medium
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: FocusTimer.display
                        color: Colours.palette.onSurface
                        font: Tokens.font.clock.size(Tokens.font.title.medium.pointSize).weight(Font.Bold).build()
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: FocusTimer.phase === "focus" && FocusTimer.subject !== ""
                            ? `${FocusTimer.phaseLabel} · ${FocusTimer.subject}`
                            : FocusTimer.phaseLabel
                        color: Colours.palette.onSurfaceVariant
                        font: Tokens.font.label.small
                        elide: Text.ElideRight
                    }
                }
            }

            ButtonRow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                IconButton {
                    fillWidth: true
                    icon: FocusTimer.running ? "pause" : "play_arrow"
                    type: IconButton.Filled
                    isRound: true
                    shapeMorph: true
                    checked: FocusTimer.running
                    onClicked: FocusTimer.toggle()
                }

                IconButton {
                    icon: "more_time"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    disabled: !FocusTimer.sessionActive || FocusTimer.isStopwatch
                    onClicked: FocusTimer.extend()
                }

                IconButton {
                    icon: FocusTimer.phase === "focus" ? "coffee" : "skip_next"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    onClicked: FocusTimer.skipPhase()
                }

                IconButton {
                    icon: "sell"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    visible: FocusTimer.phase === "focus" && GlobalConfig.focus.subjects.length > 0
                    onClicked: FocusTimer.cycleSubject()
                }

                IconButton {
                    icon: "restart_alt"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    onClicked: FocusTimer.reset()
                }
            }
        }
    }

    // 4. Media card
    StyledRect {
        visible: root.showMediaCard
        Layout.fillWidth: true
        implicitHeight: mediaCol.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.surfaceContainer

        ColumnLayout {
            id: mediaCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.small

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.medium

                CoverArt {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 48
                    source: Players.getArtUrl(Players.recentPlayer)
                    spinning: !GameMode.enabled && (Players.recentPlayer?.isPlaying ?? false)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: Players.recentPlayer?.trackTitle || Tr.tr("Unknown track")
                        color: Colours.palette.onSurface
                        font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        visible: (Players.recentPlayer?.trackArtist ?? "") !== ""
                        text: Players.recentPlayer?.trackArtist ?? ""
                        color: Colours.palette.onSurfaceVariant
                        font: Tokens.font.label.medium
                        elide: Text.ElideRight
                    }
                }
            }

            ButtonRow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                IconButton {
                    icon: "skip_previous"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    disabled: !(Players.recentPlayer?.canGoPrevious ?? false)
                    onClicked: Players.recentPlayer?.previous()
                }

                IconButton {
                    fillWidth: true
                    icon: (Players.recentPlayer?.isPlaying ?? false) ? "pause" : "play_arrow"
                    type: IconButton.Filled
                    isRound: true
                    shapeMorph: true
                    checked: Players.recentPlayer?.isPlaying ?? false
                    disabled: !(Players.recentPlayer?.canTogglePlaying ?? false)
                    onClicked: Players.recentPlayer?.togglePlaying()
                }

                IconButton {
                    icon: "skip_next"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    disabled: !(Players.recentPlayer?.canGoNext ?? false)
                    onClicked: Players.recentPlayer?.next()
                }
            }
        }
    }

    // 5. Fallback compact Clock/Date + Quick Focus Start
    StyledRect {
        visible: !root.hasAnyControlCard
        Layout.fillWidth: true
        implicitHeight: fallbackCol.implicitHeight + Tokens.padding.large * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.surfaceContainer

        ColumnLayout {
            id: fallbackCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.large
            spacing: Tokens.spacing.medium

            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 2

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Tokens.spacing.extraSmall

                    StyledText {
                        text: root.timeDisplayText
                        color: Colours.palette.primary
                        font: Tokens.font.clock.size(Tokens.font.headline.medium.pointSize).weight(Font.Bold).build()
                    }

                    StyledText {
                        visible: Units.twelveHourClock
                        Layout.alignment: Qt.AlignBottom
                        Layout.bottomMargin: 4
                        text: Time.amPmStr.toLowerCase()
                        color: Colours.palette.primary
                        font: Tokens.font.label.medium
                    }
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Time.format(root.clockDateFormat)
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.label.large
                }
            }

            IconTextButton {
                Layout.fillWidth: true
                type: IconTextButton.Tonal
                isRound: true
                icon: "timer"
                text: Tr.tr("Start focus session")
                onClicked: FocusTimer.toggle()
            }
        }
    }
    }
}
