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

StyledRect {
    id: root

    required property var bar
    required property var popouts

    readonly property bool isHorizontal: bar.isHorizontal
    readonly property int barInner: Math.round(Tokens.sizes.bar.innerWidth)
    readonly property int maxContentHeight: Math.max(14, barInner - 6)
    readonly property int iconSize: Math.round(Math.max(14, Math.min(24, barInner - 12, maxContentHeight)))
    readonly property int coverSize: Math.round(Math.max(14, Math.min(24, barInner - 10, maxContentHeight)))
    readonly property int visHeight: Math.round(Math.max(12, Math.min(coverSize, barInner - 10)))
    readonly property int barCount: 5
    readonly property int visBarSpacing: 2
    readonly property int visWidth: Math.round(barCount * 3 + (barCount - 1) * visBarSpacing)

    readonly property bool live: !GameMode.enabled
    readonly property bool isPlaying: Players.recentPlayer?.isPlaying ?? false
    readonly property string trackTitle: Players.recentPlayer?.trackTitle ?? ""
    readonly property string trackArtist: Players.recentPlayer?.trackArtist ?? ""

    readonly property bool showClock: Config.notch.showClock
    readonly property bool showRecording: (Config.notch.showRecording ?? true) && Recorder.running
    readonly property bool showMic: (Config.notch.showMic ?? true) && (Audio.micInUse ?? false)
    readonly property bool showFocus: Config.notch.showFocus && FocusTimer.active
    readonly property bool showMedia: Config.notch.showMusic && Players.recentPlayer !== null
    readonly property bool hasActiveSection: showClock || showRecording || showMic || showFocus || showMedia

    readonly property bool clockShowDate: Config.notch.showDate ?? true
    readonly property bool clockShowSeconds: Config.notch.showClockSeconds ?? false
    readonly property string clockLayoutMode: Config.notch.clockLayout ?? "stacked"
    readonly property bool tightClockHeight: isHorizontal && barInner < Math.max(38, Math.round(38 * GlobalConfig.appearance.scale * GlobalConfig.appearance.font.scale))
    readonly property string effectiveClockLayout: (tightClockHeight && clockShowDate) ? "inline" : clockLayoutMode
    readonly property string clockDateFormat: (Config.notch.dateFormat && Config.notch.dateFormat.length > 0) ? Config.notch.dateFormat : "ddd d MMM"
    readonly property string timeDisplayText: clockShowSeconds
        ? `${Time.hourStr}:${Time.minuteStr}:${String(Time.seconds).padStart(2, "0")}`
        : `${Time.hourStr}:${Time.minuteStr}`

    readonly property bool hasAfterClock: showRecording || showMic || showFocus || showMedia
    readonly property bool hasAfterRecording: showMic || showFocus || showMedia
    readonly property bool hasAfterMic: showFocus || showMedia
    readonly property bool hasAfterFocus: showMedia

    readonly property color focusColour: FocusTimer.phase === "focus" ? Colours.palette.primary : Colours.palette.tertiary
    readonly property bool micMuted: Audio.sourceMuted ?? false

    property var spectrum: Array(barCount).fill(0.12)
    property real placeholderPhase: 0

    function formatElapsed(sec: real): string {
        const total = Math.max(0, Math.floor(sec));
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        const s = (total % 60).toString().padStart(2, "0");
        if (h > 0)
            return `${h}:${m.toString().padStart(2, "0")}:${s}`;
        return `${m.toString().padStart(2, "0")}:${s}`;
    }

    function sampleSpectrum(values: var, count: int): var {
        if (!values || values.length === 0)
            return Array(count).fill(0.12);
        const bars = [];
        const step = values.length / count;
        for (let i = 0; i < count; i++) {
            const start = Math.floor(i * step);
            const end = Math.max(start + 1, Math.floor((i + 1) * step));
            let peak = 0;
            for (let j = start; j < end && j < values.length; j++)
                peak = Math.max(peak, values[j]);
            bars.push(Math.max(0.12, Math.min(1.0, 0.12 + peak * 1.35)));
        }
        return bars;
    }

    function placeholderSpectrum(count: int): var {
        const bars = [];
        for (let i = 0; i < count; i++) {
            const envelope = 0.55 + 0.45 * (1 - Math.abs((i + 0.5) / count * 2 - 1));
            const wave = 0.5 + 0.32 * Math.sin(root.placeholderPhase * (1 + i * 0.19) + i * 1.7) + 0.18 * Math.sin(root.placeholderPhase * (2.2 + i * 0.11) + i * 0.7);
            bars.push(Math.max(0.12, Math.min(1.0, 0.18 + 0.55 * envelope * wave)));
        }
        return bars;
    }

    implicitWidth: isHorizontal ? (hLayout.implicitWidth + Tokens.padding.medium * 2) : barInner
    implicitHeight: isHorizontal ? barInner : (vLayout.implicitHeight + Tokens.padding.medium * 2)

    color: Colours.tPalette.surfaceContainer
    radius: Tokens.rounding.full

    ServiceRef {
        service: Recorder.running ? Recorder : null
    }

    ServiceRef {
        service: (root.isHorizontal && root.showMedia && root.isPlaying && root.live) ? Audio.cava : null
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                if (Players.recentPlayer?.canTogglePlaying)
                    Players.recentPlayer.togglePlaying();
                return;
            }

            if (Config.notch.expandMode === "click") {
                if (root.popouts.hasCurrent && root.popouts.currentName === "notch") {
                    root.popouts.hasCurrent = false;
                } else {
                    if (typeof root.bar.sectionIdFor === "function" && root.parent)
                        root.popouts.currentSection = root.bar.sectionIdFor(root.parent);
                    root.popouts.currentName = "notch";
                    root.popouts.currentCenter = root.isHorizontal
                        ? root.mapToItem(null, root.implicitWidth / 2, 0).x
                        : root.mapToItem(null, 0, root.implicitHeight / 2).y;
                    root.popouts.hasCurrent = true;
                }
            } else if (root.showMedia && Players.recentPlayer?.canTogglePlaying) {
                Players.recentPlayer.togglePlaying();
            } else if (root.showFocus) {
                FocusTimer.toggle();
            }
        }
    }

    // Horizontal single-row strip
    RowLayout {
        id: hLayout

        anchors.centerIn: parent
        height: Math.min(implicitHeight, root.barInner)
        visible: root.isHorizontal
        spacing: Tokens.spacing.small

        // Idle fallback when no Notch sections are active
        MaterialIcon {
            visible: !root.hasActiveSection
            Layout.alignment: Qt.AlignVCenter
            text: "dynamic_feed"
            color: Colours.palette.onSurfaceVariant
            opacity: 0.7
            fontStyle: root.barInner < 34 ? Tokens.font.icon.small : Tokens.font.icon.medium
            verticalAlignment: Text.AlignVCenter
        }

        // 1. Clock
        Item {
            id: hClockBox

            readonly property bool stacked: root.clockShowDate && root.effectiveClockLayout !== "inline"

            visible: root.showClock
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: stacked ? hClockStacked.implicitWidth : hClockInline.implicitWidth
            implicitHeight: Math.min(root.barInner, stacked ? hClockStacked.implicitHeight : hClockInline.implicitHeight)

            RowLayout {
                id: hClockInline

                visible: !hClockBox.stacked
                anchors.centerIn: parent
                spacing: Tokens.spacing.extraSmall

                RowLayout {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        text: root.timeDisplayText
                        color: Colours.palette.primary
                        font: root.barInner < 34
                            ? Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                            : Tokens.font.body.builders.small.weight(Font.DemiBold).build()
                        verticalAlignment: Text.AlignVCenter
                    }

                    StyledText {
                        visible: Units.twelveHourClock
                        Layout.alignment: Qt.AlignVCenter
                        text: Time.amPmStr.toLowerCase()
                        color: Colours.palette.primary
                        font: Tokens.font.label.small
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                StyledText {
                    visible: root.clockShowDate
                    Layout.alignment: Qt.AlignVCenter
                    text: "•"
                    color: Colours.palette.outlineVariant
                    font: Tokens.font.label.small
                    verticalAlignment: Text.AlignVCenter
                }

                StyledText {
                    visible: root.clockShowDate
                    Layout.alignment: Qt.AlignVCenter
                    text: Time.format(root.clockDateFormat)
                    color: Colours.palette.onSurfaceVariant
                    font: root.barInner < 34 ? Tokens.font.label.small : Tokens.font.label.medium
                    verticalAlignment: Text.AlignVCenter
                }
            }

            ColumnLayout {
                id: hClockStacked

                visible: hClockBox.stacked
                anchors.centerIn: parent
                spacing: -2

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                    spacing: 2

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        text: root.timeDisplayText
                        color: Colours.palette.primary
                        font: Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                        verticalAlignment: Text.AlignVCenter
                    }

                    StyledText {
                        visible: Units.twelveHourClock
                        Layout.alignment: Qt.AlignVCenter
                        text: Time.amPmStr.toLowerCase()
                        color: Colours.palette.primary
                        font: Tokens.font.label.small
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                    text: Time.format(root.clockDateFormat)
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.label.builders.small.scale(0.88).build()
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        HDivider {
            visible: root.showClock && root.hasAfterClock
        }

        // 2. Screen Recording
        RowLayout {
            visible: root.showRecording
            Layout.alignment: Qt.AlignVCenter
            spacing: Tokens.spacing.extraSmall

            Item {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 14
                implicitHeight: 14

                StyledRect {
                    visible: !Recorder.paused
                    anchors.centerIn: parent
                    implicitWidth: 8
                    implicitHeight: 8
                    radius: Tokens.rounding.full
                    color: Colours.palette.error

                    SequentialAnimation on opacity {
                        running: root.showRecording && !Recorder.paused && root.live && root.isHorizontal
                        alwaysRunToEnd: true
                        loops: Animation.Infinite

                        Anim {
                            from: 1
                            to: 0.25
                            duration: Tokens.anim.durations.large
                            easing: Tokens.anim.emphasizedAccel
                        }
                        Anim {
                            from: 0.25
                            to: 1
                            duration: Tokens.anim.durations.extraLarge
                            easing: Tokens.anim.emphasizedDecel
                        }
                    }
                }

                MaterialIcon {
                    visible: Recorder.paused
                    anchors.centerIn: parent
                    text: "pause"
                    color: Colours.palette.tertiary
                    fontStyle: Tokens.font.icon.size(14).build()
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                text: root.formatElapsed(Recorder.elapsed)
                color: Recorder.paused ? Colours.palette.tertiary : Colours.palette.error
                font: Tokens.font.mono.builders.small.weight(Font.DemiBold).build()
                verticalAlignment: Text.AlignVCenter
            }
        }

        HDivider {
            visible: root.showRecording && root.hasAfterRecording
        }

        // 3. Mic-in-use
        StyledRect {
            visible: root.showMic
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.round(root.iconSize)
            implicitHeight: Math.round(root.iconSize)
            radius: Tokens.rounding.full
            color: root.micMuted ? Colours.tPalette.surfaceContainerHigh : Colours.palette.errorContainer

            MaterialIcon {
                anchors.centerIn: parent
                text: root.micMuted ? "mic_off" : "mic"
                color: root.micMuted ? Colours.palette.onSurfaceVariant : Colours.palette.onErrorContainer
                fontStyle: Tokens.font.icon.size(Math.max(10, Math.min(13, root.iconSize - 6))).build()
                fill: root.micMuted ? 0 : 1
            }
        }

        HDivider {
            visible: root.showMic && root.hasAfterMic
        }

        // 4. Pomodoro
        RowLayout {
            visible: root.showFocus
            Layout.alignment: Qt.AlignVCenter
            spacing: Tokens.spacing.extraSmall

            CircularProgress {
                Layout.alignment: Qt.AlignVCenter
                implicitSize: root.iconSize
                strokeWidth: 2
                value: FocusTimer.progress
                fgColour: root.focusColour
                bgColour: Colours.palette.surfaceContainerHighest

                MaterialIcon {
                    anchors.centerIn: parent
                    text: FocusTimer.running ? FocusTimer.phaseIcon : "pause"
                    color: root.focusColour
                    fontStyle: Tokens.font.icon.size(Math.max(9, Math.min(11, root.iconSize - 8))).build()
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                text: FocusTimer.display
                color: FocusTimer.running ? root.focusColour : Colours.palette.onSurface
                font: root.barInner < 34
                    ? Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                    : Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                verticalAlignment: Text.AlignVCenter
            }
        }

        HDivider {
            visible: root.showFocus && root.hasAfterFocus
        }

        // 5. Media
        RowLayout {
            visible: root.showMedia
            Layout.alignment: Qt.AlignVCenter
            spacing: Tokens.spacing.small

            CoverArt {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: root.coverSize
                Layout.preferredHeight: root.coverSize
                implicitWidth: root.coverSize
                implicitHeight: root.coverSize
                source: Players.getArtUrl(Players.recentPlayer)
                spinning: root.live && root.isPlaying && root.isHorizontal
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: Math.min(Config.notch.maxTitleWidth, 160)
                Layout.maximumHeight: root.barInner - 2
                text: {
                    if (Config.notch.showArtist && root.trackArtist !== "" && root.trackTitle !== "") {
                        return Config.notch.artistFirst
                            ? `${root.trackArtist} - ${root.trackTitle}`
                            : `${root.trackTitle} - ${root.trackArtist}`;
                    }
                    return root.trackTitle || root.trackArtist || Tr.tr("Media");
                }
                color: Colours.palette.onSurface
                font: root.barInner < 34 ? Tokens.font.label.small : Tokens.font.label.medium
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }

            Item {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: root.visWidth
                Layout.preferredHeight: root.visHeight
                implicitWidth: root.visWidth
                implicitHeight: root.visHeight

                VisualiserBars {
                    id: visBars

                    anchors.fill: parent
                    mirrored: true
                    singleRow: true
                    values: root.spectrum
                    primaryColor: Colours.palette.primary
                    secondaryColor: Colours.palette.primary
                    rounding: Tokens.rounding.full
                    spacing: root.visBarSpacing
                    animationDuration: Tokens.anim.durations.expressiveDefaultEffects
                }

                Timer {
                    property real last: Date.now()

                    interval: 33
                    repeat: true
                    triggeredOnStart: true
                    running: root.isHorizontal && root.showMedia && ((root.live && root.isPlaying) || !visBars.settled)
                    onRunningChanged: last = Date.now()
                    onTriggered: {
                        const now = Date.now();
                        const dt = Math.min(0.25, (now - last) / 1000);
                        last = now;

                        if (root.live && root.isPlaying) {
                            const cavaVals = Audio.cava?.values;
                            let hasCava = false;
                            if (cavaVals && cavaVals.length > 0) {
                                for (let i = 0; i < cavaVals.length; i++) {
                                    if (cavaVals[i] > 0.02) {
                                        hasCava = true;
                                        break;
                                    }
                                }
                            }
                            if (hasCava) {
                                root.spectrum = root.sampleSpectrum(cavaVals, root.barCount);
                            } else {
                                root.placeholderPhase += dt * 4;
                                root.spectrum = root.placeholderSpectrum(root.barCount);
                            }
                        } else {
                            root.spectrum = Array(root.barCount).fill(0.12);
                        }

                        visBars.advance(dt);
                    }
                }
            }
        }
    }

    // Vertical compact column
    ColumnLayout {
        id: vLayout

        anchors.centerIn: parent
        visible: !root.isHorizontal
        spacing: Tokens.spacing.small

        MaterialIcon {
            visible: !root.hasActiveSection
            Layout.alignment: Qt.AlignHCenter
            text: "dynamic_feed"
            color: Colours.palette.onSurfaceVariant
            opacity: 0.7
            fontStyle: Tokens.font.icon.medium
        }

        // 1. Stacked Clock
        ColumnLayout {
            visible: root.showClock
            Layout.alignment: Qt.AlignHCenter
            spacing: -2

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Time.hourStr
                color: Colours.palette.primary
                font: Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Time.minuteStr
                color: Colours.palette.primary
                font: Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
            }
        }

        VDivider {
            visible: root.showClock && root.hasAfterClock
        }

        // 2. Recording dot / pause icon
        Item {
            visible: root.showRecording
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: root.iconSize
            implicitHeight: root.iconSize

            StyledRect {
                visible: !Recorder.paused
                anchors.centerIn: parent
                implicitWidth: 10
                implicitHeight: 10
                radius: Tokens.rounding.full
                color: Colours.palette.error

                SequentialAnimation on opacity {
                    running: root.showRecording && !Recorder.paused && root.live && !root.isHorizontal
                    alwaysRunToEnd: true
                    loops: Animation.Infinite

                    Anim {
                        from: 1
                        to: 0.25
                        duration: Tokens.anim.durations.large
                        easing: Tokens.anim.emphasizedAccel
                    }
                    Anim {
                        from: 0.25
                        to: 1
                        duration: Tokens.anim.durations.extraLarge
                        easing: Tokens.anim.emphasizedDecel
                    }
                }
            }

            MaterialIcon {
                visible: Recorder.paused
                anchors.centerIn: parent
                text: "pause"
                color: Colours.palette.tertiary
                fontStyle: Tokens.font.icon.small
            }
        }

        VDivider {
            visible: root.showRecording && root.hasAfterRecording
        }

        // 3. Mic badge
        StyledRect {
            visible: root.showMic
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Math.round(root.iconSize)
            implicitHeight: Math.round(root.iconSize)
            radius: Tokens.rounding.full
            color: root.micMuted ? Colours.tPalette.surfaceContainerHigh : Colours.palette.errorContainer

            MaterialIcon {
                anchors.centerIn: parent
                text: root.micMuted ? "mic_off" : "mic"
                color: root.micMuted ? Colours.palette.onSurfaceVariant : Colours.palette.onErrorContainer
                fontStyle: Tokens.font.icon.size(13).build()
                fill: root.micMuted ? 0 : 1
            }
        }

        VDivider {
            visible: root.showMic && root.hasAfterMic
        }

        // 4. Focus ring
        CircularProgress {
            visible: root.showFocus
            Layout.alignment: Qt.AlignHCenter
            implicitSize: root.iconSize
            strokeWidth: 2
            value: FocusTimer.progress
            fgColour: root.focusColour
            bgColour: Colours.palette.surfaceContainerHighest

            MaterialIcon {
                anchors.centerIn: parent
                text: FocusTimer.running ? FocusTimer.phaseIcon : "pause"
                color: root.focusColour
                fontStyle: Tokens.font.icon.size(11).build()
            }
        }

        VDivider {
            visible: root.showFocus && root.hasAfterFocus
        }

        // 5. Spinning cover art
        CoverArt {
            visible: root.showMedia
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: root.coverSize
            Layout.preferredHeight: root.coverSize
            source: Players.getArtUrl(Players.recentPlayer)
            spinning: root.live && root.isPlaying && !root.isHorizontal
        }
    }

    component HDivider: StyledRect {
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredWidth: 1
        Layout.preferredHeight: Math.round(root.barInner * 0.45)
        radius: Tokens.rounding.full
        color: Colours.palette.outlineVariant
        opacity: 0.65
    }

    component VDivider: StyledRect {
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: Math.round(root.barInner * 0.5)
        Layout.preferredHeight: 1
        radius: Tokens.rounding.full
        color: Colours.palette.outlineVariant
        opacity: 0.65
    }
}
