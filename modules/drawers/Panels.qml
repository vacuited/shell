import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.modules.bar as Bar
import qs.modules.dashboard as Dashboard
import qs.modules.launcher as Launcher
import qs.modules.notifications as Notifications
import qs.modules.osd as Osd
import qs.modules.session as Session
import qs.modules.sidebar as Sidebar
import qs.modules.utilities as Utilities
import qs.modules.bar.popouts as BarPopouts
import qs.modules.utilities.toasts as Toasts
import qs.modules.notch as Notch

Item {
    id: root

    required property ShellScreen screen
    Config.screen: screen.name
    required property ScreenState screenState
    required property Bar.BarWrapper bar
    required property real borderThickness
    required property bool fullscreen

    readonly property alias osd: osd
    readonly property alias osdWrapper: osdWrapper
    readonly property alias notifications: notifications
    readonly property alias session: session
    readonly property alias sessionWrapper: sessionWrapper
    readonly property alias launcher: launcher
    readonly property alias dashboard: dashboard
    readonly property alias notch: notch
    readonly property alias popouts: popoutsWrapper.content
    readonly property alias popoutsWrapper: popoutsWrapper
    readonly property alias utilities: utilities
    readonly property alias toasts: toasts
    readonly property alias sidebar: sidebar
    readonly property alias workspaceOverview: workspaceOverview

    readonly property int islandGap: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0

    readonly property string sidebarPos: Config.sidebar.position ?? "auto"
    readonly property bool sidebarOnLeft: sidebarPos === "left" || (sidebarPos !== "right" && Config.bar.position === "right")
    readonly property bool sidePanelsOnLeft: Config.bar.position === "right"
    readonly property bool sidebarSharesUtilitiesSide: sidebarOnLeft === sidePanelsOnLeft
    readonly property real sharedSidebarShift: sidebarSharesUtilitiesSide ? sidebar.width * (1 - sidebar.offsetScale) : 0

    readonly property real leftMargin: anchors.leftMargin
    readonly property real rightMargin: anchors.rightMargin
    readonly property real topMargin: anchors.topMargin
    readonly property real bottomMargin: anchors.bottomMargin

    anchors.fill: parent
    anchors.leftMargin: Config.bar.position === "left" ? (bar.implicitWidth + (GlobalConfig.appearance.islands ? islandGap : 0)) : (GlobalConfig.appearance.islands ? islandGap : borderThickness)
    anchors.rightMargin: Config.bar.position === "right" ? (bar.implicitWidth + (GlobalConfig.appearance.islands ? islandGap : 0)) : (GlobalConfig.appearance.islands ? islandGap : borderThickness)
    anchors.topMargin: Config.bar.position === "top" ? (bar.implicitHeight + (GlobalConfig.appearance.islands ? islandGap : 0)) : (GlobalConfig.appearance.islands ? islandGap : borderThickness)
    anchors.bottomMargin: Config.bar.position === "bottom" ? (bar.implicitHeight + (GlobalConfig.appearance.islands ? islandGap : 0)) : (GlobalConfig.appearance.islands ? islandGap : borderThickness)

    states: [
        State {
            name: "right"
            Config.screen: root.screen.name
            when: Config.bar.position === "right"

            AnchorChanges {
                target: osdWrapper
                anchors.left: parent.left
                anchors.right: undefined
            }
            AnchorChanges {
                target: osd
                anchors.left: parent.left
                anchors.right: undefined
            }
            AnchorChanges {
                target: notifications
                anchors.left: parent.left
                anchors.right: undefined
            }
            AnchorChanges {
                target: sessionWrapper
                anchors.left: parent.left
                anchors.right: undefined
            }
            AnchorChanges {
                target: session
                anchors.left: parent.left
                anchors.right: undefined
            }
            AnchorChanges {
                target: utilities
                anchors.left: parent.left
                anchors.right: undefined
            }
            AnchorChanges {
                target: toasts
                anchors.left: parent.left
                anchors.right: undefined
            }
            PropertyChanges {
                target: toasts
                anchors.leftMargin: Tokens.padding.medium + ((root.sidebarOnLeft && sidebar.visible) ? sidebar.width * (1 - sidebar.offsetScale) : 0)
                anchors.rightMargin: 0
            }
            AnchorChanges {
                target: workspaceOverview
                anchors.left: undefined
                anchors.right: parent.right
            }
        },

        State {
            name: "bottom"
            Config.screen: root.screen.name
            when: Config.bar.position === "bottom"

            AnchorChanges {
                target: notifications
                anchors.top: undefined
                anchors.bottom: parent.bottom
            }
            AnchorChanges {
                target: utilities
                anchors.bottom: undefined
                anchors.top: parent.top
            }
            AnchorChanges {
                target: toasts
                anchors.left: parent.left
                anchors.right: undefined
            }
            PropertyChanges {
                target: toasts
                anchors.leftMargin: Tokens.padding.medium + ((root.sidebarOnLeft && sidebar.visible) ? sidebar.width * (1 - sidebar.offsetScale) : 0)
                anchors.rightMargin: 0
            }
        }
    ]

    Item {
        id: osdWrapper

        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.leftMargin: root.sidePanelsOnLeft ? (root.sharedSidebarShift + session.width * (1 - session.offsetScale)) : 0
        anchors.rightMargin: !root.sidePanelsOnLeft ? (root.sharedSidebarShift + session.width * (1 - session.offsetScale)) : 0
        clip: (root.sidebarSharesUtilitiesSide && sidebar.visible) || session.visible

        implicitWidth: osd.implicitWidth * (1 - osd.offsetScale)
        implicitHeight: osd.implicitHeight
        visible: osd.offsetScale < 1

        Osd.Wrapper {
            id: osd

            screen: root.screen
            screenState: root.screenState
            sidebarOrSessionVisible: (root.sidebarSharesUtilitiesSide && sidebar.visible) || session.visible

            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
        }
    }

    Notifications.Wrapper {
        id: notifications

        property bool shouldPush: popoutsWrapper.offsetScale < 1 && !popoutsWrapper.content.isDockPopout && !(root.sidebarSharesUtilitiesSide && sidebar.visible) && popoutsWrapper.content.currentSection === "end"

        screenState: root.screenState
        fullscreen: root.fullscreen
        sidebarPanel: sidebar
        sharesSidebarSide: root.sidebarSharesUtilitiesSide
        osdPanel: osdWrapper
        sessionPanel: sessionWrapper
        utilitiesPanel: utilities

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: (Config.bar.position === "top" && shouldPush) ? (popoutsWrapper.implicitHeight + Tokens.spacing.medium) : 0
        anchors.bottomMargin: (Config.bar.position === "bottom" && shouldPush) ? (popoutsWrapper.implicitHeight + Tokens.spacing.medium) : 0
    }

    Item {
        id: sessionWrapper

        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.leftMargin: root.sidePanelsOnLeft ? root.sharedSidebarShift : 0
        anchors.rightMargin: !root.sidePanelsOnLeft ? root.sharedSidebarShift : 0
        clip: root.sidebarSharesUtilitiesSide && sidebar.visible

        implicitWidth: session.implicitWidth * (1 - session.offsetScale)
        implicitHeight: session.implicitHeight
        visible: session.offsetScale < 1

        Session.Wrapper {
            id: session

            screenState: root.screenState
            sidebarVisible: root.sidebarSharesUtilitiesSide && sidebar.visible

            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
        }
    }

    Launcher.Wrapper {
        id: launcher

        screen: root.screen
        screenState: root.screenState
        panels: root

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
    }

    Dashboard.Wrapper {
        id: dashboard

        screenState: root.screenState

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
    }

    Notch.Wrapper {
        id: notch

        screen: root.screen
        screenState: root.screenState
        fullscreen: root.bar.fullscreen
    }

    BarPopouts.ClipWrapper {
        id: popoutsWrapper

        screen: root.screen
        bar: root.bar
        borderThickness: root.borderThickness
        screenState: root.screenState
    }

    Utilities.Wrapper {
        id: utilities

        screenState: root.screenState
        sidebar: sidebar
        popouts: popoutsWrapper.content
        sharesSidebarSide: root.sidebarSharesUtilitiesSide

        anchors.bottom: parent.bottom
        anchors.right: parent.right
    }

    Toasts.Toasts {
        id: toasts

        anchors.bottom: (root.sidebarSharesUtilitiesSide && sidebar.visible) ? parent.bottom : utilities.top
        anchors.right: parent.right
        anchors.margins: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium + ((!root.sidebarOnLeft && sidebar.visible) ? sidebar.width * (1 - sidebar.offsetScale) : 0)
    }

    Sidebar.Wrapper {
        id: sidebar

        screenState: root.screenState
        popouts: popoutsWrapper.content
        utilities: utilities
        anchoredLeft: root.sidebarOnLeft
        sharesUtilitiesSide: root.sidebarSharesUtilitiesSide

        anchors.top: root.sidebarSharesUtilitiesSide ? (Config.bar.position === "bottom" ? utilities.bottom : notifications.bottom) : parent.top
        anchors.bottom: root.sidebarSharesUtilitiesSide ? (Config.bar.position === "bottom" ? notifications.top : utilities.top) : parent.bottom
        anchors.left: root.sidebarOnLeft ? parent.left : undefined
        anchors.right: root.sidebarOnLeft ? undefined : parent.right
        property bool shouldPush: popoutsWrapper.offsetScale < 1 && !popoutsWrapper.content.isDockPopout && popoutsWrapper.content.currentSection === (root.sidebarOnLeft ? "start" : "end")

        anchors.topMargin: {
            if (Config.bar.position === "top" && shouldPush)
                return popoutsWrapper.implicitHeight + Tokens.spacing.medium;
            if (!root.sidebarSharesUtilitiesSide)
                return 0;
            return Config.bar.position === "bottom" ? -4 : -notifications.anchors.topMargin;
        }
        anchors.bottomMargin: (Config.bar.position === "bottom" && shouldPush) ? (popoutsWrapper.implicitHeight + Tokens.spacing.medium) : 0
    }

    WorkspaceOverview {
        id: workspaceOverview
        screen: root.screen

        anchors.left: parent.left
    }
}
