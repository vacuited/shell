pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

ColumnLayout {
    id: root

    property string label: ""
    property string icon: ""
    property real value: 0
    property real minVal: 0
    property real maxVal: 1
    property real step: 0.05
    property real defaultVal: 0
    property bool hasDefault: false
    property string valueText: ""
    property bool disabled: false
    property bool showStepDots: false

    signal valueEdited(real nextValue, bool commit)

    readonly property real span: Math.max(0.0001, root.maxVal - root.minVal)
    readonly property real normalizedValue: Math.max(0, Math.min(1, (root.value - root.minVal) / root.span))
    readonly property bool isModified: root.hasDefault && Math.abs(root.value - root.defaultVal) > Math.max(0.004, root.step * 0.25)

    function quantizeFromNorm(normV: real): real {
        const clampedNorm = Math.max(0, Math.min(1, normV));
        const raw = root.minVal + clampedNorm * root.span;
        if (root.step <= 0)
            return Math.max(root.minVal, Math.min(root.maxVal, raw));
        const steps = Math.round((raw - root.minVal) / root.step);
        const snapped = root.minVal + steps * root.step;
        return Math.max(root.minVal, Math.min(root.maxVal, Math.round(snapped * 1000) / 1000));
    }

    Layout.fillWidth: true
    spacing: root.Tokens.spacing.extraSmall + 2
    opacity: root.disabled ? 0.48 : 1.0

    Behavior on opacity {
        Anim {
            type: Anim.FastEffects
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small

        MaterialIcon {
            visible: root.icon !== ""
            text: root.icon
            fill: 1
            fontStyle: root.Tokens.font.icon.small
            color: Colours.palette.primary
            Layout.alignment: Qt.AlignVCenter
        }

        StyledText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.label
            color: Colours.palette.onSurface
            font: root.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
            elide: Text.ElideRight
            Layout.alignment: Qt.AlignVCenter
        }

        StyledRect {
            id: badgeRect

            Layout.fillWidth: false
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.max(54, Math.round(badgeRow.implicitWidth + root.Tokens.padding.small * 2 + 6))
            implicitHeight: 24
            radius: root.Tokens.rounding.full
            color: root.isModified
                ? Colours.palette.primaryContainer
                : Qt.alpha(Colours.palette.secondaryContainer, Colours.mode === ColoursImpl.Light ? 0.82 : 0.62)
            border.width: 1
            border.color: root.isModified
                ? Qt.alpha(Colours.palette.primary, 0.45)
                : Qt.alpha(Colours.palette.outlineVariant, 0.28)

            StateLayer {
                disabled: root.disabled || !root.isModified
                radius: badgeRect.radius
                color: Colours.palette.onPrimaryContainer
                onClicked: root.valueEdited(root.defaultVal, true)
            }

            RowLayout {
                id: badgeRow

                anchors.centerIn: parent
                spacing: 3

                StyledText {
                    text: root.valueText
                    color: root.isModified ? Colours.palette.onPrimaryContainer : Colours.palette.onSecondaryContainer
                    font: root.Tokens.font.mono.builders.small.weight(Font.DemiBold).build()
                    Layout.alignment: Qt.AlignVCenter
                }

                MaterialIcon {
                    visible: root.isModified
                    text: "restart_alt"
                    fontStyle: root.Tokens.font.icon.small
                    color: Colours.palette.onPrimaryContainer
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }

    CustomMouseArea {
        Layout.fillWidth: true
        implicitHeight: 28
        enabled: !root.disabled

        function onWheel(event: WheelEvent): void {
            if (root.disabled)
                return;
            const delta = event.angleDelta.y > 0 ? root.step : -root.step;
            const next = Math.max(root.minVal, Math.min(root.maxVal, Math.round((root.value + delta) * 1000) / 1000));
            root.valueEdited(next, true);
        }

        StyledSlider {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 14
            radius: root.Tokens.rounding.medium
            from: 0
            to: 1
            stepSize: (root.showStepDots && root.step > 0 && Math.round(root.span / root.step) <= 12)
                ? (root.step / root.span)
                : 0
            value: root.normalizedValue
            enabled: !root.disabled

            onInteraction: v => root.valueEdited(root.quantizeFromNorm(v), false)
            onReleased: v => root.valueEdited(root.quantizeFromNorm(v), true)
        }
    }
}
