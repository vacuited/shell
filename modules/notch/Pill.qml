pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.components.widgets
import qs.services
import Caelestia.Scheme

Item {
    id: root

    property bool initialized: false
    Component.onCompleted: Qt.callLater(() => root.initialized = true)

    property bool panelActive: true
    property bool cavaWarm: false
    property bool showMedia: true
    property bool showClock: false
    property bool showFocus: false
    property bool showRecording: false
    property bool showMic: false
    property bool showMediaControls: true
    property bool showFocusControls: true
    property bool showRecordingControls: true
    property bool showMicControls: true
    property bool allowLive: true
    property bool compact: false
    property bool expanded: false
    property int minCollapsedHeight: 0
    property int targetCollapsedHeight: 0
    property int maxPillWidth: 0

    property bool focusRevealed: showFocus && panelActive
    onShowFocusChanged: {
        if (!showFocus)
            focusRevealed = false;
        else if (panelActive)
            focusRevealed = true;
    }
    onPanelActiveChanged: {
        if (panelActive && showFocus)
            focusRevealed = true;
    }

    readonly property bool hasRecordingControls: showRecording && showRecordingControls
    readonly property bool hasMicControls: showMic && showMicControls
    readonly property bool hasFocusControls: focusRevealed && showFocusControls
    readonly property bool hasMediaControls: showMedia && showMediaControls
    readonly property bool hasControls: hasRecordingControls || hasMicControls || hasFocusControls || hasMediaControls
    readonly property int activeControlGroups: (hasRecordingControls ? 1 : 0) + (hasMicControls ? 1 : 0) + (hasFocusControls ? 1 : 0) + (hasMediaControls ? 1 : 0)

    readonly property int effectiveTargetHeight: targetCollapsedHeight > 0 ? targetCollapsedHeight : 0
    readonly property bool flushTarget: effectiveTargetHeight > 0
    readonly property bool tightFlushHeight: flushTarget && effectiveTargetHeight < Math.max(46, Math.round(48 * GlobalConfig.appearance.scale * GlobalConfig.appearance.font.scale))

    readonly property bool live: allowLive && !GameMode.enabled
    readonly property string trackTitle: Players.recentPlayer?.trackTitle ?? ""
    readonly property string trackArtist: Players.recentPlayer?.trackArtist ?? ""
    readonly property bool clockShowDate: Config.notch.showDate ?? true
    readonly property bool clockShowSeconds: Config.notch.showClockSeconds ?? false
    readonly property string clockLayoutMode: Config.notch.clockLayout ?? "stacked"
    readonly property string effectiveClockLayout: (tightFlushHeight && clockShowDate) ? "inline" : clockLayoutMode
    readonly property string clockDateFormat: (Config.notch.dateFormat && Config.notch.dateFormat.length > 0) ? Config.notch.dateFormat : "ddd d MMM"
    readonly property bool showDateLine: clockShowDate && (!root.compact || effectiveClockLayout === "inline")
    readonly property string timeDisplayText: clockShowSeconds
        ? `${Time.hourStr}:${Time.minuteStr}:${String(Time.seconds).padStart(2, "0")}`
        : `${Time.hourStr}:${Time.minuteStr}`

    function formatElapsed(seconds: int): string {
        const s = Math.max(0, Math.floor(seconds));
        const hours = Math.floor(s / 3600);
        const mins = Math.floor((s % 3600) / 60);
        const secs = String(s % 60).padStart(2, "0");
        if (hours > 0)
            return `${hours}:${String(mins).padStart(2, "0")}:${secs}`;
        return `${String(mins).padStart(2, "0")}:${secs}`;
    }

    property real clockProg: showClock ? 1 : 0
    property real recProg: showRecording ? 1 : 0
    property real micProg: showMic ? 1 : 0
    property real focusProg: focusRevealed ? 1 : 0
    property real mediaProg: showMedia ? 1 : 0
    property real clockDivProg: showClock && (showRecording || showMic || focusRevealed || showMedia) ? 1 : 0
    property real recDivProg: showRecording && (showMic || focusRevealed || showMedia) ? 1 : 0
    property real micDivProg: showMic && (focusRevealed || showMedia) ? 1 : 0
    property real focusMediaDivProg: focusRevealed && showMedia ? 1 : 0
    property real expandProg: expanded && hasControls ? 1 : 0

    Behavior on clockProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on recProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on micProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on focusProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on mediaProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on clockDivProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultEffects }
    }
    Behavior on recDivProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultEffects }
    }
    Behavior on micDivProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultEffects }
    }
    Behavior on focusMediaDivProg {
        enabled: root.initialized
        Anim { type: Anim.DefaultEffects }
    }
    Behavior on expandProg {
        enabled: root.initialized
        Anim {
            id: expandAnim
            type: Anim.DefaultSpatial
        }
    }

    readonly property int rawCoverSize: compact ? Math.max(14, Math.round(Tokens.padding.large * 0.95)) : Math.max(22, Math.round(Tokens.padding.extraLarge * 0.92))
    readonly property int coverSize: flushTarget ? Math.max(14, Math.min(rawCoverSize, effectiveTargetHeight - 10)) : rawCoverSize
    readonly property int barCount: compact ? 5 : 7
    readonly property int visBarSpacing: Math.max(2, Math.round(Tokens.spacing.extraSmall * 0.5))
    readonly property int visWidth: Math.round(Math.max(coverSize * 1.45, barCount * (compact ? 3 : 3.5) + (barCount - 1) * visBarSpacing))
    property var spectrum: Array(barCount).fill(0.12)
    onBarCountChanged: spectrum = Array(barCount).fill(0.12)
    property real placeholderPhase: 0

    function sampleSpectrum(values: var, count: int): var {
        const bars = [];
        if (!values || values.length === 0)
            return Array(count).fill(0.12);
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

    readonly property int hPad: compact ? Tokens.padding.small + 2 : Tokens.padding.large
    readonly property int rawVPad: compact ? Math.max(4, Tokens.padding.extraSmall) : Tokens.padding.small
    readonly property int vPad: flushTarget ? Math.max(2, Math.min(rawVPad, Math.floor((effectiveTargetHeight - 18) / 2))) : rawVPad
    readonly property int bottomPad: vPad
    readonly property int drawerGap: compact ? Tokens.spacing.small : Tokens.spacing.medium
    readonly property int layoutSpacing: compact ? Tokens.spacing.small : Tokens.spacing.medium
    readonly property int micPillHPad: (compact || flushTarget) ? Tokens.padding.small : Tokens.padding.medium

    // Acyclic corridor budget math for maxPillWidth > 0
    readonly property int activeSegmentCount: (showClock ? 1 : 0) + (showRecording ? 1 : 0) + (showMic ? 1 : 0) + (focusRevealed ? 1 : 0) + (showMedia ? 1 : 0)
    readonly property int activeDividerCount: Math.max(0, activeSegmentCount - 1)
    readonly property real fixedCorridorOverhead: {
        const totalItems = activeSegmentCount + activeDividerCount;
        const spacings = Math.max(0, totalItems - 1) * layoutSpacing;
        const clockW = showClock ? clockColumn.implicitWidth : 0;
        const recW = showRecording ? recRow.implicitWidth : 0;
        const focusW = focusRevealed ? focusRow.implicitWidth : 0;
        const micBaseW = showMic ? (micPillHPad * 2 + micIcon.implicitWidth) : 0;
        const mediaBaseW = showMedia ? (coverSize + visWidth + Tokens.spacing.small * 2) : 0;
        return hPad * 2 + spacings + activeDividerCount * 2 + clockW + recW + focusW + micBaseW + mediaBaseW;
    }
    readonly property real flexibleBudget: maxPillWidth > 0 ? Math.max(0, maxPillWidth - fixedCorridorOverhead) : -1
    readonly property int micLabelMaxWidth: {
        if (!showMic || compact || Audio.micAppName.length === 0)
            return 0;
        if (maxPillWidth <= 0)
            return 110;
        if (showMedia)
            return flexibleBudget >= 160 ? Math.min(96, Math.floor(flexibleBudget * 0.25)) : 0;
        return Math.min(140, Math.max(0, Math.floor(flexibleBudget - Tokens.spacing.extraSmall)));
    }
    readonly property bool showMicLabel: !compact && Audio.micAppName.length > 0 && micLabelMaxWidth >= 44
    readonly property real micLabelReserved: (showMic && showMicLabel) ? (micLabelMaxWidth + Tokens.spacing.extraSmall) : 0
    readonly property real availableForMediaText: maxPillWidth > 0 ? Math.max(0, flexibleBudget - micLabelReserved) : -1
    readonly property int configMaxTitleWidth: compact ? Math.min(Config.notch.maxTitleWidth, 160) : Config.notch.maxTitleWidth
    readonly property bool hasSecondaryMediaText: Config.notch.showArtist && trackArtist !== "" && trackTitle !== ""
    readonly property bool showSecondaryMediaText: hasSecondaryMediaText && (maxPillWidth <= 0 || availableForMediaText >= 140)
    readonly property int primaryMediaMaxWidth: {
        if (maxPillWidth <= 0)
            return configMaxTitleWidth;
        if (showSecondaryMediaText)
            return Math.min(configMaxTitleWidth, Math.max(48, Math.floor((availableForMediaText - Tokens.spacing.small * 2 - 12) * 0.55)));
        return Math.min(configMaxTitleWidth, Math.max(48, Math.floor(availableForMediaText)));
    }
    readonly property int secondaryMediaMaxWidth: {
        if (!showSecondaryMediaText)
            return 0;
        if (maxPillWidth <= 0)
            return configMaxTitleWidth;
        return Math.min(configMaxTitleWidth, Math.max(48, Math.floor((availableForMediaText - Tokens.spacing.small * 2 - 12) * 0.45)));
    }

    property real animatedMediaWidth: mediaRow.implicitWidth
    Behavior on animatedMediaWidth {
        enabled: root.initialized && root.showMedia
        Anim { type: Anim.DefaultSpatial }
    }

    readonly property real baseWidth: layout.implicitWidth + hPad * 2
    readonly property real paddedBaseWidth: maxPillWidth > 0
        ? Math.max(baseWidth, Math.min(maxPillWidth, baseWidth + Tokens.padding.medium))
        : (baseWidth + Tokens.padding.medium)
    readonly property real expandedWidth: Math.max(paddedBaseWidth, controlsRow.implicitWidth + hPad * 2)
    readonly property real naturalCollapsedHeight: layout.implicitHeight + vPad + bottomPad
    readonly property real collapsedHeight: flushTarget ? effectiveTargetHeight : Math.max(naturalCollapsedHeight, root.minCollapsedHeight)
    readonly property real expandedHeight: Math.max(0, Math.round((collapsedHeight - layout.implicitHeight) / 2)) + layout.implicitHeight + drawerGap + controlsRow.implicitHeight + bottomPad + 2
    readonly property real drawerAddHeight: Math.max(0, expandedHeight - collapsedHeight)

    implicitWidth: Math.max(baseWidth, baseWidth + (expandedWidth - baseWidth) * Math.max(0, expandProg))
    implicitHeight: Math.max(collapsedHeight, collapsedHeight + drawerAddHeight * Math.max(0, expandProg))
    clip: true

    Item {
        id: mainContainer

        anchors.fill: parent

        RowLayout {
            id: layout

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.max(0, Math.round((root.collapsedHeight - layout.implicitHeight) / 2))
            spacing: root.layoutSpacing

            // 1. Optional Clock Section
            Item {
                visible: root.clockProg > 0.005
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: clockColumn.implicitWidth * Math.max(0, root.clockProg)
                implicitHeight: clockColumn.implicitHeight
                opacity: Math.max(0, Math.min(1, root.clockProg))
                scale: 0.85 + 0.15 * root.clockProg
                clip: true

                GridLayout {
                    id: clockColumn

                    anchors.centerIn: parent
                    columns: root.effectiveClockLayout === "inline" ? 3 : 1
                    rowSpacing: 0
                    columnSpacing: Tokens.spacing.small

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                        spacing: Tokens.spacing.extraSmall

                        StyledText {
                            text: root.timeDisplayText
                            color: Colours.palette.primary
                            font: (root.compact || root.flushTarget) ? Tokens.font.label.builders.medium.weight(Font.DemiBold).build() : Tokens.font.title.builders.small.weight(Font.DemiBold).build()
                        }

                        StyledText {
                            visible: GlobalConfig.services.clockFormat === ClockFormat.TwelveHour
                            text: Time.amPmStr.toLowerCase()
                            color: Colours.palette.primary
                            font: Tokens.font.label.small
                        }
                    }

                    StyledText {
                        visible: root.showDateLine && root.effectiveClockLayout === "inline"
                        Layout.alignment: Qt.AlignVCenter
                        text: "•"
                        color: Colours.palette.outlineVariant
                        font: Tokens.font.label.small
                    }

                    StyledText {
                        visible: root.showDateLine
                        Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                        text: Time.format(root.clockDateFormat)
                        color: Colours.palette.onSurfaceVariant
                        font: Tokens.font.label.small
                    }
                }
            }

            StyledRect {
                visible: root.clockDivProg > 0.01
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Math.max(1, Math.round(2 * root.clockDivProg))
                Layout.preferredHeight: Math.round(root.coverSize * 0.65)
                radius: Tokens.rounding.full
                opacity: root.clockDivProg * 0.7
                color: Colours.palette.outlineVariant
            }

            // 2. Screen Recording Live Activity Section
            Item {
                visible: root.recProg > 0.005
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: recRow.implicitWidth * Math.max(0, root.recProg)
                implicitHeight: recRow.implicitHeight
                opacity: Math.max(0, Math.min(1, root.recProg))
                scale: 0.85 + 0.15 * root.recProg
                clip: true

                ServiceRef {
                    service: (root.showRecording && Recorder.running) ? Recorder : null
                }

                RowLayout {
                    id: recRow

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    Item {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: (root.compact || root.flushTarget) ? 14 : 16
                        implicitHeight: implicitWidth

                        StyledRect {
                            visible: !Recorder.paused
                            anchors.centerIn: parent
                            implicitWidth: (root.compact || root.flushTarget) ? 8 : 10
                            implicitHeight: implicitWidth
                            radius: Tokens.rounding.full
                            color: Colours.palette.error

                            SequentialAnimation on opacity {
                                running: root.live && root.showRecording && !Recorder.paused && root.visible
                                alwaysRunToEnd: true
                                loops: Animation.Infinite

                                Anim {
                                    from: 1.0
                                    to: 0.25
                                    duration: Tokens.anim.durations.large
                                    easing: Tokens.anim.emphasizedAccel
                                }
                                Anim {
                                    from: 0.25
                                    to: 1.0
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
                            fontStyle: Tokens.font.icon.size((root.compact || root.flushTarget) ? 12 : 14).build()
                        }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        text: root.formatElapsed(Recorder.elapsed)
                        color: Recorder.paused ? Colours.palette.tertiary : Colours.palette.error
                        font: (root.compact || root.flushTarget)
                            ? Tokens.font.mono.builders.small.weight(Font.DemiBold).build()
                            : Tokens.font.mono.builders.medium.weight(Font.DemiBold).build()

                        Behavior on color {
                            enabled: root.initialized
                            CAnim {}
                        }
                    }
                }
            }

            StyledRect {
                visible: root.recDivProg > 0.01
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Math.max(1, Math.round(2 * root.recDivProg))
                Layout.preferredHeight: Math.round(root.coverSize * 0.65)
                radius: Tokens.rounding.full
                opacity: root.recDivProg * 0.7
                color: Colours.palette.outlineVariant
            }

            // 3. Microphone-in-Use Privacy Indicator Section
            Item {
                visible: root.micProg > 0.005
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: micPill.implicitWidth * Math.max(0, root.micProg)
                implicitHeight: micPill.implicitHeight
                opacity: Math.max(0, Math.min(1, root.micProg))
                scale: 0.85 + 0.15 * root.micProg
                clip: true

                StyledRect {
                    id: micPill

                    anchors.centerIn: parent
                    readonly property int rawPillHeight: root.compact ? Math.max(16, Tokens.padding.large) : Math.max(20, Tokens.padding.largeIncreased)
                    implicitHeight: root.flushTarget ? Math.min(rawPillHeight, Math.max(16, root.effectiveTargetHeight - 8)) : rawPillHeight
                    implicitWidth: micRow.implicitWidth + root.micPillHPad * 2
                    radius: Tokens.rounding.full
                    color: Audio.sourceMuted ? Colours.tPalette.surfaceContainerHigh : Qt.alpha(Colours.palette.error, 0.18)

                    Behavior on color {
                        enabled: root.initialized
                        CAnim {}
                    }

                    RowLayout {
                        id: micRow

                        anchors.centerIn: parent
                        spacing: Tokens.spacing.extraSmall

                        MaterialIcon {
                            id: micIcon

                            Layout.alignment: Qt.AlignVCenter
                            text: Audio.sourceMuted ? "mic_off" : "mic"
                            color: Audio.sourceMuted ? Colours.palette.onSurfaceVariant : Colours.palette.error
                            fontStyle: Tokens.font.icon.size((root.compact || root.flushTarget) ? 12 : 14).build()
                            fill: Audio.sourceMuted ? 0 : 1
                        }

                        StyledText {
                            visible: root.showMicLabel
                            Layout.alignment: Qt.AlignVCenter
                            Layout.maximumWidth: root.micLabelMaxWidth
                            text: Audio.micAppCount > 1 ? `${Audio.micAppName} +${Audio.micAppCount - 1}` : Audio.micAppName
                            color: Audio.sourceMuted ? Colours.palette.onSurfaceVariant : Colours.palette.error
                            font: Tokens.font.label.builders.small.weight(Font.Medium).build()
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            StyledRect {
                visible: root.micDivProg > 0.01
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Math.max(1, Math.round(2 * root.micDivProg))
                Layout.preferredHeight: Math.round(root.coverSize * 0.65)
                radius: Tokens.rounding.full
                opacity: root.micDivProg * 0.7
                color: Colours.palette.outlineVariant
            }

            // 2. Pomodoro Focus Timer Section (Caelestia M3 Style)
            Item {
                visible: root.focusProg > 0.005
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: focusRow.implicitWidth * Math.max(0, root.focusProg)
                implicitHeight: focusRow.implicitHeight
                opacity: Math.max(0, Math.min(1, root.focusProg))
                scale: 0.85 + 0.15 * root.focusProg
                clip: true

                RowLayout {
                    id: focusRow

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.small

                    CircularProgress {
                        Layout.alignment: Qt.AlignVCenter
                        implicitSize: Math.round(root.coverSize + 2)
                        strokeWidth: root.compact ? 2 : 3
                        value: FocusTimer.progress
                        fgColour: FocusTimer.phase === "focus" ? Colours.palette.primary : Colours.palette.tertiary

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: FocusTimer.running ? FocusTimer.phaseIcon : "pause"
                            color: FocusTimer.phase === "focus" ? Colours.palette.primary : Colours.palette.tertiary
                            fontStyle: Tokens.font.icon.size(root.compact ? 11 : 13).build()
                        }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        text: FocusTimer.display
                        color: FocusTimer.running
                            ? (FocusTimer.phase === "focus" ? Colours.palette.primary : Colours.palette.tertiary)
                            : Colours.palette.onSurface
                        font: (root.compact || root.flushTarget)
                            ? Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                            : Tokens.font.title.builders.small.weight(Font.DemiBold).build()

                        Behavior on color {
                            enabled: root.initialized
                            CAnim {}
                        }
                    }

                    StyledRect {
                        visible: FocusTimer.phase === "focus" && (FocusTimer.subject !== "" || GlobalConfig.focus.subjects.length > 0)
                        Layout.alignment: Qt.AlignVCenter
                        readonly property int rawChipHeight: root.compact ? Math.max(16, Tokens.padding.large) : Math.max(20, Tokens.padding.largeIncreased)
                        implicitHeight: root.flushTarget ? Math.min(rawChipHeight, Math.max(16, root.effectiveTargetHeight - 8)) : rawChipHeight
                        implicitWidth: Math.min(subjectLabel.implicitWidth + (root.compact ? Tokens.padding.small : Tokens.padding.medium) * 2, root.compact ? 84 : 110)
                        radius: Tokens.rounding.full
                        color: FocusTimer.subject !== "" ? Colours.palette.secondaryContainer : Colours.tPalette.surfaceContainerHigh

                        StateLayer {
                            radius: Tokens.rounding.full
                            color: FocusTimer.subject !== "" ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface
                            disabled: !((root.expanded || Config.notch.expandMode !== "click") && GlobalConfig.focus.subjects.length > 0)
                            onClicked: FocusTimer.cycleSubject()
                        }

                        StyledText {
                            id: subjectLabel

                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, (root.compact ? 84 : 110) - (root.compact ? Tokens.padding.small : Tokens.padding.medium) * 2)
                            text: FocusTimer.subject !== "" ? FocusTimer.subject : Tr.tr("General")
                            color: FocusTimer.subject !== "" ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant
                            font: Tokens.font.label.builders.small.weight(Font.Medium).build()
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }
            }

            StyledRect {
                visible: root.focusMediaDivProg > 0.01
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Math.max(1, Math.round(2 * root.focusMediaDivProg))
                Layout.preferredHeight: Math.round(root.coverSize * 0.65)
                radius: Tokens.rounding.full
                opacity: root.focusMediaDivProg * 0.7
                color: Colours.palette.outlineVariant
            }

            // 3. Media Section
            Item {
                visible: root.mediaProg > 0.005
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: root.animatedMediaWidth * Math.max(0, root.mediaProg)
                implicitHeight: mediaRow.implicitHeight
                opacity: Math.max(0, Math.min(1, root.mediaProg))
                scale: 0.85 + 0.15 * root.mediaProg
                clip: true

                RowLayout {
                    id: mediaRow

                    anchors.centerIn: parent
                    spacing: Tokens.spacing.small

                    CoverArt {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: root.coverSize
                        Layout.preferredHeight: root.coverSize
                        source: Players.getArtUrl(Players.recentPlayer)
                        spinning: root.live && (Players.recentPlayer?.isPlaying ?? false)
                    }

                    StyledText {
                        id: primaryText

                        Layout.alignment: Qt.AlignVCenter
                        Layout.maximumWidth: root.primaryMediaMaxWidth
                        text: (Config.notch.showArtist && Config.notch.artistFirst && root.trackArtist !== "")
                            ? root.trackArtist
                            : (root.trackTitle || root.trackArtist)
                        color: Colours.palette.onSurface
                        font: (root.compact || root.flushTarget) ? Tokens.font.label.medium : Tokens.font.title.small
                        elide: Text.ElideRight
                    }

                    StyledText {
                        visible: root.showSecondaryMediaText
                        Layout.alignment: Qt.AlignVCenter
                        text: "-"
                        color: Colours.palette.outlineVariant
                        font: primaryText.font
                    }

                    StyledText {
                        visible: root.showSecondaryMediaText
                        Layout.alignment: Qt.AlignVCenter
                        Layout.maximumWidth: root.secondaryMediaMaxWidth
                        text: Config.notch.artistFirst ? root.trackTitle : root.trackArtist
                        color: Colours.palette.onSurface
                        font: primaryText.font
                        elide: Text.ElideRight
                    }

                    Item {
                        id: visualiserWrapper

                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: root.visWidth
                        Layout.preferredHeight: root.coverSize
                        implicitWidth: root.visWidth
                        implicitHeight: root.coverSize

                        ServiceRef {
                            service: !root.live || !root.showMedia ? null : Audio.cava
                        }

                        VisualiserBars {
                            id: bars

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
                            running: root.showMedia && (root.live && (Players.recentPlayer?.isPlaying ?? false) || !bars.settled)
                            onRunningChanged: last = Date.now()
                            onTriggered: {
                                const now = Date.now();
                                const dt = Math.min(0.25, (now - last) / 1000);
                                last = now;

                                const isPlaying = root.live && (Players.recentPlayer?.isPlaying ?? false);
                                if (isPlaying) {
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

                                bars.advance(dt);
                            }
                        }
                    }
                }
            }
        }

        // 4. Expanded Controls Drawer (Caelestia Shape-Morphing ButtonRow + Elastic Kick)
        Item {
            id: drawerWrapper

            visible: root.expanded || root.expandProg > 0.005 || expandAnim.running
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: layout.bottom
            anchors.topMargin: root.drawerGap * root.expandProg
            width: controlsRow.implicitWidth
            height: controlsRow.implicitHeight
            opacity: Math.max(0, Math.min(1, (root.expandProg - 0.12) / 0.72))
            scale: Math.max(0.75, 0.82 + 0.18 * root.expandProg)

            transform: Translate {
                y: (1 - root.expandProg) * -10
            }

            MouseArea {
                anchors.fill: parent
            }

            RowLayout {
                id: controlsRow

                anchors.centerIn: parent
                spacing: Tokens.spacing.medium

                // Recording Quick Controls
                ButtonRow {
                    id: recControlsRow

                    visible: root.hasRecordingControls
                    spacing: Tokens.spacing.extraSmall
                    Layout.preferredWidth: implicitWidth + (root.activeControlGroups > 1 ? 12 : 20)
                    Layout.preferredHeight: implicitHeight

                    IconButton {
                        fillWidth: true
                        icon: Recorder.paused ? "play_arrow" : "pause"
                        type: IconButton.Tonal
                        isRound: true
                        shapeMorph: true
                        checked: Recorder.paused
                        onClicked: Recorder.togglePause()
                    }

                    IconButton {
                        icon: "stop"
                        type: IconButton.Filled
                        isRound: true
                        shapeMorph: true
                        inactiveColour: Colours.palette.error
                        inactiveOnColour: Colours.palette.onError
                        disabled: Recorder.stopping
                        onClicked: Recorder.stopRecording()
                    }
                }

                StyledRect {
                    visible: root.hasRecordingControls && (root.hasMicControls || root.hasFocusControls || root.hasMediaControls)
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 2
                    Layout.preferredHeight: 20
                    radius: Tokens.rounding.full
                    opacity: 0.7
                    color: Colours.palette.outlineVariant
                }

                // Microphone Quick Controls
                RowLayout {
                    id: micControlsContainer

                    visible: root.hasMicControls
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Tokens.spacing.small

                    IconButton {
                        Layout.alignment: Qt.AlignVCenter
                        icon: Audio.sourceMuted ? "mic_off" : "mic"
                        type: IconButton.Tonal
                        isRound: true
                        checked: !Audio.sourceMuted
                        activeColour: Colours.palette.error
                        activeOnColour: Colours.palette.onError
                        onClicked: Audio.toggleSourceMute()
                    }

                    ColumnLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0
                        visible: Audio.micAppName.length > 0

                        StyledText {
                            Layout.maximumWidth: 140
                            text: Audio.micAppCount > 1 ? `${Audio.micAppName} +${Audio.micAppCount - 1}` : Audio.micAppName
                            color: Colours.palette.onSurface
                            font: Tokens.font.label.builders.medium.weight(Font.Medium).build()
                            elide: Text.ElideRight
                        }

                        StyledText {
                            text: Audio.sourceMuted ? Tr.tr("Microphone muted") : Tr.tr("Using microphone")
                            color: Audio.sourceMuted ? Colours.palette.onSurfaceVariant : Colours.palette.error
                            font: Tokens.font.label.small
                        }
                    }
                }

                StyledRect {
                    visible: root.hasMicControls && (root.hasFocusControls || root.hasMediaControls)
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 2
                    Layout.preferredHeight: 20
                    radius: Tokens.rounding.full
                    opacity: 0.7
                    color: Colours.palette.outlineVariant
                }

                // Pomodoro Quick Controls (Caelestia ButtonRow with shapeMorph + isRound)
                ButtonRow {
                    id: focusControlsRow

                    visible: root.hasFocusControls
                    spacing: Tokens.spacing.extraSmall
                    Layout.preferredWidth: implicitWidth + (root.activeControlGroups > 1 ? 16 : 24)
                    Layout.preferredHeight: implicitHeight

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

                StyledRect {
                    visible: root.hasFocusControls && root.hasMediaControls
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 2
                    Layout.preferredHeight: 20
                    radius: Tokens.rounding.full
                    opacity: 0.7
                    color: Colours.palette.outlineVariant
                }

                // Media Quick Controls (1:1 Caelestia Media.qml ButtonRow style)
                ButtonRow {
                    id: mediaControlsRow

                    visible: root.hasMediaControls
                    spacing: Tokens.spacing.extraSmall
                    Layout.preferredWidth: implicitWidth + (root.activeControlGroups > 1 ? 16 : 24)
                    Layout.preferredHeight: implicitHeight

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
    }
}
