pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    required property PopoutState popouts

    readonly property color phaseColour: FocusTimer.phase === "focus" ? Colours.palette.primary : Colours.palette.tertiary
    readonly property var subjectsList: Array.from(GlobalConfig.focus.subjects || [])

    function openFocusDashboard(): void {
        const screenState = ShellState.forActive();
        if (!screenState)
            return;
        const tabsConfig = Config.dashboard.tabs;
        if (tabsConfig?.values) {
            const seen = new Set();
            let idx = 0;
            for (const entry of tabsConfig.values) {
                if (!entry.enabled || seen.has(entry.id))
                    continue;
                seen.add(entry.id);
                if (entry.id === "hardware" && !Hardware.isSupported)
                    continue;
                if (entry.id === "focus") {
                    screenState.dashboardTab = idx;
                    break;
                }
                idx++;
            }
        }
        root.popouts.hasCurrent = false;
        screenState.dashboard = true;
    }

    implicitWidth: 292
    implicitHeight: mainCol.implicitHeight
    width: implicitWidth

    ColumnLayout {
        id: mainCol

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.medium

    // Top Header: Mode Switcher + Session Count Badge
    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        StyledRect {
            Layout.fillWidth: true
            implicitHeight: modeRow.implicitHeight + Tokens.padding.extraSmall * 2
            radius: Tokens.rounding.full
            color: Colours.tPalette.surfaceContainer

            RowLayout {
                id: modeRow

                anchors.fill: parent
                anchors.margins: Tokens.padding.extraSmall
                spacing: Tokens.spacing.extraSmall

                ModePill {
                    Layout.fillWidth: true
                    icon: "timer"
                    label: Tr.tr("Focus")
                    active: FocusTimer.mode === "timer"
                    enabled: FocusTimer.canSwitchMode
                    onClicked: FocusTimer.setMode("timer")
                }

                ModePill {
                    Layout.fillWidth: true
                    icon: "pace"
                    label: Tr.tr("Stopwatch")
                    active: FocusTimer.mode === "stopwatch"
                    enabled: FocusTimer.canSwitchMode
                    onClicked: FocusTimer.setMode("stopwatch")
                }
            }
        }

        StyledRect {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: sessionBadgeRow.implicitWidth + Tokens.padding.medium * 2
            implicitHeight: modeRow.implicitHeight + Tokens.padding.extraSmall * 2
            radius: Tokens.rounding.full
            color: Colours.palette.secondaryContainer

            RowLayout {
                id: sessionBadgeRow

                anchors.centerIn: parent
                spacing: 3

                MaterialIcon {
                    Layout.alignment: Qt.AlignVCenter
                    text: "task_alt"
                    color: Colours.palette.onSecondaryContainer
                    fontStyle: Tokens.font.icon.size(14).build()
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    text: `#${FocusTimer.completedSessions}`
                    color: Colours.palette.onSecondaryContainer
                    font: Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                }
            }
        }
    }

    // Center Hero: CircularProgress Ring + Display + Phase Label
    ColumnLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Tokens.spacing.small

        CircularProgress {
            Layout.alignment: Qt.AlignHCenter
            implicitSize: 108
            strokeWidth: 7
            value: FocusTimer.progress
            fgColour: root.phaseColour
            bgColour: Colours.palette.surfaceContainerHighest

            Behavior on clampedVal {
                Anim {}
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 0

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: FocusTimer.display
                    color: Colours.palette.onSurface
                    font: Tokens.font.clock.size(Tokens.font.title.medium.pointSize).weight(Font.Bold).build()
                }

                MaterialIcon {
                    Layout.alignment: Qt.AlignHCenter
                    text: FocusTimer.phaseIcon
                    color: root.phaseColour
                    fontStyle: Tokens.font.icon.small
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: FocusTimer.phaseLabel
            color: Colours.palette.onSurfaceVariant
            font: Tokens.font.label.large
        }
    }

    // Primary Controls ButtonRow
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
            font: Tokens.font.icon.large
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
            disabled: !FocusTimer.sessionActive
            onClicked: FocusTimer.skipPhase()
        }

        IconButton {
            icon: "restart_alt"
            type: IconButton.Tonal
            isRound: true
            shapeMorph: true
            disabled: !FocusTimer.sessionActive && FocusTimer.phaseTickSecs === 0
            onClicked: FocusTimer.reset()
        }
    }

    // Duration Stepper (only when idle and not in stopwatch mode, matching FocusTimer.syncIdle)
    StyledRect {
        visible: FocusTimer.canSwitchMode && !FocusTimer.isStopwatch
        Layout.fillWidth: true
        implicitHeight: stepperRow.implicitHeight + Tokens.padding.extraSmall * 2
        radius: Tokens.rounding.full
        color: Colours.tPalette.surfaceContainer

        RowLayout {
            id: stepperRow

            anchors.fill: parent
            anchors.leftMargin: Tokens.padding.small
            anchors.rightMargin: Tokens.padding.small
            spacing: Tokens.spacing.small

            IconButton {
                icon: "remove"
                type: IconButton.Text
                disabled: FocusTimer.running
                onClicked: FocusTimer.adjust(-5)
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: `${Math.round(FocusTimer.durationSecs / 60)} min`
                color: Colours.palette.onSurface
                font: Tokens.font.label.builders.large.weight(Font.Medium).build()
            }

            IconButton {
                icon: "add"
                type: IconButton.Text
                disabled: FocusTimer.running
                onClicked: FocusTimer.adjust(5)
            }
        }
    }

    // Subject Chips
    Flow {
        visible: FocusTimer.phase === "focus" && root.subjectsList.length > 0
        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall

        Repeater {
            model: root.subjectsList

            StyledRect {
                id: subjectChip

                required property string modelData
                readonly property bool selected: FocusTimer.subject === modelData

                implicitWidth: chipText.implicitWidth + root.Tokens.padding.medium * 2
                implicitHeight: chipText.implicitHeight + root.Tokens.padding.extraSmall * 2
                radius: root.Tokens.rounding.full
                color: selected ? Colours.palette.secondaryContainer : Colours.tPalette.surfaceContainer

                Behavior on color {
                    CAnim {}
                }

                StateLayer {
                    radius: root.Tokens.rounding.full
                    color: subjectChip.selected ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface
                    onClicked: FocusTimer.setSubject(subjectChip.modelData)
                }

                StyledText {
                    id: chipText

                    anchors.centerIn: parent
                    text: subjectChip.modelData
                    color: subjectChip.selected ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant
                    font: root.Tokens.font.label.medium
                }
            }
        }
    }

    // Footer: Open Full Focus Dashboard
    IconTextButton {
        Layout.fillWidth: true
        type: IconTextButton.Text
        isRound: true
        icon: "open_in_new"
        text: Tr.tr("Open Focus Dashboard")
        onClicked: root.openFocusDashboard()
    }
    }

    component ModePill: StyledRect {
        id: pill

        required property string icon
        required property string label
        required property bool active

        signal clicked()

        implicitWidth: pillRow.implicitWidth + root.Tokens.padding.medium * 2
        implicitHeight: pillRow.implicitHeight + root.Tokens.padding.extraSmall * 2
        radius: root.Tokens.rounding.full
        color: active ? Colours.palette.primary : "transparent"
        opacity: enabled ? 1.0 : (active ? 0.85 : 0.45)

        Behavior on color {
            CAnim {}
        }

        StateLayer {
            radius: root.Tokens.rounding.full
            color: pill.active ? Colours.palette.onPrimary : Colours.palette.onSurface
            disabled: !pill.enabled
            onClicked: pill.clicked()
        }

        RowLayout {
            id: pillRow

            anchors.centerIn: parent
            spacing: root.Tokens.spacing.extraSmall

            MaterialIcon {
                Layout.alignment: Qt.AlignVCenter
                text: pill.icon
                color: pill.active ? Colours.palette.onPrimary : Colours.palette.onSurfaceVariant
                fontStyle: root.Tokens.font.icon.size(14).build()
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                text: pill.label
                color: pill.active ? Colours.palette.onPrimary : Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.builders.medium.weight(pill.active ? Font.DemiBold : Font.Medium).build()
            }
        }
    }
}
