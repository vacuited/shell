pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.modules.launcher.services

// Compact single-row M3 tonal inspector bar (zero Repeater churn on hover, smooth micro-animations)
StyledRect {
    id: root

    required property var item
    required property var controller

    readonly property var details: {
        void Emojis.revision;
        return root.item ? Emojis.getDetails(root.item) : null;
    }
    readonly property bool hasItem: root.details !== null
    readonly property bool isGlyph: root.details?.isGlyph ?? false
    readonly property bool isKaomoji: root.details?.isKaomoji ?? false
    readonly property bool isFavourite: root.details?.isFavourite ?? false
    readonly property bool canSkinTone: root.details?.canSkinTone ?? false
    readonly property string copyableMeta: {
        if (!root.details)
            return "";
        if (root.details.primaryAlias)
            return root.details.primaryAlias;
        if (root.details.emoticons && root.details.emoticons.length > 0)
            return root.details.emoticons[0];
        return "";
    }
    readonly property string subtitleText: {
        if (!root.details)
            return "";
        const parts = [];
        parts.push((root.isGlyph && root.details.glyphPack) ? root.details.glyphPack : root.details.categoryLabel);
        if (root.copyableMeta)
            parts.push(root.copyableMeta);
        if (root.details.codepoints)
            parts.push(root.details.codepoints);
        if (root.details.usageCount > 0)
            parts.push(`${root.details.usageCount}×`);
        return parts.join(" · ");
    }

    implicitHeight: 54
    color: Colours.tPalette.surfaceContainerHigh
    radius: Tokens.rounding.extraLarge
    clip: true

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.small + 2
        anchors.rightMargin: Tokens.padding.small + 2
        spacing: Tokens.spacing.medium

        // Left glyph badge (click to copy, Shift+click to auto-paste)
        StyledRect {
            id: glyphBadge

            Layout.fillWidth: false
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 40
            implicitHeight: 40
            radius: Tokens.rounding.large
            color: Colours.tPalette.surfaceContainer
            clip: true

            StateLayer {
                id: badgeState

                radius: glyphBadge.radius
                disabled: !root.hasItem
                onClicked: mouse => {
                    if (!root.item)
                        return;
                    if (mouse.modifiers & Qt.ShiftModifier)
                        root.controller.pasteItem(root.item);
                    else
                        root.controller.copyItem(root.item);
                }
            }

            Text {
                anchors.centerIn: parent
                width: root.isKaomoji ? parent.width - 6 : implicitWidth
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                renderType: Text.NativeRendering
                textFormat: Text.PlainText
                text: root.hasItem ? (root.details?.displayChar ?? "") : ""
                color: Colours.palette.onSurface
                font.family: root.isGlyph ? Tokens.font.mono.medium.family : Tokens.font.body.medium.family
                font.pixelSize: root.isKaomoji ? 12 : (root.isGlyph ? 21 : 24)
                fontSizeMode: root.isKaomoji ? Text.HorizontalFit : Text.FixedSize
                minimumPixelSize: 8
                scale: badgeState.pressed ? 0.92 : (badgeState.containsMouse ? 1.08 : 1.0)

                Behavior on scale {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
            }

            MaterialIcon {
                anchors.centerIn: parent
                visible: !root.hasItem
                text: "emoji_emotions"
                color: Colours.palette.onSurfaceVariant
                fontStyle: Tokens.font.icon.medium
            }
        }

        // Clean title + single-line metadata
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                renderType: Text.NativeRendering
                textFormat: Text.PlainText
                text: root.hasItem ? (root.details?.title ?? "") : qsTr("Select an emoji")
                font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                color: root.hasItem ? Colours.palette.onSurface : Colours.palette.onSurfaceVariant
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                visible: root.hasItem
                renderType: Text.NativeRendering
                textFormat: Text.PlainText
                text: root.subtitleText
                font: Tokens.font.label.small
                color: Colours.palette.onSurfaceVariant
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        // Inline 6-dot Fitzpatrick skin-tone bar (static Repeater, smooth swatch transitions)
        StyledRect {
            visible: root.canSkinTone
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: toneRow.implicitWidth + Tokens.padding.small * 2
            implicitHeight: 28
            radius: Tokens.rounding.full
            color: Colours.tPalette.surfaceContainer

            Row {
                id: toneRow

                anchors.centerIn: parent
                spacing: 5

                Repeater {
                    model: Emojis.skinTones

                    delegate: Item {
                        id: swatch

                        required property var modelData
                        required property int index

                        readonly property bool active: Emojis.skinToneIndex === swatch.modelData.id

                        width: 18
                        height: 18

                        Item {
                            anchors.centerIn: parent
                            width: 13
                            height: 13
                            scale: swatch.active ? 1.24 : (swatchMouse.containsMouse ? 1.08 : 1.0)

                            Behavior on scale {
                                Anim {
                                    type: Anim.FastEffects
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: swatch.modelData.color
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -1.5
                                radius: width / 2
                                color: "transparent"
                                border.width: 1.5
                                border.color: Colours.palette.primary
                                opacity: swatch.active ? 1 : 0

                                Behavior on opacity {
                                    Anim {
                                        type: Anim.FastEffects
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: swatchMouse

                            anchors.fill: parent
                            anchors.margins: -2
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Emojis.setSkinTone(swatch.modelData.id)
                        }
                    }
                }
            }
        }

        // Compact action buttons (Copy NF-class/emoticon, Auto-Paste, Favourite)
        RowLayout {
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignVCenter
            spacing: Tokens.spacing.extraSmall
            visible: root.hasItem

            IconButton {
                visible: root.copyableMeta !== ""
                Layout.fillWidth: false
                isRound: true
                type: IconButton.Tonal
                icon: "code"
                font: Tokens.font.icon.small
                padding: Tokens.padding.extraSmall + 2
                inactiveColour: Colours.palette.tertiaryContainer
                inactiveOnColour: Colours.palette.onTertiaryContainer
                onClicked: Emojis.copyTextDirect(root.copyableMeta, root.copyableMeta)
            }

            IconButton {
                Layout.fillWidth: false
                isRound: true
                type: IconButton.Tonal
                icon: "content_paste_go"
                font: Tokens.font.icon.small
                padding: Tokens.padding.extraSmall + 2
                inactiveColour: Colours.palette.secondaryContainer
                inactiveOnColour: Colours.palette.onSecondaryContainer
                onClicked: root.controller.pasteItem(root.item)
            }

            IconButton {
                Layout.fillWidth: false
                isRound: true
                isToggle: true
                checked: root.isFavourite
                type: IconButton.Tonal
                icon: "favorite"
                font: Tokens.font.icon.small
                padding: Tokens.padding.extraSmall + 2
                inactiveColour: Colours.tPalette.surfaceContainerHighest
                inactiveOnColour: Colours.palette.onSurfaceVariant
                activeColour: Colours.palette.primaryContainer
                activeOnColour: Colours.palette.primary
                onClicked: root.controller.toggleFavouriteItem(root.item)
            }
        }
    }
}
