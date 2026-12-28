pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components

StyledRect {
    id: root

    default property alias contentData: innerCol.data
    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property alias headerAccessory: headerAccessoryHost.data
    property alias contentSpacing: innerCol.spacing
    property int cardPadding: Tokens.padding.medium

    Layout.fillWidth: true
    implicitHeight: Math.round(outerCol.implicitHeight + root.cardPadding * 2)

    radius: Tokens.rounding.extraLarge
    color: Colours.tPalette.surfaceContainer

    ColumnLayout {
        id: outerCol

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.cardPadding
        spacing: root.Tokens.spacing.small

        RowLayout {
            visible: root.title !== "" || headerAccessoryHost.children.length > 0
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            StyledRect {
                visible: root.icon !== ""
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                Layout.alignment: Qt.AlignVCenter
                radius: root.Tokens.rounding.small + 2
                color: Qt.alpha(Colours.palette.primaryContainer, 0.82)

                MaterialIcon {
                    anchors.centerIn: parent
                    text: root.icon
                    fill: 1
                    fontStyle: root.Tokens.font.icon.small
                    color: Colours.palette.onPrimaryContainer
                }
            }

            StyledText {
                visible: root.title !== "" && root.subtitle === ""
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                text: root.title
                color: Colours.palette.onSurface
                font: root.Tokens.font.label.builders.large.weight(Font.DemiBold).build()
                elide: Text.ElideRight
            }

            ColumnLayout {
                visible: root.subtitle !== ""
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                StyledText {
                    visible: root.title !== ""
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.title
                    color: Colours.palette.onSurface
                    font: root.Tokens.font.label.builders.large.weight(Font.DemiBold).build()
                    elide: Text.ElideRight
                }

                StyledText {
                    visible: root.subtitle !== ""
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.subtitle
                    color: Colours.palette.onSurfaceVariant
                    font: root.Tokens.font.label.small
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                id: headerAccessoryHost

                Layout.fillWidth: false
                Layout.alignment: Qt.AlignVCenter
                spacing: root.Tokens.spacing.extraSmall
            }
        }

        ColumnLayout {
            id: innerCol

            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small
        }
    }
}
