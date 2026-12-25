pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

StyledRect {
    id: root

    property string label: ""
    property string sublabel: ""
    property string icon: ""
    property bool checked: false
    property bool disabled: false
    property bool compact: false

    signal toggled(bool nextChecked)

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    implicitHeight: Math.max(root.compact ? 42 : 50, Math.round(contentRow.implicitHeight + (root.compact ? root.Tokens.padding.small - 1 : root.Tokens.padding.small + 2) * 2))

    radius: root.Tokens.rounding.large
    color: {
        if (root.disabled)
            return Qt.alpha(Colours.palette.surfaceContainer, 0.38);
        if (root.checked)
            return Qt.alpha(Colours.palette.primaryContainer, Colours.mode === ColoursImpl.Light ? 0.48 : 0.34);
        return Qt.alpha(Colours.palette.surfaceContainerHighest, Colours.mode === ColoursImpl.Light ? 0.65 : 0.54);
    }
    border.width: 1
    border.color: root.checked && !root.disabled
        ? Qt.alpha(Colours.palette.primary, 0.50)
        : Qt.alpha(Colours.palette.outlineVariant, 0.28)
    opacity: root.disabled ? 0.48 : 1.0

    Behavior on border.color {
        CAnim {}
    }

    Behavior on opacity {
        Anim {
            type: Anim.FastEffects
        }
    }

    StateLayer {
        disabled: root.disabled
        radius: root.radius
        color: root.checked ? Colours.palette.primary : Colours.palette.onSurface
        onClicked: root.toggled(!root.checked)
    }

    RowLayout {
        id: contentRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: root.Tokens.padding.medium
        anchors.rightMargin: root.Tokens.padding.medium
        spacing: root.Tokens.spacing.small + 2

        StyledRect {
            visible: root.icon !== ""
            Layout.preferredWidth: root.compact ? 28 : 32
            Layout.preferredHeight: root.compact ? 28 : 32
            Layout.alignment: Qt.AlignVCenter
            radius: root.Tokens.rounding.medium
            color: root.checked
                ? Colours.palette.primaryContainer
                : Qt.alpha(Colours.palette.secondaryContainer, Colours.mode === ColoursImpl.Light ? 0.65 : 0.46)

            MaterialIcon {
                anchors.centerIn: parent
                text: root.icon
                fill: root.checked ? 1 : 0
                fontStyle: root.Tokens.font.icon.small
                color: root.checked ? Colours.palette.onPrimaryContainer : Colours.palette.onSecondaryContainer

                Behavior on fill {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            StyledText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.label
                color: Colours.palette.onSurface
                font: root.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                elide: Text.ElideRight
            }

            StyledText {
                visible: root.sublabel !== ""
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.sublabel
                color: Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.small
                elide: Text.ElideRight
            }
        }

        StyledSwitch {
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignVCenter
            checked: root.checked
            disabled: root.disabled
            cLayer: 2
            onToggled: root.toggled(checked)
        }
    }
}
