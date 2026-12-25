pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    property bool fullscreen: false
    property bool embeddedInBar: false
    property int minCollapsedHeight: 0
    property int targetCollapsedHeight: 0
    property int maxPillWidth: 0
    readonly property real collapsedWidth: (content.item as Pill)?.baseWidth ?? implicitWidth

    property bool initialized: false
    Component.onCompleted: Qt.callLater(() => root.initialized = true)

    property bool shown: false
    property bool expanded: false
    property bool cavaWarm: false

    readonly property bool playing: Players.recentPlayer?.isPlaying ?? false
    readonly property bool hasRecent: Players.recentPlayer !== null
    readonly property bool focusActive: FocusTimer.active

    readonly property var monitor: Hypr.monitorFor(screen)
    readonly property bool emptyWorkspace: monitor?.activeWorkspace?.toplevels?.values.every(t => t.lastIpcObject?.floating) ?? true

    readonly property bool wanted: emptyWorkspace ? Config.notch.showOnEmptyWorkspace : Config.notch.showWithWindows
    readonly property bool musicShown: Config.notch.showMusic && root.hasRecent
    readonly property bool focusShown: Config.notch.showFocus && root.focusActive
    readonly property bool recordingShown: (Config.notch.showRecording ?? true) && Recorder.running
    readonly property bool micShown: (Config.notch.showMic ?? true) && Audio.micInUse
    readonly property bool liveActivityActive: recordingShown || micShown
    readonly property bool showMedia: root.hasRecent && ((root.playing && root.shown) || Config.notch.showMusic)
    readonly property bool hasRecordingControls: recordingShown && (Config.notch.showRecordingControls ?? true)
    readonly property bool hasMicControls: micShown && (Config.notch.showMicControls ?? true)
    readonly property bool hasControls: Config.notch.expandMode !== "none" && ((focusShown && Config.notch.showFocusControls) || (showMedia && Config.notch.showMediaControls) || hasRecordingControls || hasMicControls)
    readonly property bool persistent: (wanted && (Config.notch.showClock || musicShown || focusShown)) || liveActivityActive

    readonly property bool trackActive: (root.playing || (Config.notch.showFocus && root.focusActive) || root.recordingShown) && shown

    readonly property bool shouldBeActive: !root.embeddedInBar && !fullscreen && Config.notch.enabled && (persistent || trackActive || (expanded && hasControls)) && !screenState.dashboard && !screenState.launcher
    property real offsetScale: shouldBeActive ? 0 : 1
    property bool inlineInTopBar: false
    property real inlineOffset: 0
    property real inlineProg: inlineInTopBar ? 1 : 0

    Behavior on inlineProg {
        enabled: root.initialized && root.visible && Math.abs(root.inlineOffset) >= 0.5
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    readonly property real baseY: inlineOffset * inlineProg
    readonly property real retractOffset: GlobalConfig.appearance.islands ? (Math.max(0, GlobalConfig.appearance.islandGap) + 4) : 2

    Behavior on offsetScale {
        enabled: root.initialized
        Anim {
            id: offsetAnim
            type: Anim.DefaultSpatial
        }
    }

    onShouldBeActiveChanged: {
        if (!shouldBeActive)
            expanded = false;
    }

    onHasControlsChanged: {
        if (!hasControls)
            expanded = false;
    }

    function toggleExpanded(): void {
        if (!hasControls) {
            expanded = false;
            return;
        }
        expanded = !expanded;
    }

    ServiceRef {
        service: !root.embeddedInBar && Config.notch.enabled && root.playing && !GameMode.enabled ? Audio.cava : null
    }

    ServiceRef {
        service: (Config.notch.enabled && !root.embeddedInBar && (Config.notch.showRecording ?? true) && Recorder.running) ? Recorder : null
    }

    readonly property bool visualiserLive: !GameMode.enabled

    visible: !root.embeddedInBar && offsetScale < 1
    x: (parent.width - width) / 2
    y: baseY + (-height - retractOffset) * Math.min(1, offsetScale)

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    opacity: 1 - Math.min(1, offsetScale)
    clip: true

    Connections {
        function onValuesChanged(): void {
            if (root.cavaWarm)
                return;
            const values = Audio.cava.values;
            if (!values || values.length === 0)
                return;
            for (let i = 0; i < values.length; i++) {
                if (values[i] >= 0.05) {
                    root.cavaWarm = true;
                    return;
                }
            }
        }
        enabled: !root.cavaWarm
        target: Audio.cava
    }

    Timer {
        id: showTimer
        interval: Config.notch.showDuration
        onTriggered: root.shown = false
    }

    Connections {
        function onTrackChanged(): void {
            if (root.embeddedInBar || !Config.notch.enabled)
                return;
            root.shown = true;
            showTimer.restart();
        }
        target: Players
    }

    Connections {
        function onPhaseEvent(): void {
            if (root.embeddedInBar || !Config.notch.enabled || !Config.notch.showFocus)
                return;
            root.shown = true;
            showTimer.restart();
        }
        target: FocusTimer
    }

    Connections {
        function onRunningChanged(): void {
            if (root.embeddedInBar || !Config.notch.enabled || !(Config.notch.showRecording ?? true))
                return;
            if (Recorder.running) {
                root.shown = true;
                showTimer.restart();
            }
        }
        target: Recorder
    }

    Loader {
        id: content

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        active: Config.notch.enabled && !root.embeddedInBar

        sourceComponent: Pill {
            panelActive: root.shouldBeActive
            cavaWarm: root.cavaWarm
            allowLive: root.visualiserLive
            showMedia: root.showMedia
            showClock: Config.notch.showClock
            showFocus: root.focusShown
            showRecording: root.recordingShown
            showMic: root.micShown
            showMediaControls: Config.notch.showMediaControls
            showFocusControls: Config.notch.showFocusControls
            showRecordingControls: Config.notch.showRecordingControls ?? true
            showMicControls: Config.notch.showMicControls ?? true
            compact: Config.notch.alwaysCompact || (!root.emptyWorkspace && Config.notch.compactWithWindows)
            expanded: root.expanded && root.hasControls
            minCollapsedHeight: root.minCollapsedHeight
            targetCollapsedHeight: root.targetCollapsedHeight
            maxPillWidth: root.maxPillWidth
        }
    }
}
