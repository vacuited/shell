pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.effects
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
        ? Colours.tPalette.surface
        : Colours.palette.surface

    readonly property int hudGap: hudRoot.Tokens.spacing.small + 4
    readonly property int edgeMargin: 20
    readonly property int shadowPad: 22

    // Deterministic vertical layout anchors (zero top+bottom dual-anchor hazard)
    readonly property real dockTopY: hudRoot.edgeMargin
    readonly property real dockBottomY: Math.max(hudRoot.edgeMargin, hudRoot.height - hudRoot.edgeMargin - dockPill.height)
    readonly property real sheetTopY: hudRoot.dockTopY + dockPill.height + hudRoot.hudGap
    readonly property real sheetBottomY: Math.max(hudRoot.edgeMargin, hudRoot.dockBottomY - hudRoot.hudGap - sheetCard.height)

    // Exposed geometry for tight Wayland input masking & runtime diagnostics
    readonly property real dockMaskX: dockPill.x
    readonly property real dockMaskY: dockPill.y
    readonly property real dockMaskW: dockPill.width
    readonly property real dockMaskH: dockPill.height
    readonly property real sheetMaskX: sheetCard.x
    readonly property real sheetMaskY: sheetCard.y
    readonly property real sheetMaskW: sheetCard.width
    readonly property real sheetMaskH: sheetCard.height
    readonly property real revealProgress: animState.reveal
    readonly property real sheetProgress: animState.sheetProgress
    readonly property real dockTopProgress: animState.dockTopProgress
    readonly property real contentOpacity: animState.contentOpacity
    readonly property Item dockPillItem: dockPill
    readonly property Item sheetCardItem: sheetCard
    readonly property Item activeTabPillItem: activeTabPill
    readonly property Flickable sheetFlickable: sheetFlick

    signal blurRuleInvalidated()

    // Imperatively managed by Component.onCompleted + syncActiveTab() (never reactive bindings!)
    property string displayedTab: ""
    property int pillTabIndex: -1
    property bool animatePillSlide: false
    property bool _entranceRequested: false

    readonly property list<var> editTabs: [
        { key: "widgets", label: qsTr("Widgets"), icon: "widgets" },
        { key: "taskbar", label: qsTr("Taskbar"), icon: "dock_to_bottom" },
        { key: "notch", label: qsTr("Notch"), icon: "graphic_eq" },
        { key: "layout", label: qsTr("Layout"), icon: "dashboard_customize" }
    ]

    readonly property int activeTabIndex: tabIndexFor(Visibilities.desktopEditTab)

    readonly property Item activeTabItem: (activeTabIndex >= 0 && activeTabIndex < tabRepeater.count)
        ? tabRepeater.itemAt(activeTabIndex)
        : null

    readonly property Item pillTabItem: (pillTabIndex >= 0 && pillTabIndex < tabRepeater.count)
        ? tabRepeater.itemAt(pillTabIndex)
        : null

    function tabIndexFor(key: string): int {
        for (let i = 0; i < editTabs.length; i++) {
            if (editTabs[i].key === key)
                return i;
        }
        return -1;
    }

    function startEntrance(): void {
        if (hudRoot._entranceRequested)
            return;
        hudRoot._entranceRequested = true;
        Qt.callLater(() => {
            animState.reveal = Visibilities.desktopWidgetsUnlocked ? 1 : 0;
            if (!Visibilities.desktopWidgetsUnlocked && animState.reveal <= 0.001)
                Visibilities.desktopEditKeepLoaded = false;
        });
    }

    function syncActiveTab(nextTab: string): void {
        const nextIdx = hudRoot.tabIndexFor(nextTab);
        if (nextTab !== "" && nextIdx >= 0) {
            // Enable sliding BEFORE pillTabIndex updates so Behaviors trigger deterministically.
            const shouldSlide = activeTabPill.visible && hudRoot.pillTabIndex >= 0 && hudRoot.pillTabIndex !== nextIdx;
            hudRoot.animatePillSlide = shouldSlide;
            hudRoot.pillTabIndex = nextIdx;

            if (hudRoot.displayedTab !== nextTab) {
                const wasOpen = hudRoot.displayedTab !== "" && animState.sheetProgress > 0.25;
                hudRoot.displayedTab = nextTab;
                if (wasOpen) {
                    tabSwapAnim.restart();
                } else {
                    tabSwapAnim.stop();
                    animState.contentOpacity = 1;
                    animState.contentSlideY = 0;
                }
            }
        } else {
            // Keep pillTabIndex on the outgoing tab so activeTabPill fades out in place.
            hudRoot.animatePillSlide = false;
        }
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

    Component.onCompleted: {
        if (Visibilities.desktopEditTab !== "") {
            const initIdx = hudRoot.tabIndexFor(Visibilities.desktopEditTab);
            hudRoot.animatePillSlide = false;
            hudRoot.pillTabIndex = initIdx;
            hudRoot.displayedTab = Visibilities.desktopEditTab;
        }
        hudRoot.startEntrance();
        Qt.callLater(() => {
            animState.ready = true;
        });
    }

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
            if (Visibilities.desktopWidgetsUnlocked) {
                closeUnloadGuard.stop();
                Visibilities.desktopEditKeepLoaded = true;
                if (Visibilities.desktopEditTab !== "" && hudRoot.displayedTab !== Visibilities.desktopEditTab)
                    hudRoot.syncActiveTab(Visibilities.desktopEditTab);
                animState.reveal = 1;
            } else {
                animState.reveal = 0;
                if (animState.reveal <= 0.001) {
                    Qt.callLater(() => {
                        if (!Visibilities.desktopWidgetsUnlocked && animState.reveal <= 0.001)
                            Visibilities.desktopEditKeepLoaded = false;
                    });
                } else {
                    closeUnloadGuard.restart();
                }
            }
        }

        function onDesktopEditTabChanged(): void {
            hudRoot.syncActiveTab(Visibilities.desktopEditTab);
        }
    }

    // Internal animation state host (kept off root for Qt 6.12 safety)
    Item {
        id: animState

        property bool ready: false
        property real reveal: 0
        property real sheetProgress: hudRoot.sheetOpen ? 1 : 0
        property real dockTopProgress: hudRoot.dockAtTop ? 1 : 0
        property real contentOpacity: 1
        property real contentSlideY: 0

        readonly property real clampedReveal: Math.max(0, Math.min(1, reveal))
        readonly property real clampedSheet: Math.max(0, Math.min(1, sheetProgress))

        onRevealChanged: {
            if (!Visibilities.desktopWidgetsUnlocked && reveal <= 0.001) {
                closeUnloadGuard.stop();
                Qt.callLater(() => {
                    if (!Visibilities.desktopWidgetsUnlocked && animState.reveal <= 0.001)
                        Visibilities.desktopEditKeepLoaded = false;
                });
            }
        }

        onSheetProgressChanged: {
            if (!hudRoot.sheetOpen && sheetProgress <= 0.001) {
                hudRoot.displayedTab = "";
                tabSwapAnim.stop();
                animState.contentOpacity = 1;
                animState.contentSlideY = 0;
            }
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

        Behavior on dockTopProgress {
            enabled: animState.ready
            Anim {
                type: Anim.Emphasized
            }
        }

        Timer {
            id: closeUnloadGuard

            interval: 750
            repeat: false
            onTriggered: {
                if (!Visibilities.desktopWidgetsUnlocked)
                    Visibilities.desktopEditKeepLoaded = false;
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
                from: hudRoot.dockAtTop ? -8 : 8
                to: 0
                duration: hudRoot.Tokens.anim.durations.expressiveFastSpatial
                easing: hudRoot.Tokens.anim.expressiveFastSpatial
            }
        }
    }

    // Fluid Morphing Studio Sheet (strictly positioned via deterministic x/y/height)
    Item {
        id: sheetCard

        readonly property int maxSheetHeight: Math.max(220, Math.min(Math.round(hudRoot.height - 130), 428))
        property int cachedContentHeight: 180
        readonly property int contentHeight: (tabLoader.item && tabLoader.item.implicitHeight > 0)
            ? Math.ceil(tabLoader.item.implicitHeight)
            : cachedContentHeight
        readonly property int targetHeight: Math.min(
            maxSheetHeight,
            Math.max(180, Math.round(sheetHeader.implicitHeight + contentHeight + hudRoot.Tokens.padding.large * 2 + hudRoot.Tokens.spacing.medium + 10))
        )

        z: 1
        visible: hudRoot.sheetVisible
        width: Math.max(360, Math.min(Math.round(hudRoot.width - 48), 700))
        implicitHeight: targetHeight
        height: Math.round(implicitHeight)
        x: Math.round((hudRoot.width - width) / 2)
        y: Math.round(hudRoot.sheetBottomY + (hudRoot.sheetTopY - hudRoot.sheetBottomY) * animState.dockTopProgress)

        opacity: animState.clampedReveal * animState.clampedSheet
        scale: (0.94 + 0.06 * animState.reveal) * (0.95 + 0.05 * animState.sheetProgress)
        transformOrigin: hudRoot.dockAtTop ? Item.Top : Item.Bottom

        transform: Translate {
            y: (1 - animState.reveal) * (hudRoot.dockAtTop ? -18 : 18)
                + (1 - animState.sheetProgress) * (hudRoot.dockAtTop ? -14 : 14)
        }

        Behavior on implicitHeight {
            enabled: animState.ready && animState.sheetProgress > 0.35
            Anim {
                type: Anim.Emphasized
            }
        }

        Item {
            id: sheetShadowWrap

            anchors.fill: parent
            anchors.margins: -hudRoot.shadowPad
            layer.enabled: hudRoot.shadowEnabled
            layer.effect: MultiEffect {
                shadowEnabled: true
                autoPaddingEnabled: false
                blurMax: 20
                shadowBlur: 0.72
                shadowVerticalOffset: 6
                shadowOpacity: 0.42
                shadowColor: "black"
            }

            StyledRect {
                id: sheetSurface

                anchors.fill: parent
                anchors.margins: hudRoot.shadowPad
                radius: hudRoot.Tokens.rounding.extraLarge + 4
                color: hudRoot.glassSurfaceColor
                clip: true

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: hudRoot.Tokens.padding.large
                    spacing: hudRoot.Tokens.spacing.medium

                    // Expressive Borderless Sheet Header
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

                    // Smooth Scrolling Content with Dynamic Top/Bottom Alpha Edge Fade
                    Item {
                        id: sheetFlickWrap

                        readonly property real fadePx: 28
                        readonly property real fadeRatio: height > 1 ? Math.min(0.18, fadePx / height) : 0.08
                        readonly property real topFadeRaw: Math.max(0, Math.min(1, sheetFlick.contentY / fadePx))
                        readonly property real remainingScroll: Math.max(0, sheetFlick.contentHeight - sheetFlick.height - sheetFlick.contentY)
                        readonly property real bottomFadeRaw: (sheetFlick.contentHeight > sheetFlick.height + 1)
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

                            anchors.fill: sheetFlick
                            visible: false
                            layer.enabled: true
                            layer.smooth: true

                            gradient: Gradient {
                                orientation: Gradient.Vertical

                                GradientStop {
                                    position: 0.0
                                    color: Qt.rgba(0, 0, 0, 1.0 - sheetFlickWrap.topFade)
                                }
                                GradientStop {
                                    position: sheetFlickWrap.fadeRatio
                                    color: Qt.rgba(0, 0, 0, 1.0)
                                }
                                GradientStop {
                                    position: 1.0 - sheetFlickWrap.fadeRatio
                                    color: Qt.rgba(0, 0, 0, 1.0)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: Qt.rgba(0, 0, 0, 1.0 - sheetFlickWrap.bottomFade)
                                }
                            }
                        }

                        Flickable {
                            id: sheetFlick

                            anchors.fill: parent
                            contentWidth: width
                            contentHeight: tabLoader.item ? Math.ceil(tabLoader.item.implicitHeight) + 6 : 0
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            flickableDirection: Flickable.VerticalFlick
                            maximumFlickVelocity: 3000
                            interactive: !(tabLoader.item?.draggingItem ?? false)

                            layer.enabled: width > 0 && height > 0
                            layer.effect: Mask {
                                maskSource: scrollFadeMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                                autoPaddingEnabled: false
                            }

                            StyledScrollBar.vertical: StyledScrollBar {
                                flickable: sheetFlick
                            }

                            Item {
                                width: sheetFlick.width
                                height: tabLoader.item ? Math.ceil(tabLoader.item.implicitHeight) + 6 : 0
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
                                    onSourceComponentChanged: {
                                        sheetFlick.cancelFlick();
                                        sheetFlick.contentY = 0;
                                    }
                                    onLoaded: {
                                        if (item && item.implicitHeight > 0)
                                            sheetCard.cachedContentHeight = Math.ceil(item.implicitHeight);
                                    }

                                    Connections {
                                        target: tabLoader.item
                                        ignoreUnknownSignals: true

                                        function onImplicitHeightChanged(): void {
                                            if (tabLoader.item && tabLoader.item.implicitHeight > 0)
                                                sheetCard.cachedContentHeight = Math.ceil(tabLoader.item.implicitHeight);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Floating Borderless M3 Capsule Dock (strictly fixed height, zero top/bottom anchors)
    Item {
        id: dockPill

        readonly property int fixedWidth: Math.round(dockRow.implicitWidth + hudRoot.Tokens.padding.small * 2 + 8)
        readonly property int fixedHeight: Math.round(dockRow.implicitHeight + hudRoot.Tokens.padding.extraSmall * 2 + 6)

        z: 2
        implicitWidth: fixedWidth
        implicitHeight: fixedHeight
        width: fixedWidth
        height: fixedHeight
        x: Math.round((hudRoot.width - width) / 2)
        y: Math.round(hudRoot.dockBottomY + (hudRoot.dockTopY - hudRoot.dockBottomY) * animState.dockTopProgress)

        opacity: animState.clampedReveal
        scale: 0.94 + 0.06 * animState.reveal
        transformOrigin: hudRoot.dockAtTop ? Item.Top : Item.Bottom

        transform: Translate {
            y: (1 - animState.reveal) * (hudRoot.dockAtTop ? -18 : 18)
        }

        Item {
            id: dockShadowWrap

            anchors.fill: parent
            anchors.margins: -hudRoot.shadowPad
            layer.enabled: hudRoot.shadowEnabled
            layer.effect: MultiEffect {
                shadowEnabled: true
                autoPaddingEnabled: false
                blurMax: 18
                shadowBlur: 0.68
                shadowVerticalOffset: 5
                shadowOpacity: 0.42
                shadowColor: "black"
            }

            StyledRect {
                id: dockSurface

                anchors.fill: parent
                anchors.margins: hudRoot.shadowPad
                radius: hudRoot.Tokens.rounding.full
                color: hudRoot.glassSurfaceColor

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
                        color: Colours.palette.secondaryContainer

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "tune"
                            fill: 1
                            color: Colours.palette.onSecondaryContainer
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

                            x: hudRoot.pillTabItem ? hudRoot.pillTabItem.x : 0
                            y: 0
                            width: hudRoot.pillTabItem ? hudRoot.pillTabItem.width : 0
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
