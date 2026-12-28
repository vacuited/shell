pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import M3Shapes
import Caelestia.Blobs
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.effects
import qs.modules.background.components
import qs.services

Item {
    id: hudRoot

    property ShellScreen targetScreen: null
    property string screenName: targetScreen ? targetScreen.name : ""

    // Live shell component references (zero upstream Bar/Drawers edits needed)
    readonly property var screenComps: hudRoot.targetScreen ? ShellState.componentsFor(hudRoot.targetScreen) : null
    readonly property var liveBar: screenComps?.bar ?? null
    readonly property var livePanels: screenComps?.panels ?? null
    readonly property var liveNotch: livePanels?.notch ?? null
    readonly property var liveScreenState: hudRoot.targetScreen ? ShellState.forScreen(hudRoot.targetScreen) : null

    readonly property bool dockAtTop: hudRoot.Config.bar.position === "bottom"
    readonly property bool sheetOpen: Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab !== ""
    readonly property bool sheetVisible: hudRoot.sheetOpen || animState.sheetProgress > 0.005
    readonly property bool directBarEditActive: Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab === "taskbar"

    readonly property bool notchOccupyingTop: hudRoot.dockAtTop
        && Boolean(hudRoot.Config.notch.enabled ?? true)
        && !Boolean(hudRoot.liveBar?.hasNotchEntry)
        && Boolean(hudRoot.liveNotch && hudRoot.liveNotch.visible && hudRoot.liveNotch.height > 2)
    readonly property real notchClearance: hudRoot.notchOccupyingTop
        ? Math.ceil((hudRoot.livePanels?.topMargin ?? 0) + Math.max(0, hudRoot.liveNotch.y) + hudRoot.liveNotch.height + hudRoot.Tokens.spacing.small + 6)
        : 0
    readonly property bool attachToEdge: !hudRoot.dockAtTop || !hudRoot.notchOccupyingTop
    readonly property bool edgeMerged: hudRoot.attachToEdge && (!hudRoot.dockAtTop || animState.notchOffset <= 2.0)

    readonly property bool effectiveTransparency: hudRoot.Tokens.transparency.enabled
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableShellTransparency)
    readonly property bool shadowEnabled: GlobalConfig.appearance.shadow !== false
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableHyprlandShadows)

    readonly property int dockPadX: hudRoot.Tokens.padding.small + 6
    readonly property int dockPadY: hudRoot.Tokens.padding.extraSmall + 4
    readonly property int headerSpacing: hudRoot.Tokens.spacing.small

    // Per-tab adaptive drawer dimensions
    readonly property string sizingTab: hudRoot.displayedTab !== "" ? hudRoot.displayedTab : Visibilities.desktopEditTab
    readonly property int tabTargetWidth: {
        switch (hudRoot.sizingTab) {
        case "widgets":
            return 760;
        case "taskbar":
            return 660;
        case "notch":
            return 640;
        case "layout":
            return 620;
        default:
            return Math.round(dockRow.implicitWidth + hudRoot.dockPadX * 2);
        }
    }
    readonly property int tabMaxHeight: {
        switch (hudRoot.sizingTab) {
        case "widgets":
            return 492;
        case "taskbar":
            return 350;
        case "notch":
            return 456;
        case "layout":
            return 440;
        default:
            return 0;
        }
    }

    // Exposed geometry for tight Wayland input masking & diagnostics
    readonly property real drawerMaskX: drawerBox.x
    readonly property real drawerMaskY: drawerBox.y
    readonly property real drawerMaskW: drawerBox.width
    readonly property real drawerMaskH: drawerBox.height
    readonly property real barMaskX: onBarLoader.item ? onBarLoader.item.barMaskX : 0
    readonly property real barMaskY: onBarLoader.item ? onBarLoader.item.barMaskY : 0
    readonly property real barMaskW: onBarLoader.item ? onBarLoader.item.barMaskW : 0
    readonly property real barMaskH: onBarLoader.item ? onBarLoader.item.barMaskH : 0
    readonly property real barInspectorMaskX: onBarLoader.item ? onBarLoader.item.inspectorMaskX : 0
    readonly property real barInspectorMaskY: onBarLoader.item ? onBarLoader.item.inspectorMaskY : 0
    readonly property real barInspectorMaskW: onBarLoader.item ? onBarLoader.item.inspectorMaskW : 0
    readonly property real barInspectorMaskH: onBarLoader.item ? onBarLoader.item.inspectorMaskH : 0

    // Legacy diagnostic aliases for tests
    readonly property real dockMaskX: drawerBox.x
    readonly property real dockMaskY: drawerBox.y
    readonly property real dockMaskW: drawerBox.width
    readonly property real dockMaskH: drawerBox.height
    readonly property real sheetMaskX: drawerBox.x
    readonly property real sheetMaskY: drawerBox.y
    readonly property real sheetMaskW: drawerBox.width
    readonly property real sheetMaskH: hudRoot.sheetOpen ? drawerBox.height : 0
    readonly property real revealProgress: animState.reveal
    readonly property real sheetProgress: animState.sheetProgress
    readonly property real dockTopProgress: animState.dockTopProgress
    readonly property real contentOpacity: animState.contentOpacity
    readonly property Item drawerBoxItem: drawerBox
    readonly property Item dockPillItem: dockBar
    readonly property Item sheetCardItem: sheetBody
    readonly property Item activeTabPillItem: activeTabPill
    readonly property Item edgeBlobInvertedItem: edgeBlobInverted
    readonly property Flickable sheetFlickable: sheetFlick

    // Shared bar-drag status exposed to TaskbarEditTab
    readonly property bool isBarDragging: Boolean(onBarLoader.item?.isDragging ?? false)
    readonly property bool isBarRemovingOverTray: Boolean(onBarLoader.item?.isRemovingOverTray ?? false)
    readonly property string barDragSourceType: String(onBarLoader.item?.dragSourceType ?? "")
    readonly property string barDragCompId: String(onBarLoader.item?.dragCompId ?? "")

    // Armed immediately on pointer press so Wayland expands input region before first drag move
    property bool dragPointerArmed: false
    readonly property bool activeDragSession: hudRoot.dragPointerArmed || hudRoot.widgetDragging || hudRoot.isBarDragging

    // Widget drag-to-desktop state
    property bool widgetDragging: false
    property bool _widgetEverLeftDrawer: false
    property string dragWidgetType: ""
    property string dragWidgetLabel: ""
    property string dragWidgetIcon: "widgets"
    property int dragWidgetShapeEnum: -1
    property real dragWidgetW: 164
    property real dragWidgetH: 164
    property real dragWidgetX: 0
    property real dragWidgetY: 0
    property real dragWidgetGrabX: 82
    property real dragWidgetGrabY: 82
    property bool dragWidgetOutsideDrawer: false

    signal blurRuleInvalidated()

    // Imperatively managed by Component.onCompleted + syncActiveTab() (never reactive bindings!)
    property string displayedTab: ""
    property int pillTabIndex: -1
    property bool animatePillSlide: false
    property bool _entranceRequested: false
    property bool _forcedBarOpen: false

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

    function toggleTab(key: string): void {
        Visibilities.desktopEditTab = (Visibilities.desktopEditTab === key) ? "" : key;
    }

    function syncForcedBarVisibility(): void {
        const wantBar = Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab === "taskbar";
        const s = hudRoot.liveScreenState;
        if (!s) {
            if (!wantBar)
                hudRoot._forcedBarOpen = false;
            return;
        }
        if (wantBar) {
            if (hudRoot.liveNotch)
                hudRoot.liveNotch.expanded = false;
            hudRoot.livePanels?.popouts?.close?.();
            if (!hudRoot.Config.bar.persistent && !s.bar) {
                s.bar = true;
                hudRoot._forcedBarOpen = true;
            }
        } else if (hudRoot._forcedBarOpen) {
            hudRoot._forcedBarOpen = false;
            if (!hudRoot.Config.bar.persistent)
                s.bar = false;
        }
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
        syncForcedBarVisibility();
    }

    function setDragArmed(armed: bool): void {
        hudRoot.dragPointerArmed = armed;
    }

    // --- Widget Drag-to-Desktop API (called by WidgetsEditTab) ---
    function beginWidgetDrag(
        type: string,
        label: string,
        icon: string,
        shapeEnum: int,
        widgetW: real,
        widgetH: real,
        pointerX: real,
        pointerY: real
    ): void {
        hudRoot._widgetEverLeftDrawer = false;
        hudRoot.dragWidgetType = type;
        hudRoot.dragWidgetLabel = label;
        hudRoot.dragWidgetIcon = icon;
        hudRoot.dragWidgetShapeEnum = shapeEnum;
        hudRoot.dragWidgetW = Math.max(88, Math.round(widgetW));
        hudRoot.dragWidgetH = Math.max(56, Math.round(widgetH));
        hudRoot.dragWidgetGrabX = Math.round(hudRoot.dragWidgetW * 0.5);
        hudRoot.dragWidgetGrabY = Math.round(hudRoot.dragWidgetH * 0.5);
        hudRoot.widgetDragging = true;
        updateWidgetDrag(pointerX, pointerY);
    }

    function updateWidgetDrag(pointerX: real, pointerY: real): void {
        if (!hudRoot.widgetDragging)
            return;
        hudRoot.dragWidgetX = Math.round(pointerX - hudRoot.dragWidgetGrabX);
        hudRoot.dragWidgetY = Math.round(pointerY - hudRoot.dragWidgetGrabY);
        const insideDrawer = pointerX >= drawerBox.x && pointerX <= drawerBox.x + drawerBox.width
            && pointerY >= drawerBox.y && pointerY <= drawerBox.y + drawerBox.height;
        const dockPt = dockBar.mapToItem(hudRoot, 0, 0);
        const insideDockBar = pointerX >= dockPt.x && pointerX <= dockPt.x + dockBar.width
            && pointerY >= dockPt.y && pointerY <= dockPt.y + dockBar.height;
        if (!insideDrawer)
            hudRoot._widgetEverLeftDrawer = true;
        hudRoot.dragWidgetOutsideDrawer = !insideDockBar && (!insideDrawer || hudRoot._widgetEverLeftDrawer);
    }

    function commitWidgetDrag(pointerX: real, pointerY: real): bool {
        if (!hudRoot.widgetDragging) {
            hudRoot.dragPointerArmed = false;
            return false;
        }
        updateWidgetDrag(pointerX, pointerY);
        const wType = hudRoot.dragWidgetType;
        const ww = hudRoot.dragWidgetW;
        const wh = hudRoot.dragWidgetH;
        const outside = hudRoot.dragWidgetOutsideDrawer;
        hudRoot.widgetDragging = false;
        hudRoot._widgetEverLeftDrawer = false;
        hudRoot.dragWidgetOutsideDrawer = false;
        hudRoot.dragPointerArmed = false;
        if (!outside || !wType)
            return false;

        const barZone = hudRoot.liveBar?.exclusiveZone ?? (hudRoot.Tokens.sizes.bar.innerWidth + Math.max(hudRoot.Tokens.padding.small, hudRoot.Config.border.thickness));
        const borderInset = hudRoot.Config.border.clampedThickness;
        const safeGap = hudRoot.Tokens.spacing.medium;
        const barPos = hudRoot.Config.bar.position;
        const sLeft = Math.round((barPos === "left" ? barZone : borderInset) + safeGap);
        const sTop = Math.round((barPos === "top" ? barZone : borderInset) + safeGap);
        const sRight = Math.max(sLeft + ww, Math.round(hudRoot.width - (barPos === "right" ? barZone : borderInset) - safeGap));
        const sBottom = Math.max(sTop + wh, Math.round(hudRoot.height - (barPos === "bottom" ? barZone : borderInset) - safeGap));

        const dropX = Math.round(Math.max(sLeft, Math.min(sRight - ww, pointerX - hudRoot.dragWidgetGrabX)));
        const dropY = Math.round(Math.max(sTop, Math.min(sBottom - wh, pointerY - hudRoot.dragWidgetGrabY)));
        if (tabLoader.item && typeof tabLoader.item.placeWidgetAt === "function")
            return Boolean(tabLoader.item.placeWidgetAt(wType, dropX, dropY));
        return false;
    }

    function cancelWidgetDrag(): void {
        hudRoot.widgetDragging = false;
        hudRoot._widgetEverLeftDrawer = false;
        hudRoot.dragWidgetOutsideDrawer = false;
        hudRoot.dragWidgetType = "";
        hudRoot.dragPointerArmed = false;
    }

    // --- Unified On-Bar Drag Forwarding (called by TaskbarEditTab Available tray) ---
    function beginBarDrag(
        sourceType: string,
        sourceSection: string,
        sourceIndex: int,
        compId: string,
        entryEnabled: bool,
        originX: real,
        originY: real,
        pillW: real,
        pillH: real,
        pointerX: real,
        pointerY: real,
        grabOffX: real,
        grabOffY: real
    ): void {
        if (onBarLoader.item && typeof onBarLoader.item.beginDrag === "function") {
            onBarLoader.item.beginDrag(
                sourceType, sourceSection, sourceIndex, compId, entryEnabled,
                originX, originY, pillW, pillH, pointerX, pointerY, grabOffX, grabOffY
            );
        }
    }

    function updateBarDrag(pointerX: real, pointerY: real): void {
        if (onBarLoader.item && typeof onBarLoader.item.updateDrag === "function")
            onBarLoader.item.updateDrag(pointerX, pointerY);
    }

    function commitBarDrag(): void {
        hudRoot.dragPointerArmed = false;
        if (onBarLoader.item && typeof onBarLoader.item.commitDrag === "function")
            onBarLoader.item.commitDrag();
    }

    function cancelBarDrag(): void {
        hudRoot.dragPointerArmed = false;
        if (onBarLoader.item && typeof onBarLoader.item.cancelDrag === "function")
            onBarLoader.item.cancelDrag();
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
        hudRoot.syncForcedBarVisibility();
        hudRoot.startEntrance();
        Qt.callLater(() => {
            animState.ready = true;
        });
    }

    Component.onDestruction: {
        hudRoot.dragPointerArmed = false;
        hudRoot.liveBar?.barContent?.clearEditPreview?.();
        if (hudRoot._forcedBarOpen && hudRoot.liveScreenState && !hudRoot.Config.bar.persistent)
            hudRoot.liveScreenState.bar = false;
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
                hudRoot.syncForcedBarVisibility();
                animState.reveal = 1;
            } else {
                hudRoot.cancelWidgetDrag();
                hudRoot.cancelBarDrag();
                hudRoot.liveBar?.barContent?.clearEditPreview?.();
                hudRoot.syncForcedBarVisibility();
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
            hudRoot.cancelWidgetDrag();
            hudRoot.cancelBarDrag();
            hudRoot.liveBar?.barContent?.clearEditPreview?.();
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
        property real notchOffset: hudRoot.notchClearance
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

        Behavior on notchOffset {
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
                from: hudRoot.dockAtTop ? -6 : 6
                to: 0
                duration: hudRoot.Tokens.anim.durations.expressiveFastSpatial
                easing: hudRoot.Tokens.anim.expressiveFastSpatial
            }
        }
    }

    // Direct On-Bar Live Editing Overlay (mounts above real taskbar only while on Taskbar tab)
    Loader {
        id: onBarLoader

        anchors.fill: parent
        z: 25
        active: hudRoot.directBarEditActive && hudRoot.liveBar !== null

        sourceComponent: OnBarEditOverlay {
            hudHost: hudRoot
            screenName: hudRoot.screenName
            liveBar: hudRoot.liveBar
            liveNotch: hudRoot.liveNotch
            availableTrayItem: (hudRoot.displayedTab === "taskbar" && tabLoader.item)
                ? (tabLoader.item.availableTrayItem ?? null)
                : null
        }
    }

    // Deterministic unified drawer geometry (ZERO reactive opposite-edge anchors!)
    Item {
        id: drawerBox

        readonly property int collapsedW: Math.round(dockRow.implicitWidth + hudRoot.dockPadX * 2)
        readonly property int dockH: Math.round(dockRow.implicitHeight + hudRoot.dockPadY * 2)
        readonly property int expandedW: Math.max(collapsedW, Math.min(Math.round(hudRoot.width - 48), hudRoot.tabTargetWidth))
        readonly property int maxDrawerH: Math.max(200, Math.min(Math.round(hudRoot.height - animState.notchOffset - 84), hudRoot.tabMaxHeight > 0 ? hudRoot.tabMaxHeight : 440))
        property int cachedBodyH: 180
        readonly property int rawBodyH: (tabLoader.item && tabLoader.item.implicitHeight > 0)
            ? Math.ceil(tabLoader.item.implicitHeight)
            : cachedBodyH
        readonly property int targetBodyH: hudRoot.sheetOpen
            ? Math.max(88, Math.min(maxDrawerH - dockH, Math.round(rawBodyH + hudRoot.Tokens.padding.medium + hudRoot.Tokens.spacing.extraSmall + 6)))
            : 0

        property real animW: hudRoot.sheetOpen ? expandedW : collapsedW
        property real animBodyH: targetBodyH

        readonly property real dockTopTargetY: animState.notchOffset
        readonly property real dockBotTargetY: Math.max(0, hudRoot.height - height)
        readonly property real settledY: dockBotTargetY + (dockTopTargetY - dockBotTargetY) * animState.dockTopProgress
        readonly property real slideOffY: (1 - animState.reveal) * (hudRoot.dockAtTop ? -(height + 24) : (height + 24))
        readonly property real dragTuckY: hudRoot.widgetDragging ? (hudRoot.dockAtTop ? -10 : 10) : 0

        z: 10
        width: Math.round(animW)
        height: Math.round(dockH + Math.max(0, animBodyH))
        x: Math.round((hudRoot.width - width) / 2)
        y: Math.round(settledY + slideOffY + dragTuckY)

        Behavior on animW {
            enabled: animState.ready
            Anim {
                type: Anim.DefaultSpatial
            }
        }

        Behavior on animBodyH {
            enabled: animState.ready
            Anim {
                type: Anim.DefaultSpatial
            }
        }
    }

    // Unified Edge-Pulling Caelestia Blob Backdrop (matches RegionSelectSurface.qml)
    Item {
        id: blobLayerHost

        anchors.fill: parent
        z: 8
        opacity: (GlobalConfig.appearance.pitchBlack ? 1 : (hudRoot.effectiveTransparency ? hudRoot.Tokens.transparency.base : 1))
            * (hudRoot.widgetDragging ? 0.14 : 1.0)
        layer.enabled: hudRoot.shadowEnabled || blobLayerHost.opacity < 0.999
        layer.effect: hudRoot.shadowEnabled ? studioShadowEffect : null

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        Component {
            id: studioShadowEffect

            MultiEffect {
                shadowEnabled: true
                autoPaddingEnabled: false
                blurMax: 18
                shadowBlur: 0.68
                shadowVerticalOffset: 4
                shadowOpacity: 0.42
                shadowColor: "black"
            }
        }

        BlobGroup {
            id: studioBlobGroup

            smoothing: hudRoot.edgeMerged ? hudRoot.Tokens.rounding.extraLargeIncreased : 1.5
            color: GlobalConfig.appearance.pitchBlack ? "#000000" : Colours.palette.surface

            Behavior on color {
                CAnim {}
            }
        }

        BlobInvertedRect {
            id: edgeBlobInverted

            visible: hudRoot.edgeMerged
            group: visible ? studioBlobGroup : null
            anchors.fill: parent
        }

        BlobRect {
            id: drawerBlob

            readonly property real baseR: hudRoot.Tokens.rounding.extraExtraLarge

            visible: animState.clampedReveal > 0.001
            group: visible ? studioBlobGroup : null
            x: drawerBox.x
            y: drawerBox.y
            implicitWidth: drawerBox.width
            implicitHeight: drawerBox.height
            radius: baseR
            topLeftRadius: (!hudRoot.dockAtTop || !hudRoot.edgeMerged) ? baseR : 0
            topRightRadius: (!hudRoot.dockAtTop || !hudRoot.edgeMerged) ? baseR : 0
            bottomLeftRadius: (hudRoot.dockAtTop || !hudRoot.edgeMerged) ? baseR : 0
            bottomRightRadius: (hudRoot.dockAtTop || !hudRoot.edgeMerged) ? baseR : 0
            deformScale: 0.00005 * hudRoot.Config.appearance.deformScale
        }
    }

    // Crisp Native Foreground Content (tracks Blob deformMatrix like RegionSelectSurface.qml)
    Item {
        id: drawerContent

        z: 12
        x: drawerBox.x
        y: drawerBox.y
        width: drawerBox.width
        height: drawerBox.height
        clip: true
        opacity: animState.clampedReveal * (hudRoot.widgetDragging ? 0.14 : 1.0)

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        transform: Matrix4x4 {
            matrix: drawerBlob.deformMatrix
        }

        // Consume pointer events inside drawer surface
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
        }

        // Expandable Sheet Body (pinned above dockBar at bottom, below dockBar at top)
        Item {
            id: sheetBody

            readonly property int padH: hudRoot.Tokens.padding.large
            readonly property int padV: hudRoot.Tokens.padding.medium

            x: 0
            y: hudRoot.dockAtTop ? drawerBox.dockH : 0
            width: drawerContent.width
            height: Math.max(0, Math.round(drawerBox.animBodyH))
            visible: hudRoot.sheetVisible && height > 2
            opacity: animState.clampedSheet
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: sheetBody.padH
                anchors.rightMargin: sheetBody.padH
                anchors.topMargin: hudRoot.dockAtTop ? hudRoot.Tokens.spacing.extraSmall : sheetBody.padV
                anchors.bottomMargin: hudRoot.dockAtTop ? sheetBody.padV : hudRoot.Tokens.spacing.extraSmall
                spacing: hudRoot.Tokens.spacing.small

                // Smooth Scrolling Content with Dynamic Top/Bottom Alpha Edge Fade
                Item {
                    id: sheetFlickWrap

                    readonly property real fadePx: 24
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
                        interactive: !hudRoot.widgetDragging && !(tabLoader.item?.draggingItem ?? false) && !hudRoot.isBarDragging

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
                                        drawerBox.cachedBodyH = Math.ceil(item.implicitHeight);
                                }

                                Connections {
                                    target: tabLoader.item
                                    ignoreUnknownSignals: true

                                    function onImplicitHeightChanged(): void {
                                        if (tabLoader.item && tabLoader.item.implicitHeight > 0)
                                            drawerBox.cachedBodyH = Math.ceil(tabLoader.item.implicitHeight);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Fixed-Height Dock Tab Strip (pinned at bottom edge when !dockAtTop, top edge when dockAtTop)
        Item {
            id: dockBar

            x: 0
            y: hudRoot.dockAtTop ? 0 : Math.max(0, drawerContent.height - drawerBox.dockH)
            width: drawerContent.width
            height: drawerBox.dockH

            RowLayout {
                id: dockRow

                anchors.centerIn: parent
                spacing: hudRoot.Tokens.spacing.small

                StyledRect {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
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

                                implicitWidth: Math.round(tabInnerRow.implicitWidth + hudRoot.Tokens.padding.medium * 2 - 4)
                                implicitHeight: 34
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

                IconTextButton {
                    Layout.alignment: Qt.AlignVCenter
                    icon: "check"
                    text: qsTr("Done")
                    isRound: true
                    shapeMorph: true
                    type: IconTextButton.Filled
                    font: hudRoot.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                    horizontalPadding: hudRoot.Tokens.padding.medium
                    verticalPadding: hudRoot.Tokens.padding.extraSmall + 3
                    onClicked: Visibilities.closeDesktopEdit()
                }
            }
        }
    }

    // Fullscreen Widget Drag-to-Desktop Silhouette Overlay
    Item {
        id: widgetDragOverlay

        anchors.fill: parent
        z: 60
        visible: hudRoot.widgetDragging

        Item {
            id: widgetGhost

            x: Math.round(hudRoot.dragWidgetX)
            y: Math.round(hudRoot.dragWidgetY)
            width: Math.round(hudRoot.dragWidgetW)
            height: Math.round(hudRoot.dragWidgetH)
            scale: hudRoot.dragWidgetOutsideDrawer ? 1.0 : 0.72
            opacity: hudRoot.dragWidgetOutsideDrawer ? 0.92 : 0.55

            Behavior on scale {
                Anim {
                    type: Anim.FastSpatial
                }
            }

            Behavior on opacity {
                Anim {
                    type: Anim.FastEffects
                }
            }

            MaterialShape {
                anchors.fill: parent
                visible: hudRoot.dragWidgetShapeEnum >= 0
                shape: hudRoot.dragWidgetShapeEnum >= 0 ? hudRoot.dragWidgetShapeEnum : MaterialShape.Circle
                color: Qt.alpha(Colours.palette.primaryContainer, 0.78)
            }

            StyledRect {
                anchors.fill: parent
                visible: hudRoot.dragWidgetShapeEnum < 0
                radius: WidgetMetrics.radiusFor(WidgetMetrics.scale)
                color: Qt.alpha(Colours.palette.primaryContainer, 0.78)
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: hudRoot.Tokens.spacing.extraSmall

                MaterialIcon {
                    Layout.alignment: Qt.AlignHCenter
                    text: hudRoot.dragWidgetIcon
                    fill: 1
                    fontStyle: hudRoot.Tokens.font.icon.medium
                    color: Colours.palette.onPrimaryContainer
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: hudRoot.dragWidgetLabel
                    font: rootFont
                    color: Colours.palette.onPrimaryContainer

                    readonly property font rootFont: hudRoot.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                }
            }
        }
    }

    Component {
        id: widgetsTabComp

        WidgetsEditTab {
            hudHost: hudRoot
            screenName: hudRoot.screenName
        }
    }

    Component {
        id: taskbarTabComp

        TaskbarEditTab {
            hudHost: hudRoot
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
            screenState: hudRoot.liveScreenState
        }
    }
}
