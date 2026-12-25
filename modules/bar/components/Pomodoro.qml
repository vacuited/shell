pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    required property var bar
    required property var popouts

    readonly property bool isHorizontal: bar.isHorizontal
    readonly property int barInner: Math.round(Tokens.sizes.bar.innerWidth)
    readonly property int ringSize: Math.round(Math.max(20, Math.min(24, barInner - 14)))
    readonly property color phaseColour: FocusTimer.phase === "focus" ? Colours.palette.primary : Colours.palette.tertiary
    readonly property bool showSubjectPill: (Config.bar.pomodoro?.showSubject ?? true) && FocusTimer.phase === "focus" && FocusTimer.subject !== ""

    readonly property string compactReadout: {
        const secs = FocusTimer.isStopwatch ? FocusTimer.elapsed : Math.max(0, FocusTimer.remaining);
        if (secs >= 3600)
            return `${Math.floor(secs / 3600)}h`;
        if (secs >= 60)
            return `${Math.ceil(secs / 60)}m`;
        return `${secs}s`;
    }

    implicitWidth: isHorizontal ? (hLayout.implicitWidth + Tokens.padding.medium * 2) : barInner
    implicitHeight: isHorizontal ? barInner : (vLayout.implicitHeight + Tokens.padding.small * 2)

    color: FocusTimer.running ? Qt.alpha(root.phaseColour, 0.14) : Colours.tPalette.surfaceContainer
    radius: Tokens.rounding.full

    Behavior on color {
        CAnim {}
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                if (FocusTimer.active)
                    FocusTimer.skipPhase();
                else
                    FocusTimer.reset();
                return;
            }
            FocusTimer.toggle();
        }
    }

    RowLayout {
        id: hLayout

        anchors.centerIn: parent
        visible: root.isHorizontal
        spacing: Tokens.spacing.small

        CircularProgress {
            Layout.alignment: Qt.AlignVCenter
            implicitSize: root.ringSize
            strokeWidth: 2
            value: FocusTimer.progress
            fgColour: root.phaseColour
            bgColour: Colours.palette.surfaceContainerHighest

            Behavior on clampedVal {
                Anim {}
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: FocusTimer.running ? FocusTimer.phaseIcon : (FocusTimer.active ? "pause" : FocusTimer.phaseIcon)
                color: root.phaseColour
                fontStyle: Tokens.font.icon.size(12).build()
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            text: FocusTimer.display
            color: FocusTimer.running ? root.phaseColour : Colours.palette.onSurface
            font: Tokens.font.label.builders.medium.weight(Font.DemiBold).build()

            Behavior on color {
                CAnim {}
            }
        }

        StyledRect {
            visible: root.showSubjectPill
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.min(subjectText.implicitWidth + Tokens.padding.small * 2, 88)
            implicitHeight: Math.round(Math.max(18, root.barInner - 18))
            radius: Tokens.rounding.full
            color: Colours.palette.secondaryContainer

            StyledText {
                id: subjectText

                anchors.centerIn: parent
                width: Math.min(implicitWidth, 88 - Tokens.padding.small * 2)
                text: FocusTimer.subject
                color: Colours.palette.onSecondaryContainer
                font: Tokens.font.label.builders.small.weight(Font.Medium).build()
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    ColumnLayout {
        id: vLayout

        anchors.centerIn: parent
        visible: !root.isHorizontal
        spacing: Tokens.spacing.extraSmall

        CircularProgress {
            Layout.alignment: Qt.AlignHCenter
            implicitSize: root.ringSize
            strokeWidth: 2
            value: FocusTimer.progress
            fgColour: root.phaseColour
            bgColour: Colours.palette.surfaceContainerHighest

            Behavior on clampedVal {
                Anim {}
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: FocusTimer.running ? FocusTimer.phaseIcon : (FocusTimer.active ? "pause" : FocusTimer.phaseIcon)
                color: root.phaseColour
                fontStyle: Tokens.font.icon.size(12).build()
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: root.compactReadout
            color: FocusTimer.running ? root.phaseColour : Colours.palette.onSurface
            font: Tokens.font.label.builders.small.weight(Font.DemiBold).build()
        }
    }
}
