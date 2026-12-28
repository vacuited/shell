pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.utils
import qs.modules.bar.popouts as BarPopouts

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen

    Config.screen: screen.name

    readonly property bool disabled: Strings.testRegexList(Config.bar.excludedScreens, screen.name)
    readonly property string position: Config.bar.position
    readonly property var barContent: content.item

    readonly property bool isIslands: GlobalConfig.appearance.islands
    readonly property int islandGap: isIslands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
    readonly property int islandPad: Math.max(0, GlobalConfig.appearance.islandBarPadding)
    readonly property int padding: isIslands ? islandPad : Math.max(Tokens.padding.small, Config.border.thickness)
    readonly property int contentWidth: Math.round(Tokens.sizes.bar.innerWidth) + padding * 2
    readonly property int openThickness: contentWidth + islandGap
    readonly property real hideProgress: isIslands ? (1 - Math.max(0, Math.min(1, (isHorizontal ? height : width) / Math.max(1, openThickness)))) : 0
    readonly property real hideRetractMargin: isIslands ? (4 * hideProgress) : 0
    readonly property int exclusiveZone: !disabled && (Config.bar.persistent || screenState.bar) ? contentWidth + islandGap : (isIslands ? 0 : Config.border.thickness)
    readonly property real contentX: content.x
    readonly property real contentY: content.y
    property real dynamicNotchWidth: 0
    property bool autoInlineNotchActive: false
    property bool dashboardYielding: false
    property real dashboardYieldLeft: 0
    property real dashboardYieldRight: 0
    property real dashboardRetractDist: 0

    readonly property var islandSections: (content.item as Bar)?.sections ?? []
    readonly property var islandGroups: (content.item as Bar)?.islandGroups ?? []
    readonly property var widgetEntries: (content.item as Bar)?.widgetEntries ?? []
    readonly property bool hasNotchEntry: (content.item as Bar)?.hasNotchEntry ?? false
    readonly property bool notchUsesDynamicAnchor: (content.item as Bar)?.notchUsesDynamicAnchor ?? false
    readonly property Item activeNotchAnchorItem: (content.item as Bar)?.activeNotchAnchorItem ?? null
    readonly property string explicitNotchSection: (content.item as Bar)?.explicitNotchSection ?? ""
    readonly property bool hasNonNotchCenterEntries: (content.item as Bar)?.hasNonNotchCenterEntries ?? false
    readonly property real startNonNotchWidth: (content.item as Bar)?.startNonNotchWidth ?? 0
    readonly property real centerNonNotchWidth: (content.item as Bar)?.centerNonNotchWidth ?? 0
    readonly property real endNonNotchWidth: (content.item as Bar)?.endNonNotchWidth ?? 0
    readonly property bool isEditDragging: Boolean((content.item as Bar)?.editPreview?.active || ((content.item as Bar)?.settleEntryId ?? "") !== "")
    readonly property var liftedVisualRect: (content.item as Bar)?.liftedVisualRect ?? ({ valid: false, x: 0, y: 0, width: 0, height: 0 })
    readonly property bool shouldBeVisible: !fullscreen && !disabled && (Config.bar.persistent || screenState.bar || isHovered)
    property bool isHovered

    readonly property bool isHorizontal: Config.bar.position === "top" || Config.bar.position === "bottom"
    readonly property int clampedThickness: Math.max(Config.border.minThickness, Math.round(isHorizontal ? implicitHeight : implicitWidth))
    readonly property int clampedWidth: isHorizontal ? root.width : clampedThickness
    readonly property int clampedHeight: isHorizontal ? clampedThickness : root.height

    function closeTray(): void {
        (content.item as Bar)?.closeTray();
    }

    function checkPopout(pos: real): void {
        (content.item as Bar)?.checkPopout(pos);
    }

    function handleWheel(pos: real, angleDelta: point): void {
        (content.item as Bar)?.handleWheel(pos, angleDelta);
    }

    property bool initialized: false
    property bool _animVisible: shouldBeVisible
    Component.onCompleted: Qt.callLater(() => root.initialized = true)
    onShouldBeVisibleChanged: {
        const nextType = shouldBeVisible ? Anim.DefaultSpatial : Anim.Emphasized;
        widthAnim.type = nextType;
        heightAnim.type = nextType;
        _animVisible = shouldBeVisible;
    }

    clip: !root.isEditDragging
    visible: isHorizontal ? height > (isIslands ? 0 : Config.border.thickness) : width > (isIslands ? 0 : Config.border.thickness)
    implicitWidth: isHorizontal ? 0 : (_animVisible ? openThickness : (fullscreen || isIslands ? 0 : Config.border.thickness))
    implicitHeight: isHorizontal ? (_animVisible ? openThickness : (fullscreen || isIslands ? 0 : Config.border.thickness)) : 0

    Behavior on implicitWidth {
        enabled: root.initialized && !root.isHorizontal

        Anim {
            id: widthAnim
            type: Anim.DefaultSpatial
        }
    }

    Behavior on implicitHeight {
        enabled: root.initialized && root.isHorizontal

        Anim {
            id: heightAnim
            type: Anim.DefaultSpatial
        }
    }

    Component {
        id: horizontalBar

        Bar {
            anchors.fill: parent
            screen: root.screen
            screenState: root.screenState
            popouts: root.popouts
            fullscreen: root.fullscreen
            dynamicNotchWidth: root.dynamicNotchWidth
            autoInlineNotchActive: root.autoInlineNotchActive
            dashboardYielding: root.dashboardYielding
            dashboardYieldLeft: root.dashboardYieldLeft
            dashboardYieldRight: root.dashboardYieldRight
            dashboardRetractDist: root.dashboardRetractDist
        }
    }

    Component {
        id: verticalBar

        Bar {
            anchors.fill: parent
            screen: root.screen
            screenState: root.screenState
            popouts: root.popouts // qmllint disable incompatible-type
            fullscreen: root.fullscreen
            dynamicNotchWidth: root.dynamicNotchWidth
            autoInlineNotchActive: root.autoInlineNotchActive
            dashboardYielding: root.dashboardYielding
            dashboardYieldLeft: root.dashboardYieldLeft
            dashboardYieldRight: root.dashboardYieldRight
            dashboardRetractDist: root.dashboardRetractDist
        }
    }

    Loader {
        id: content

        active: root.shouldBeVisible || root.visible
        sourceComponent: root.isHorizontal ? horizontalBar : verticalBar

        width: root.isHorizontal ? root.width : root.contentWidth
        height: root.isHorizontal ? root.contentWidth : root.height

        states: [
            State {
                name: "left"
                Config.screen: root.screen.name
                when: Config.bar.position === "left"

                AnchorChanges {
                    target: content
                    anchors.left: undefined
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: undefined
                }
                PropertyChanges {
                    target: content
                    anchors.leftMargin: 0
                    anchors.rightMargin: root.hideRetractMargin
                    anchors.topMargin: 0
                    anchors.bottomMargin: 0
                }
            },
            State {
                name: "right"
                Config.screen: root.screen.name
                when: Config.bar.position === "right"

                AnchorChanges {
                    target: content
                    anchors.left: parent.left
                    anchors.right: undefined
                    anchors.top: parent.top
                    anchors.bottom: undefined
                }
                PropertyChanges {
                    target: content
                    anchors.leftMargin: root.hideRetractMargin
                    anchors.rightMargin: 0
                    anchors.topMargin: 0
                    anchors.bottomMargin: 0
                }
            },
            State {
                name: "top"
                Config.screen: root.screen.name
                when: Config.bar.position === "top"

                AnchorChanges {
                    target: content
                    anchors.left: parent.left
                    anchors.right: undefined
                    anchors.top: undefined
                    anchors.bottom: parent.bottom
                }
                PropertyChanges {
                    target: content
                    anchors.leftMargin: 0
                    anchors.rightMargin: 0
                    anchors.topMargin: 0
                    anchors.bottomMargin: root.hideRetractMargin
                }
            },
            State {
                name: "bottom"
                Config.screen: root.screen.name
                when: Config.bar.position === "bottom"

                AnchorChanges {
                    target: content
                    anchors.left: parent.left
                    anchors.right: undefined
                    anchors.top: parent.top
                    anchors.bottom: undefined
                }
                PropertyChanges {
                    target: content
                    anchors.leftMargin: 0
                    anchors.rightMargin: 0
                    anchors.topMargin: root.hideRetractMargin
                    anchors.bottomMargin: 0
                }
            }
        ]
    }
}
