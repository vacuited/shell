pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components.controls
import qs.modules.nexus.common
import qs.services

PageBase {
    id: root

    title: qsTr("Notch")
    isSubPage: true

    readonly property list<string> placementValues: ["auto", "below"]
    readonly property list<MenuItem> placementItems: [
        MenuItem { text: qsTr("Auto (inline in top bar)") },
        MenuItem { text: qsTr("Always below bar") }
    ]

    readonly property list<string> expandModeValues: ["hover", "click", "none"]
    readonly property list<MenuItem> expandModeItems: [
        MenuItem { text: qsTr("Hover to expand") },
        MenuItem { text: qsTr("Click to expand") },
        MenuItem { text: qsTr("Disabled") }
    ]

    readonly property list<string> clockLayoutValues: ["stacked", "inline"]
    readonly property list<MenuItem> clockLayoutItems: [
        MenuItem { text: qsTr("Stacked") },
        MenuItem { text: qsTr("Inline") }
    ]

    readonly property list<string> dateFormatValues: ["ddd d MMM", "ddd, MMM d", "dd/MM", "MM/dd", "yyyy-MM-dd"]
    readonly property list<MenuItem> dateFormatItems: [
        MenuItem { text: qsTr("Wed 23 Dec (ddd d MMM)") },
        MenuItem { text: qsTr("Wed, Dec 23 (ddd, MMM d)") },
        MenuItem { text: qsTr("23/12 (dd/MM)") },
        MenuItem { text: qsTr("12/23 (MM/dd)") },
        MenuItem { text: qsTr("2026-12-23 (yyyy-MM-dd)") }
    ]

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // General
        SectionHeader {
            first: true
            text: qsTr("General")
        }

        NavRow {
            first: true
            icon: "dashboard_customize"
            text: qsTr("Edit live on desktop")
            subtext: qsTr("Customize notch placement and live modules directly on your desktop")
            onClicked: {
                if (typeof Visibilities.openDesktopEdit === "function")
                    Visibilities.openDesktopEdit("notch", root.nState.targetScreen);
                else
                    Visibilities.desktopWidgetsUnlocked = true;
            }
        }

        ToggleRow {
            text: qsTr("Enabled")
            subtext: qsTr("Show a dynamic notch pill for media, clock, focus timer, and live activities")
            configNode: root.targetConfig.notch
            propertyName: "enabled"
            checked: root.targetConfig.notch.enabled
            onToggled: {
                root.targetConfig.notch.enabled = checked;
                root.targetConfig.save();
            }
        }

        SelectRow {
            last: true
            label: qsTr("Placement")
            subtext: qsTr("Inline in the top bar when space allows, or always below the bar. You can also add \"Notch\" directly in Taskbar components.")
            configNode: root.targetConfig.notch
            propertyName: "placement"
            menuItems: root.placementItems
            enabled: root.targetConfig.notch.enabled
            active: root.placementItems[Math.max(0, root.placementValues.indexOf(root.targetConfig.notch.placement ?? "auto"))]
            onSelected: item => {
                const index = root.placementItems.indexOf(item);
                if (index !== -1) {
                    root.targetConfig.notch.placement = root.placementValues[index];
                    root.targetConfig.save();
                }
            }
        }

        // Standing notch
        SectionHeader {
            text: qsTr("Standing notch")
        }

        ToggleRow {
            first: true
            text: qsTr("Show on empty workspace")
            subtext: qsTr("Keep the notch visible while no tiled windows are open")
            configNode: root.targetConfig.notch
            propertyName: "showOnEmptyWorkspace"
            checked: root.targetConfig.notch.showOnEmptyWorkspace
            onToggled: {
                root.targetConfig.notch.showOnEmptyWorkspace = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show on workspaces with windows")
            subtext: qsTr("Keep the notch visible on workspaces that have windows too")
            configNode: root.targetConfig.notch
            propertyName: "showWithWindows"
            checked: root.targetConfig.notch.showWithWindows
            onToggled: {
                root.targetConfig.notch.showWithWindows = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Always compact")
            subtext: qsTr("Always use smaller dimensions even when no windows are open")
            configNode: root.targetConfig.notch
            propertyName: "alwaysCompact"
            checked: root.targetConfig.notch.alwaysCompact
            onToggled: {
                root.targetConfig.notch.alwaysCompact = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Compact when windows are open")
            subtext: qsTr("Use smaller dimensions when windows are open to preserve screen space")
            configNode: root.targetConfig.notch
            propertyName: "compactWithWindows"
            checked: root.targetConfig.notch.compactWithWindows
            enabled: !root.targetConfig.notch.alwaysCompact
            onToggled: {
                root.targetConfig.notch.compactWithWindows = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show clock")
            subtext: qsTr("Show the clock in the notch")
            configNode: root.targetConfig.notch
            propertyName: "showClock"
            checked: root.targetConfig.notch.showClock
            onToggled: {
                root.targetConfig.notch.showClock = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show music")
            subtext: qsTr("Show the playing track and album art in the notch")
            configNode: root.targetConfig.notch
            propertyName: "showMusic"
            checked: root.targetConfig.notch.showMusic
            onToggled: {
                root.targetConfig.notch.showMusic = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show focus timer")
            subtext: qsTr("Show Pomodoro focus timer countdown and progress ring")
            configNode: root.targetConfig.notch
            propertyName: "showFocus"
            checked: root.targetConfig.notch.showFocus
            onToggled: {
                root.targetConfig.notch.showFocus = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show screen recording")
            subtext: qsTr("Show an active recording indicator and elapsed timer in the notch")
            configNode: root.targetConfig.notch
            propertyName: "showRecording"
            checked: root.targetConfig.notch.showRecording ?? true
            onToggled: {
                root.targetConfig.notch.showRecording = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            last: true
            text: qsTr("Show microphone indicator")
            subtext: qsTr("Show a privacy badge when an app is actively using the microphone")
            configNode: root.targetConfig.notch
            propertyName: "showMic"
            checked: root.targetConfig.notch.showMic ?? true
            onToggled: {
                root.targetConfig.notch.showMic = checked;
                root.targetConfig.save();
            }
        }

        // Clock
        SectionHeader {
            text: qsTr("Clock")
        }

        ToggleRow {
            first: true
            text: qsTr("Show date")
            subtext: qsTr("Show the date alongside the time in the notch")
            configNode: root.targetConfig.notch
            propertyName: "showDate"
            checked: root.targetConfig.notch.showDate ?? true
            enabled: root.targetConfig.notch.showClock
            onToggled: {
                root.targetConfig.notch.showDate = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show seconds")
            subtext: qsTr("Include seconds in the notch clock display")
            configNode: root.targetConfig.notch
            propertyName: "showClockSeconds"
            checked: root.targetConfig.notch.showClockSeconds ?? false
            enabled: root.targetConfig.notch.showClock
            onToggled: {
                root.targetConfig.notch.showClockSeconds = checked;
                root.targetConfig.save();
            }
        }

        SelectRow {
            label: qsTr("Clock layout")
            subtext: qsTr("Stack date under time or display them side by side")
            configNode: root.targetConfig.notch
            propertyName: "clockLayout"
            menuItems: root.clockLayoutItems
            enabled: root.targetConfig.notch.showClock
            active: root.clockLayoutItems[Math.max(0, root.clockLayoutValues.indexOf(root.targetConfig.notch.clockLayout ?? "stacked"))]
            onSelected: item => {
                const index = root.clockLayoutItems.indexOf(item);
                if (index !== -1) {
                    root.targetConfig.notch.clockLayout = root.clockLayoutValues[index];
                    root.targetConfig.save();
                }
            }
        }

        SelectRow {
            last: true
            label: qsTr("Date format")
            subtext: qsTr("Format used for the date shown in the notch clock")
            configNode: root.targetConfig.notch
            propertyName: "dateFormat"
            menuItems: root.dateFormatItems
            enabled: root.targetConfig.notch.showClock && (root.targetConfig.notch.showDate ?? true)
            active: root.dateFormatItems[Math.max(0, root.dateFormatValues.indexOf(root.targetConfig.notch.dateFormat ?? "ddd d MMM"))]
            onSelected: item => {
                const index = root.dateFormatItems.indexOf(item);
                if (index !== -1) {
                    root.targetConfig.notch.dateFormat = root.dateFormatValues[index];
                    root.targetConfig.save();
                }
            }
        }

        // Quick controls
        SectionHeader {
            text: qsTr("Quick controls")
        }

        SelectRow {
            first: true
            label: qsTr("Expand controls")
            subtext: qsTr("How quick controls are revealed from the notch")
            configNode: root.targetConfig.notch
            propertyName: "expandMode"
            menuItems: root.expandModeItems
            active: root.expandModeItems[root.expandModeValues.indexOf(root.targetConfig.notch.expandMode)] ?? root.expandModeItems[0]
            onSelected: item => {
                const index = root.expandModeItems.indexOf(item);
                if (index !== -1) {
                    root.targetConfig.notch.expandMode = root.expandModeValues[index];
                    root.targetConfig.save();
                }
            }
        }

        ToggleRow {
            text: qsTr("Show media controls")
            subtext: qsTr("Show previous, play/pause, and next track buttons when expanded")
            configNode: root.targetConfig.notch
            propertyName: "showMediaControls"
            checked: root.targetConfig.notch.showMediaControls
            enabled: root.targetConfig.notch.expandMode !== "none"
            onToggled: {
                root.targetConfig.notch.showMediaControls = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show focus timer controls")
            subtext: qsTr("Show pause, skip, and reset buttons when a focus session is active")
            configNode: root.targetConfig.notch
            propertyName: "showFocusControls"
            checked: root.targetConfig.notch.showFocusControls
            enabled: root.targetConfig.notch.expandMode !== "none"
            onToggled: {
                root.targetConfig.notch.showFocusControls = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show recording controls")
            subtext: qsTr("Show pause/resume and stop buttons while screen recording is active")
            configNode: root.targetConfig.notch
            propertyName: "showRecordingControls"
            checked: root.targetConfig.notch.showRecordingControls ?? true
            enabled: root.targetConfig.notch.expandMode !== "none"
            onToggled: {
                root.targetConfig.notch.showRecordingControls = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            last: true
            text: qsTr("Show microphone controls")
            subtext: qsTr("Show a quick microphone mute toggle and active app readout when expanded")
            configNode: root.targetConfig.notch
            propertyName: "showMicControls"
            checked: root.targetConfig.notch.showMicControls ?? true
            enabled: root.targetConfig.notch.expandMode !== "none"
            onToggled: {
                root.targetConfig.notch.showMicControls = checked;
                root.targetConfig.save();
            }
        }

        // Behaviour
        SectionHeader {
            text: qsTr("Behaviour")
        }

        StepperRow {
            first: true
            last: true
            label: qsTr("Show duration")
            subtext: qsTr("How long the transient pill stays up after track or phase change (ms)")
            value: root.targetConfig.notch.showDuration
            from: 1000
            to: 10000
            stepSize: 500
            onMoved: v => {
                root.targetConfig.notch.showDuration = Math.round(v);
                root.targetConfig.save();
            }
        }

        // Content
        SectionHeader {
            text: qsTr("Content")
        }

        ToggleRow {
            first: true
            text: qsTr("Show artist")
            subtext: qsTr("Include the artist name alongside the track title")
            configNode: root.targetConfig.notch
            propertyName: "showArtist"
            checked: root.targetConfig.notch.showArtist
            onToggled: {
                root.targetConfig.notch.showArtist = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Artist first")
            subtext: qsTr("\"Artist - Title\" instead of \"Title - Artist\"")
            configNode: root.targetConfig.notch
            propertyName: "artistFirst"
            checked: root.targetConfig.notch.artistFirst
            enabled: root.targetConfig.notch.showArtist
            onToggled: {
                root.targetConfig.notch.artistFirst = checked;
                root.targetConfig.save();
            }
        }

        StepperRow {
            last: true
            label: qsTr("Max title width")
            subtext: qsTr("How wide the title can grow before eliding (px)")
            value: root.targetConfig.notch.maxTitleWidth
            from: 100
            to: 600
            stepSize: 20
            onMoved: v => {
                root.targetConfig.notch.maxTitleWidth = Math.round(v);
                root.targetConfig.save();
            }
        }
    }
}
