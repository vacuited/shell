import QtQuick
import Caelestia.Config
import qs.components

Item {
    id: root

    required property ScreenState screenState
    required property bool fullscreen
    required property Item sidebarPanel
    property bool sharesSidebarSide: true
    property alias osdPanel: content.osdPanel
    property alias sessionPanel: content.sessionPanel
    property alias utilitiesPanel: content.utilitiesPanel

    visible: height > 0
    readonly property real baseTopMargin: -5
    anchors.topMargin: (GlobalConfig.appearance.islands || content.nonAnimHeight > 0) ? 0 : baseTopMargin
    implicitWidth: (!GlobalConfig.appearance.islands && sharesSidebarSide && sidebarPanel.visible) ? Math.max(sidebarPanel.width, content.implicitWidth) : content.implicitWidth
    implicitHeight: content.implicitHeight

    Content {
        id: content

        anchors.topMargin: Math.max(0, -root.anchors.topMargin)
        screenState: root.screenState
        fullscreen: root.fullscreen
    }

    Behavior on anchors.topMargin {
        Anim {}
    }
}
