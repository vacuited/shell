pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services

Item {
    id: root

    property bool open: false
    property string title: ""
    property string icon: "tune"
    property int headerShapeEnum: -1
    property Item wallpaper: null
    property real anchorX: 0
    property real anchorY: 0
    property real anchorWidth: 164
    property real anchorHeight: 164
    property real safeLeft: 0
    property real safeTop: 0
    property real safeRight: 1920
    property real safeBottom: 1080
    property int cardWidth: 336
    property int maxHeight: 620
    property bool preferLeft: false
    property string anchorKey: ""
    property alias footerData: footerHost.data
    default property alias contentData: innerCol.data

    readonly property bool effectiveTransparency: root.Tokens.transparency.enabled
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableShellTransparency)
    readonly property bool shellShadowEnabled: GlobalConfig.appearance.shadow !== false
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableHyprlandShadows)
    readonly property bool showing: root.open || animState.reveal > 0.005 || animState.opacityReveal > 0.005
    readonly property real revealProgress: animState.clampedReveal
    readonly property Item cardItem: popoverContainer

    signal closed()
    signal exitFinished()

    anchors.fill: parent
    z: 80
    visible: root.showing

    onOpenChanged: {
        if (root.open) {
            bodyFlick.contentY = 0;
            exitGuardTimer.stop();
            animState.positioned = false;
            Qt.callLater(() => {
                if (root.open) {
                    animState.reveal = 1;
                    animState.opacityReveal = 1;
                    positionArmTimer.restart();
                }
            });
        } else {
            positionArmTimer.stop();
            animState.positioned = false;
            animState.reveal = 0;
            animState.opacityReveal = 0;
            exitGuardTimer.restart();
        }
    }

    onAnchorKeyChanged: {
        if (root.open)
            bodyFlick.contentY = 0;
    }

    Component.onCompleted: {
        if (root.open) {
            Qt.callLater(() => {
                if (root.open) {
                    animState.reveal = 1;
                    animState.opacityReveal = 1;
                    positionArmTimer.restart();
                }
            });
        }
    }

    Item {
        id: animState

        property bool positioned: false
        property real reveal: 0
        property real opacityReveal: 0
        readonly property real clampedReveal: Math.max(0, Math.min(1, reveal))
        readonly property real clampedOpacity: Math.max(0, Math.min(1, opacityReveal))

        function checkExit(): void {
            if (!root.open && reveal <= 0.005 && opacityReveal <= 0.005) {
                exitGuardTimer.stop();
                Qt.callLater(() => {
                    if (!root.open)
                        root.exitFinished();
                });
            }
        }

        onRevealChanged: checkExit()
        onOpacityRevealChanged: checkExit()

        Behavior on reveal {
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on opacityReveal {
            Anim {
                type: Anim.FastEffects
            }
        }

        Timer {
            id: positionArmTimer

            interval: 32
            repeat: false
            onTriggered: {
                if (root.open)
                    animState.positioned = true;
            }
        }

        Timer {
            id: exitGuardTimer

            interval: 360
            repeat: false
            onTriggered: {
                if (!root.open)
                    root.exitFinished();
            }
        }
    }

    // Backdrop dismiss layer when clicking outside popover while unlocked.
    MouseArea {
        anchors.fill: parent
        enabled: root.open
        onClicked: root.closed()
    }

    Item {
        id: popoverContainer

        readonly property int padOuter: root.Tokens.padding.large
        readonly property int availableHeight: Math.max(220, Math.round(root.safeBottom - root.safeTop - 16))
        readonly property int maxCardHeight: Math.min(availableHeight, root.maxHeight)
        readonly property int footerH: footerHost.children.length > 0 ? Math.round(footerHost.implicitHeight + root.Tokens.spacing.small) : 0
        readonly property int cardHeight: Math.min(
            maxCardHeight,
            Math.max(120, Math.round(headerRow.implicitHeight + innerCol.implicitHeight + footerH + padOuter * 2 + root.Tokens.spacing.medium))
        )
        readonly property real safeRightClamped: Math.max(root.safeLeft + root.cardWidth, root.safeRight)
        readonly property real safeBottomClamped: Math.max(root.safeTop + 120, root.safeBottom)

        readonly property string placementSide: {
            const gap = root.Tokens.spacing.medium;
            const leftCand = root.anchorX - gap - root.cardWidth;
            const rightCand = root.anchorX + root.anchorWidth + gap;
            const canLeft = leftCand >= root.safeLeft;
            const canRight = rightCand + root.cardWidth <= popoverContainer.safeRightClamped;
            if (root.preferLeft) {
                if (canLeft)
                    return "left";
                if (canRight)
                    return "right";
            } else {
                if (canRight)
                    return "right";
                if (canLeft)
                    return "left";
            }
            const below = root.anchorY + root.anchorHeight + gap;
            if (below + popoverContainer.cardHeight <= popoverContainer.safeBottomClamped)
                return "below";
            const above = root.anchorY - gap - popoverContainer.cardHeight;
            if (above >= root.safeTop)
                return "above";
            return "center";
        }

        readonly property real targetX: {
            const gap = root.Tokens.spacing.medium;
            const side = popoverContainer.placementSide;
            let raw;
            if (side === "left")
                raw = root.anchorX - gap - root.cardWidth;
            else if (side === "right")
                raw = root.anchorX + root.anchorWidth + gap;
            else
                raw = Math.max(root.safeLeft, Math.min(popoverContainer.safeRightClamped - root.cardWidth, root.anchorX + (root.anchorWidth - root.cardWidth) * 0.5));
            const rounded = Math.round(raw);
            return isFinite(rounded) ? rounded : Math.round(root.safeLeft);
        }

        readonly property real targetY: {
            const gap = root.Tokens.spacing.medium;
            const side = popoverContainer.placementSide;
            let desiredY;
            if (side === "below")
                desiredY = root.anchorY + root.anchorHeight + gap;
            else if (side === "above")
                desiredY = root.anchorY - gap - popoverContainer.cardHeight;
            else
                desiredY = root.anchorY + (root.anchorHeight - popoverContainer.cardHeight) * 0.5;
            const clamped = Math.round(Math.max(root.safeTop, Math.min(popoverContainer.safeBottomClamped - popoverContainer.cardHeight, desiredY)));
            return isFinite(clamped) ? clamped : Math.round(root.safeTop);
        }

        x: targetX
        y: targetY
        width: root.cardWidth
        height: cardHeight
        opacity: animState.clampedOpacity
        scale: 0.94 + 0.06 * animState.reveal
        transformOrigin: {
            const side = popoverContainer.placementSide;
            if (side === "left")
                return Item.Right;
            if (side === "right")
                return Item.Left;
            if (side === "below")
                return Item.Top;
            if (side === "above")
                return Item.Bottom;
            return Item.Center;
        }

        Behavior on x {
            enabled: animState.positioned && root.open
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on y {
            enabled: animState.positioned && root.open
            Anim {
                type: Anim.FastSpatial
            }
        }

        transform: Translate {
            x: {
                const side = popoverContainer.placementSide;
                if (side === "left")
                    return (1 - animState.reveal) * 12;
                if (side === "right")
                    return -(1 - animState.reveal) * 12;
                return 0;
            }
            y: {
                const side = popoverContainer.placementSide;
                if (side === "below")
                    return -(1 - animState.reveal) * 10;
                if (side === "above" || side === "center")
                    return (1 - animState.reveal) * 10;
                return 0;
            }
        }

        WidgetSurface {
            id: surfaceBg

            anchors.fill: parent
            wallpaper: root.wallpaper
            weActive: Boolean(root.wallpaper?.weSurfaceActive ?? root.wallpaper?.weSurfaceVisible ?? false)
            surfaceStyle: root.effectiveTransparency ? "blur" : "material"
            blur: root.effectiveTransparency
            glassColor: Colours.palette.surface
            materialColor: Colours.palette.surface
            plateOpacity: root.effectiveTransparency ? Math.max(0.94, root.Tokens.transparency.base) : 1.0
            radius: root.Tokens.rounding.extraLarge + 2
            borderWidth: 0
            absX: popoverContainer.x
            absY: popoverContainer.y
            shadowEnabled: root.shellShadowEnabled
            shadowOpacity: 0.42
            shadowBlur: 0.72
            shadowVerticalOffset: 6
        }

        // Consume pointer events inside card so clicks do not dismiss or drag behind it.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: popoverContainer.padOuter
            spacing: root.Tokens.spacing.medium

            // Single-line borderless header (no redundant subtitle)
            RowLayout {
                id: headerRow

                Layout.fillWidth: true
                spacing: root.Tokens.spacing.small + 2

                Item {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    Layout.alignment: Qt.AlignVCenter

                    MaterialShape {
                        anchors.fill: parent
                        visible: root.headerShapeEnum >= 0
                        shape: root.headerShapeEnum >= 0 ? root.headerShapeEnum : MaterialShape.Circle
                        color: Colours.palette.primaryContainer
                    }

                    StyledRect {
                        anchors.fill: parent
                        visible: root.headerShapeEnum < 0
                        radius: root.Tokens.rounding.medium
                        color: Colours.palette.primaryContainer
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: root.icon
                        fill: 1
                        fontStyle: root.Tokens.font.icon.small
                        color: Colours.palette.onPrimaryContainer
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    text: root.title
                    font: root.Tokens.font.title.builders.small.weight(Font.DemiBold).build()
                    color: Colours.palette.onSurface
                    elide: Text.ElideRight
                }

                IconButton {
                    Layout.alignment: Qt.AlignVCenter
                    icon: "close"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    padding: root.Tokens.padding.extraSmall + 3
                    font: root.Tokens.font.icon.small
                    onClicked: root.closed()
                }
            }

            // Smooth scrollable body with dynamic top/bottom alpha edge fades
            Item {
                id: flickWrap

                readonly property real fadePx: 24
                readonly property real fadeRatio: height > 1 ? Math.min(0.18, fadePx / height) : 0.08
                readonly property real topFadeRaw: Math.max(0, Math.min(1, bodyFlick.contentY / fadePx))
                readonly property real remainingScroll: Math.max(0, bodyFlick.contentHeight - bodyFlick.height - bodyFlick.contentY)
                readonly property real bottomFadeRaw: (bodyFlick.contentHeight > bodyFlick.height + 1)
                    ? Math.max(0, Math.min(1, remainingScroll / fadePx))
                    : 0

                property real topFade: topFadeRaw
                property real bottomFade: bottomFadeRaw

                Layout.fillWidth: true
                Layout.fillHeight: true

                Behavior on topFade {
                    Anim {
                        type: Anim.FastEffects
                    }
                }

                Behavior on bottomFade {
                    Anim {
                        type: Anim.FastEffects
                    }
                }

                Rectangle {
                    id: scrollFadeMask

                    anchors.fill: bodyFlick
                    visible: false
                    layer.enabled: true
                    layer.smooth: true

                    gradient: Gradient {
                        orientation: Gradient.Vertical

                        GradientStop {
                            position: 0.0
                            color: Qt.rgba(0, 0, 0, 1.0 - flickWrap.topFade)
                        }
                        GradientStop {
                            position: flickWrap.fadeRatio
                            color: Qt.rgba(0, 0, 0, 1.0)
                        }
                        GradientStop {
                            position: 1.0 - flickWrap.fadeRatio
                            color: Qt.rgba(0, 0, 0, 1.0)
                        }
                        GradientStop {
                            position: 1.0
                            color: Qt.rgba(0, 0, 0, 1.0 - flickWrap.bottomFade)
                        }
                    }
                }

                Flickable {
                    id: bodyFlick

                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: Math.ceil(innerCol.implicitHeight)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.VerticalFlick
                    maximumFlickVelocity: 2800

                    layer.enabled: width > 0 && height > 0
                    layer.effect: Mask {
                        maskSource: scrollFadeMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                        autoPaddingEnabled: false
                    }

                    StyledScrollBar.vertical: StyledScrollBar {
                        flickable: bodyFlick
                    }

                    ColumnLayout {
                        id: innerCol

                        width: bodyFlick.width
                        spacing: root.Tokens.spacing.small + 2
                    }
                }
            }

            RowLayout {
                id: footerHost

                visible: children.length > 0
                Layout.fillWidth: true
                spacing: root.Tokens.spacing.small
            }
        }
    }
}
