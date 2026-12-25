pragma ComponentBehavior: Bound

import QtQuick
import Caelestia
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property ScreenState screenState
    property var popouts
    property var utilities
    property bool anchoredLeft: false
    property bool sharesUtilitiesSide: true
    property real sideMargin: 0
    readonly property Props props: Props {}

    readonly property bool shouldBeActive: screenState.sidebar && Config.sidebar.enabled
    property bool keepAlive: false
    property real offsetScale: shouldBeActive ? 0 : 1

    onShouldBeActiveChanged: {
        if (shouldBeActive) {
            unloadTimer.stop();
            gcTimer.stop();
            keepAlive = true;
        }
    }

    onVisibleChanged: {
        if (!visible && !shouldBeActive) {
            if (GameMode.enabled) {
                unloadTimer.stop();
                keepAlive = false;
            } else {
                unloadTimer.restart();
            }
        }
    }

    Connections {
        target: GameMode
        function onEnabledChanged(): void {
            if (GameMode.enabled && !root.shouldBeActive && !root.visible) {
                unloadTimer.stop();
                root.keepAlive = false;
            }
        }
    }

    readonly property bool isAiTab: root.visible
        ? (content.item ? content.item.activeTab === "ai" : Visibilities.initialSidebarTab === "ai")
        : Visibilities.initialSidebarTab === "ai"

    visible: offsetScale < 0.999
    property real slideAmount: (-implicitWidth - Math.max(Config.border.thickness, sideMargin) - Tokens.spacing.medium) * offsetScale
    anchors.leftMargin: anchoredLeft ? slideAmount : 0
    anchors.rightMargin: anchoredLeft ? 0 : slideAmount
    implicitWidth: isAiTab
        ? Math.round(Tokens.sizes.sidebar.width * 1.18)
        : Tokens.sizes.sidebar.width
    opacity: 1 - offsetScale

    Behavior on implicitWidth {
        Anim { type: Anim.DefaultSpatial }
    }

    Behavior on offsetScale {
        Anim {}
    }

    property bool isStreaming: false

    Timer {
        id: unloadTimer

        interval: 45000
        repeat: false
        onTriggered: {
            if (!root.shouldBeActive && !root.visible)
                root.keepAlive = false;
        }
    }

    Timer {
        id: gcTimer

        interval: 600
        repeat: false
        onTriggered: gc()
    }

    QtObject {
        id: hiddenUtilitiesProxy
        readonly property real offsetScale: 1
    }

    Loader {
        id: content

        readonly property real innerMargin: Tokens.padding.large
        readonly property real outerMargin: GlobalConfig.appearance.islands
            ? innerMargin
            : CUtils.clamp(innerMargin - Config.border.thickness, 0, innerMargin)

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: outerMargin
        anchors.bottomMargin: (root.sharesUtilitiesSide && !GlobalConfig.appearance.islands) ? 0 : outerMargin
        anchors.leftMargin: root.anchoredLeft ? outerMargin : innerMargin
        anchors.rightMargin: root.anchoredLeft ? innerMargin : outerMargin

        active: root.shouldBeActive || root.visible || root.keepAlive || root.isStreaming
        onActiveChanged: {
            if (!active)
                gcTimer.restart();
        }

        sourceComponent: Content {
            implicitWidth: root.implicitWidth - content.anchors.leftMargin - content.anchors.rightMargin
            props: root.props
            screenState: root.screenState
            popouts: root.popouts
            utilities: (root.sharesUtilitiesSide && root.utilities) ? root.utilities : hiddenUtilitiesProxy
            onSidebarStreamingChanged: root.isStreaming = sidebarStreaming
        }
    }
}
