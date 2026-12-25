pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

Item {
    id: hudRoot

    property ShellScreen targetScreen: null
    property string screenName: targetScreen ? targetScreen.name : ""

    readonly property bool dockAtTop: hudRoot.Config.bar.position === "bottom"
    readonly property bool sheetOpen: Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab !== ""
    readonly property bool sheetVisible: hudRoot.sheetOpen || animState.sheetProgress > 0.005
    readonly property bool effectiveTransparency: hudRoot.Tokens.transparency.enabled
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableShellTransparency)
    readonly property bool shadowEnabled: GlobalConfig.appearance.shadow !== false
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableHyprlandShadows)
    readonly property color glassSurfaceColor: hudRoot.effectiveTransparency
        ? Colours.tPalette.surfaceContainer
        : Colours.palette.surfaceContainer
    readonly property color glassBorderColor: Qt.alpha(
        Colours.palette.outlineVariant,
        Colours.mode === ColoursImpl.Light ? 0.55 : 0.45
    )

    // Exposed geometry for tight Wayland input masking
    readonly property real dockMaskX: hudColumn.x + dockPill.x
    readonly property real dockMaskY: hudColumn.y + dockPill.y
    readonly property real dockMaskW: dockPill.width
    readonly property real dockMaskH: dockPill.height
    readonly property real sheetMaskX: hudColumn.x + sheetCard.x
    readonly property real sheetMaskY: hudColumn.y + sheetCard.y
    readonly property real sheetMaskW: sheetCard.width
    readonly property real sheetMaskH: sheetCard.height
    readonly property real revealProgress: animState.reveal

    signal blurRuleInvalidated()

    property string displayedTab: Visibilities.desktopEditTab
    property bool animatePillSlide: false
    property int lastTabIndex: -1

    readonly property list<var> editTabs: [
        { key: "widgets", label: qsTr("Widgets"), icon: "widgets" },
        { key: "taskbar", label: qsTr("Taskbar"), icon: "dock_to_bottom" },
        { key: "notch", label: qsTr("Notch"), icon: "graphic_eq" },
        { key: "layout", label: qsTr("Layout"), icon: "dashboard_customize" }
    ]

    readonly property int activeTabIndex: {
        const key = Visibilities.desktopEditTab;
        for (let i = 0; i < editTabs.length; i++) {
            if (editTabs[i].key === key)
                return i;
        }
        return -1;
    }

    readonly property Item activeTabItem: activeTabIndex >= 0
        ? tabRepeater.itemAt(activeTabIndex)
        : null

    function startEntrance(): void {
        Qt.callLater(() => {
            animState.reveal = Visibilities.desktopWidgetsUnlocked ? 1 : 0;
        });
    }

    function tabTitleFor(key: string): string {
        for (let i = 0; i < editTabs.length; i++) {
            if (editTabs[i].key === key)
                return editTabs[i].label;
        }
        return "";
    }

    function tabIconFor(key: string): string {
        for (let i = 0; i < editTabs.length; i++) {
            if (editTabs[i].key === key)
                return editTabs[i].icon;
        }
        return "tune";
    }

    function tabSubtitleFor(key: string): string {
        const cfg = (hudRoot.screenName !== "" ? GlobalConfig.forScreen(hudRoot.screenName) : null) ?? GlobalConfig;
        if (key === "widgets") {
            const style = String(cfg.background.desktopWidgets.surfaceStyle || "glass");
            const sc = Number(cfg.background.desktopWidgets.scale ?? 1.0).toFixed(2);
            return qsTr("Surface: %1 · Scale %2×").arg(style.charAt(0).toUpperCase() + style.slice(1)).arg(sc);
        }
        if (key === "taskbar") {
            const pos = String(cfg.bar.position || "top");
            const style = GlobalConfig.appearance.islands
                ? String(GlobalConfig.appearance.islandMode || "unified")
                : "classic";
            return qsTr("%1 edge · %2 style")
                .arg(pos.charAt(0).toUpperCase() + pos.slice(1))
                .arg(style.charAt(0).toUpperCase() + style.slice(1));
        }
        if (key === "notch") {
            const mode = String(cfg.notch.expandMode ?? "hover");
            return qsTr("%1 · Expand: %2")
                .arg((cfg.notch.enabled ?? true) ? qsTr("Active") : qsTr("Disabled"))
                .arg(mode.charAt(0).toUpperCase() + mode.slice(1));
        }
        if (key === "layout") {
            const sc = Number(GlobalConfig.appearance.scale ?? 1.0).toFixed(2);
            const sb = String(cfg.sidebar.position ?? "auto");
            return qsTr("UI Scale %1× · Sidebar %2")
                .arg(sc)
                .arg(sb.charAt(0).toUpperCase() + sb.slice(1));
        }
        return "";
    }

    function toggleTab(key: string): void {
        Visibilities.desktopEditTab = (Visibilities.desktopEditTab === key) ? "" : key;
    }

    Config.screen: hudRoot.screenName
    Tokens.screen: hudRoot.screenName

    onEffectiveTransparencyChanged: hudRoot.blurRuleInvalidated()

    Connections {
        target: hudRoot.Tokens.transparency
        function onBlurEnabledChanged(): void {
            hudRoot.blurRuleInvalidated();
        }
        function onBaseChanged(): void {
            hudRoot.blurRuleInvalidated();
        }
    }

    Connections {
        target: Visibilities

        function onDesktopWidgetsUnlockedChanged(): void {
            if (Visibilities.desktopWidgetsUnlocked)
                Visibilities.desktopEditKeepLoaded = true;
            animState.reveal = Visibilities.desktopWidgetsUnlocked ? 1 : 0;
        }

        function onDesktopEditTabChanged(): void {
            const nextTab = Visibilities.desktopEditTab;
            const nextIdx = hudRoot.activeTabIndex;
            if (nextTab !== "") {
                hudRoot.animatePillSlide = (hudRoot.lastTabIndex >= 0 && nextIdx >= 0 && hudRoot.lastTabIndex !== nextIdx);
                if (hudRoot.displayedTab !== nextTab) {
                    const wasOpen = hudRoot.displayedTab !== "" && animState.sheetProgress > 0.25;
                    hudRoot.displayedTab = nextTab;
                    if (wasOpen)
                        tabSwapAnim.restart();
                }
                hudRoot.lastTabIndex = nextIdx;
            } else {
                hudRoot.animatePillSlide = false;
                hudRoot.lastTabIndex = -1;
            }
        }
    }

    // Internal animation state host (kept off root for Qt 6.12 safety)
    Item {
        id: animState

        property real reveal: 0
        property real sheetProgress: hudRoot.sheetOpen ? 1 : 0
        property real contentOpacity: 1
        property real contentSlideY: 0

        readonly property real clampedReveal: Math.max(0, Math.min(1, reveal))
        readonly property real clampedSheet: Math.max(0, Math.min(1, sheetProgress))

        onRevealChanged: {
            if (!Visibilities.desktopWidgetsUnlocked && reveal <= 0.001) {
                Qt.callLater(() => {
                    if (!Visibilities.desktopWidgetsUnlocked && animState.reveal <= 0.001)
                        Visibilities.desktopEditKeepLoaded = false;
                });
            }
        }

        onSheetProgressChanged: {
            if (!hudRoot.sheetOpen && sheetProgress <= 0.001)
                hudRoot.displayedTab = "";
        }

        Behavior on reveal {
            Anim {
                type: Anim.DefaultSpatial
            }
        }

        Behavior on sheetProgress {
            Anim {
                type: Anim.DefaultSpatial
            }
        }

        ParallelAnimation {
            id: tabSwapAnim

            NumberAnimation {
                target: animState
                property: "contentOpacity"
                from: 0.0
                to: 1.0
                duration: hudRoot.Tokens.anim.durations.expressiveFastEffects
                easing: hudRoot.Tokens.anim.expressiveFastEffects
            }

            NumberAnimation {
                target: animState
                property: "contentSlideY"
                from: 10
                to: 0
                duration: hudRoot.Tokens.anim.durations.expressiveFastSpatial
                easing: hudRoot.Tokens.anim.expressiveFastSpatial
            }
        }
    }

    Item {
        id: hudColumn

        readonly property int hudGap: hudRoot.Tokens.spacing.small + 4
        readonly property int shadowPad: 22

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: hudRoot.dockAtTop ? parent.top : undefined
        anchors.topMargin: hudRoot.dockAtTop ? 20 : 0
        anchors.bottom: hudRoot.dockAtTop ? undefined : parent.bottom
        anchors.bottomMargin: hudRoot.dockAtTop ? 0 : 20

        width: Math.round(Math.max(dockPill.width, hudRoot.sheetVisible ? sheetCard.width : 0))
        height: Math.round(dockPill.height + (hudRoot.sheetVisible ? sheetCard.height + hudGap : 0))

        opacity: animState.clampedReveal
        scale: 0.94 + 0.06 * animState.reveal
        transformOrigin: hudRoot.dockAtTop ? Item.Top : Item.Bottom

        transform: Translate {
            y: (1 - animState.reveal) * (hudRoot.dockAtTop ? -18 : 18)
        }

        // Fluid Morphing Studio Sheet
        Item {
            id: sheetCard

            readonly property int maxSheetHeight: Math.max(220, Math.min(Math.round(hudRoot.height - 130), 432))
            readonly property int contentHeight: tabLoader.item ? Math.ceil(tabLoader.item.implicitHeight) : 180
            readonly property int targetHeight: Math.min(
                maxSheetHeight,
                Math.max(180, Math.round(sheetHeader.implicitHeight + contentHeight + hudRoot.Tokens.padding.large * 2 + hudRoot.Tokens.spacing.medium + 6))
            )

            visible: hudRoot.sheetVisible
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: hudRoot.dockAtTop ? dockPill.bottom : undefined
            anchors.topMargin: hudRoot.dockAtTop ? hudColumn.hudGap : 0
            anchors.bottom: hudRoot.dockAtTop ? undefined : dockPill.top
            anchors.bottomMargin: hudRoot.dockAtTop ? 0 : hudColumn.hudGap

            width: Math.max(360, Math.min(Math.round(hudRoot.width - 48), 700))
            implicitHeight: targetHeight
            height: implicitHeight

            opacity: animState.clampedSheet
            scale: 0.95 + 0.05 * animState.sheetProgress
            transformOrigin: hudRoot.dockAtTop ? Item.Top : Item.Bottom

            transform: Translate {
                y: (1 - animState.sheetProgress) * (hudRoot.dockAtTop ? -14 : 14)
            }

            Behavior on implicitHeight {
                enabled: animState.sheetProgress > 0.4
                Anim {
                    type: Anim.DefaultSpatial
                }
            }

            Item {
                id: sheetShadowWrap

                anchors.fill: parent
                anchors.margins: -hudColumn.shadowPad
                layer.enabled: hudRoot.shadowEnabled
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    autoPaddingEnabled: false
                    blurMax: 20
                    shadowBlur: 0.72
                    shadowVerticalOffset: 6
                    shadowOpacity: 0.45
                    shadowColor: "black"
                }

                StyledRect {
                    id: sheetSurface

                    anchors.fill: parent
                    anchors.margins: hudColumn.shadowPad
                    radius: hudRoot.Tokens.rounding.extraLarge + 4
                    color: hudRoot.glassSurfaceColor
                    border.width: 1
                    border.color: hudRoot.glassBorderColor
                    clip: true

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: hudRoot.Tokens.padding.large
                        spacing: hudRoot.Tokens.spacing.medium

                        // Expressive Sheet Header
                        RowLayout {
                            id: sheetHeader

                            Layout.fillWidth: true
                            spacing: hudRoot.Tokens.spacing.small + 2

                            StyledRect {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                Layout.alignment: Qt.AlignVCenter
                                radius: hudRoot.Tokens.rounding.medium + 2
                                color: Colours.palette.primaryContainer

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: hudRoot.tabIconFor(hudRoot.displayedTab)
                                    fill: 1
                                    color: Colours.palette.onPrimaryContainer
                                    fontStyle: hudRoot.Tokens.font.icon.small
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 0

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: hudRoot.tabTitleFor(hudRoot.displayedTab)
                                    color: Colours.palette.onSurface
                                    font: hudRoot.Tokens.font.title.builders.small.weight(Font.DemiBold).build()
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: hudRoot.tabSubtitleFor(hudRoot.displayedTab)
                                    color: Colours.palette.onSurfaceVariant
                                    font: hudRoot.Tokens.font.label.small
                                    elide: Text.ElideRight
                                }
                            }

                            IconButton {
                                Layout.alignment: Qt.AlignVCenter
                                icon: "close"
                                type: IconButton.Tonal
                                isRound: true
                                shapeMorph: true
                                padding: hudRoot.Tokens.padding.extraSmall + 3
                                font: hudRoot.Tokens.font.icon.small
                                onClicked: Visibilities.desktopEditTab = ""
                            }
                        }

                        // Smooth Scrolling Content with Crossfade + Vertical Slide
                        Flickable {
                            id: sheetFlick

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: tabLoader.item ? Math.ceil(tabLoader.item.implicitHeight) : 0
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            StyledScrollBar.vertical: StyledScrollBar {
                                flickable: sheetFlick
                            }

                            Item {
                                width: sheetFlick.width
                                height: tabLoader.item ? Math.ceil(tabLoader.item.implicitHeight) : 0
                                opacity: animState.contentOpacity

                                transform: Translate {
                                    y: animState.contentSlideY
                                }

                                Loader {
                                    id: tabLoader

                                    width: parent.width
                                    active: hudRoot.displayedTab !== ""
                                    sourceComponent: {
                                        switch (hudRoot.displayedTab) {
                                        case "widgets":
                                            return widgetsTabComp;
                                        case "taskbar":
                                            return taskbarTabComp;
                                        case "notch":
                                            return notchTabComp;
                                        case "layout":
                                            return layoutTabComp;
                                        default:
                                            return null;
                                        }
                                    }
                                    onSourceComponentChanged: sheetFlick.contentY = 0
                                }
                            }
                        }
                    }
                }
            }
        }

        // Floating M3 Capsule Dock
        Item {
            id: dockPill

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: hudRoot.dockAtTop ? parent.top : undefined
            anchors.bottom: hudRoot.dockAtTop ? undefined : parent.bottom

            width: Math.round(dockRow.implicitWidth + hudRoot.Tokens.padding.small * 2 + 8)
            height: Math.round(dockRow.implicitHeight + hudRoot.Tokens.padding.extraSmall * 2 + 6)

            Item {
                id: dockShadowWrap

                anchors.fill: parent
                anchors.margins: -hudColumn.shadowPad
                layer.enabled: hudRoot.shadowEnabled
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    autoPaddingEnabled: false
                    blurMax: 18
                    shadowBlur: 0.68
                    shadowVerticalOffset: 5
                    shadowOpacity: 0.45
                    shadowColor: "black"
                }

                StyledRect {
                    id: dockSurface

                    anchors.fill: parent
                    anchors.margins: hudColumn.shadowPad
                    radius: hudRoot.Tokens.rounding.full
                    color: hudRoot.glassSurfaceColor
                    border.width: 1
                    border.color: hudRoot.glassBorderColor

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                    }

                    RowLayout {
                        id: dockRow

                        anchors.centerIn: parent
                        spacing: hudRoot.Tokens.spacing.small

                        // Compact Studio Emblem
                        StyledRect {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            Layout.alignment: Qt.AlignVCenter
                            radius: hudRoot.Tokens.rounding.full
                            color: Qt.alpha(Colours.palette.primaryContainer, 0.72)

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "tune"
                                fill: 1
                                color: Colours.palette.onPrimaryContainer
                                fontStyle: hudRoot.Tokens.font.icon.small
                            }
                        }

                        // Tab Track with Animated Sliding Active Pill Highlight
                        Item {
                            id: tabTrack

                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: tabRow.implicitWidth
                            implicitHeight: tabRow.implicitHeight

                            StyledRect {
                                id: activeTabPill

                                x: hudRoot.activeTabItem ? hudRoot.activeTabItem.x : 0
                                y: 0
                                width: hudRoot.activeTabItem ? hudRoot.activeTabItem.width : 0
                                height: tabTrack.height
                                radius: hudRoot.Tokens.rounding.full
                                color: Colours.palette.primaryContainer
                                opacity: hudRoot.activeTabIndex >= 0 ? 1 : 0
                                visible: opacity > 0.005

                                Behavior on x {
                                    enabled: hudRoot.animatePillSlide
                                    Anim {
                                        type: Anim.DefaultSpatial
                                    }
                                }

                                Behavior on width {
                                    enabled: hudRoot.animatePillSlide
                                    Anim {
                                        type: Anim.DefaultSpatial
                                    }
                                }

                                Behavior on opacity {
                                    Anim {
                                        type: Anim.FastEffects
                                    }
                                }
                            }

                            Row {
                                id: tabRow

                                spacing: 4

                                Repeater {
                                    id: tabRepeater

                                    model: hudRoot.editTabs

                                    delegate: Item {
                                        id: tabBtn

                                        required property var modelData
                                        required property int index

                                        readonly property bool isActive: Visibilities.desktopEditTab === tabBtn.modelData.key
                                        readonly property color fgColor: tabBtn.isActive
                                            ? Colours.palette.onPrimaryContainer
                                            : Colours.palette.onSurfaceVariant

                                        implicitWidth: Math.round(tabInnerRow.implicitWidth + hudRoot.Tokens.padding.medium * 2)
                                        implicitHeight: 36
                                        width: implicitWidth
                                        height: implicitHeight
                                        scale: tabState.pressed ? 0.96 : 1.0

                                        Behavior on scale {
                                            Anim {
                                                type: Anim.FastSpatial
                                            }
                                        }

                                        StateLayer {
                                            id: tabState

                                            radius: hudRoot.Tokens.rounding.full
                                            color: tabBtn.fgColor
                                            onClicked: hudRoot.toggleTab(tabBtn.modelData.key)
                                        }

                                        RowLayout {
                                            id: tabInnerRow

                                            anchors.centerIn: parent
                                            spacing: hudRoot.Tokens.spacing.extraSmall + 2

                                            MaterialIcon {
                                                text: tabBtn.modelData.icon
                                                fill: tabBtn.isActive ? 1 : 0
                                                color: tabBtn.fgColor
                                                fontStyle: hudRoot.Tokens.font.icon.small
                                                Layout.alignment: Qt.AlignVCenter

                                                Behavior on fill {
                                                    Anim {
                                                        type: Anim.DefaultEffects
                                                    }
                                                }
                                            }

                                            StyledText {
                                                text: tabBtn.modelData.label
                                                color: tabBtn.fgColor
                                                font: hudRoot.Tokens.font.label.builders.medium.weight(tabBtn.isActive ? Font.DemiBold : Font.Medium).build()
                                                Layout.alignment: Qt.AlignVCenter
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Crisp Hairline Separator
                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 20
                            Layout.alignment: Qt.AlignVCenter
                            color: Colours.palette.outlineVariant
                            opacity: 0.45
                        }

                        // Expressive Shape-Morphing Done Pill
                        IconTextButton {
                            Layout.alignment: Qt.AlignVCenter
                            icon: "check"
                            text: qsTr("Done")
                            isRound: true
                            shapeMorph: true
                            type: IconTextButton.Filled
                            font: hudRoot.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                            horizontalPadding: hudRoot.Tokens.padding.medium + 2
                            verticalPadding: hudRoot.Tokens.padding.small
                            onClicked: Visibilities.closeDesktopEdit()
                        }
                    }
                }
            }
        }
    }

    Component {
        id: widgetsTabComp

        WidgetsEditTab {
            screenName: hudRoot.screenName
        }
    }

    Component {
        id: taskbarTabComp

        TaskbarEditTab {
            screenName: hudRoot.screenName
        }
    }

    Component {
        id: notchTabComp

        NotchEditTab {
            screenName: hudRoot.screenName
        }
    }

    Component {
        id: layoutTabComp

        LayoutEditTab {
            screenName: hudRoot.screenName
            screenState: hudRoot.targetScreen ? ShellState.forScreen(hudRoot.targetScreen) : null
        }
    }
}
