pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

StyledRect {
    id: root

    // Each entry: { key: string, label: string, icon?: string }
    property var options: []
    property string currentKey: ""
    property bool disabled: false
    property bool compact: false

    signal selected(string key)

    Layout.fillWidth: true
    implicitHeight: Math.round(segRow.implicitHeight + 8)
    radius: root.Tokens.rounding.full
    color: Colours.tPalette.surfaceContainerLow
    opacity: root.disabled ? 0.52 : 1.0

    Behavior on opacity {
        Anim {
            type: Anim.FastEffects
        }
    }

    ButtonRow {
        id: segRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        spacing: 4

        Repeater {
            model: root.options

            delegate: IconTextButton {
                id: segBtn

                required property var modelData
                required property int index

                readonly property string itemKey: String(segBtn.modelData.key ?? segBtn.modelData.id ?? "")
                readonly property string itemIcon: String(segBtn.modelData.icon ?? "")
                readonly property bool isActive: root.currentKey === segBtn.itemKey

                fillWidth: true
                isToggle: false
                isRound: true
                shapeMorph: true
                disabled: root.disabled
                type: IconTextButton.Tonal
                checked: segBtn.isActive
                internalChecked: segBtn.isActive
                icon: segBtn.itemIcon
                text: String(segBtn.modelData.label ?? "")
                font: root.compact
                    ? root.Tokens.font.label.builders.small.weight(segBtn.isActive ? Font.DemiBold : Font.Medium).build()
                    : root.Tokens.font.label.builders.medium.weight(segBtn.isActive ? Font.DemiBold : Font.Medium).build()
                horizontalPadding: root.compact ? root.Tokens.padding.small : root.Tokens.padding.medium
                verticalPadding: root.compact ? root.Tokens.padding.extraSmall + 1 : root.Tokens.padding.small
                defaultRadius: root.Tokens.rounding.full
                checkedRadius: root.Tokens.rounding.full
                pressedRadius: root.Tokens.rounding.medium
                activeColour: Colours.palette.primaryContainer
                activeOnColour: Colours.palette.onPrimaryContainer
                inactiveColour: "transparent"
                inactiveOnColour: Colours.palette.onSurfaceVariant
                disabledColour: segBtn.isActive ? Qt.alpha(Colours.palette.onSurface, 0.12) : "transparent"

                iconLabel.visible: segBtn.itemIcon !== ""
                spacing: segBtn.itemIcon !== "" ? root.Tokens.spacing.extraSmall + 2 : 0

                onClicked: root.selected(segBtn.itemKey)
            }
        }
    }
}
