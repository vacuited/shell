pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.modules.launcher.services

// Lightweight grid delegate: zero StateLayer/Shape/MouseArea overhead per tile,
// with smooth spring scale on hover/press driven by the parent GridView layer.
Item {
    id: root

    required property var modelData
    required property int index
    required property var controller

    readonly property bool isGlyph: root.modelData?.isGlyph ?? false
    readonly property bool isKaomoji: root.modelData?.isKaomoji ?? false
    readonly property bool isSelected: root.controller.currentIndex === root.index
    readonly property bool isHovered: root.controller.hoveredIndex === root.index
    readonly property bool isPressed: root.controller.pressedIndex === root.index
    readonly property bool isFavourite: {
        void Emojis.favRevision;
        return root.modelData ? !!Emojis._favSet[root.modelData.char] : false;
    }

    width: GridView.view ? GridView.view.cellWidth : 56
    height: GridView.view ? GridView.view.cellHeight : 56

    Text {
        anchors.centerIn: parent
        width: root.isKaomoji ? root.width - 10 : implicitWidth
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        text: {
            const d = root.modelData;
            if (!d)
                return "";
            return (d.canSkinTone && Emojis.skinToneIndex > 0) ? Emojis.applySkinTone(d.char, Emojis.skinToneIndex) : d.char;
        }
        color: (root.isGlyph || root.isKaomoji) && root.isSelected
            ? Colours.palette.primary
            : Colours.palette.onSurface
        font.family: root.isGlyph ? root.Tokens.font.mono.medium.family : root.Tokens.font.body.medium.family
        font.pixelSize: {
            const dim = Math.max(24, Math.min(root.width, root.height) - 6);
            if (root.isKaomoji)
                return 12;
            if (root.isGlyph)
                return Math.max(16, Math.round(dim * 0.48));
            return Math.max(18, Math.round(dim * 0.56));
        }
        fontSizeMode: root.isKaomoji ? Text.HorizontalFit : Text.FixedSize
        minimumPixelSize: 8
        scale: root.isPressed ? 0.86 : (root.isHovered ? 1.14 : 1.0)

        Behavior on scale {
            Anim {
                type: Anim.FastSpatial
            }
        }
    }

    // Subtle corner dot when favourited
    Rectangle {
        visible: root.isFavourite
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 6
        anchors.rightMargin: 6
        width: 5
        height: 5
        radius: 3
        color: Colours.palette.primary
        opacity: 0.9
    }
}
