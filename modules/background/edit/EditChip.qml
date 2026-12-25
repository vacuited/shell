pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components

StyledRect {
    id: root

    property string text: ""
    property string icon: ""
    property bool active: false
    property bool danger: false
    property bool compact: false
    property bool disabled: false

    signal clicked()

    readonly property bool iconOnly: icon !== "" && text === ""
    readonly property int hPad: iconOnly
        ? (compact ? Tokens.padding.small : Tokens.padding.medium)
        : (compact ? Tokens.padding.small + 3 : Tokens.padding.medium + 2)
    readonly property int vPad: compact ? Tokens.padding.extraSmall + 2 : Tokens.padding.small
    readonly property int targetHeight: Math.round(Math.max(compact ? 30 : 36, contentRow.implicitHeight + vPad * 2))
    readonly property color fgColor: danger
        ? Colours.palette.onErrorContainer
        : (active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface)

    implicitWidth: iconOnly
        ? Math.max(targetHeight, Math.round(contentRow.implicitWidth + hPad * 2))
        : Math.round(contentRow.implicitWidth + hPad * 2)
    implicitHeight: targetHeight

    radius: active ? Tokens.rounding.medium + 2 : Tokens.rounding.full
    color: danger
        ? Colours.palette.errorContainer
        : (active ? Colours.palette.primaryContainer : Qt.alpha(Colours.palette.surfaceContainerHighest, 0.55))
    border.width: (active || danger) ? 0 : 1
    border.color: Qt.alpha(Colours.palette.outlineVariant, 0.35)
    opacity: disabled ? 0.45 : 1.0

    Behavior on radius {
        Anim {
            type: Anim.FastSpatial
        }
    }

    Behavior on opacity {
        Anim {
            type: Anim.FastEffects
        }
    }

    StateLayer {
        disabled: root.disabled
        radius: root.radius
        color: root.fgColor
        onClicked: root.clicked()
    }

    RowLayout {
        id: contentRow

        anchors.centerIn: parent
        spacing: root.compact ? root.Tokens.spacing.extraSmall : Math.max(4, root.Tokens.spacing.small - 2)

        MaterialIcon {
            visible: root.icon !== ""
            text: root.icon
            fill: root.active ? 1 : 0
            color: root.fgColor
            fontStyle: root.Tokens.font.icon.small
            Layout.alignment: Qt.AlignVCenter
        }

        StyledText {
            visible: root.text !== ""
            text: root.text
            color: root.fgColor
            font: root.compact ? root.Tokens.font.label.small : root.Tokens.font.label.medium
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
