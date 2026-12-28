pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Blobs
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.containers
import qs.components.effects
import qs.services
import qs.modules.bar

StyledWindow {
    id: root

    Config.screen: screen.name

    readonly property alias bar: bar
    readonly property alias interactionWrapper: interactions
    readonly property alias panelBlobs: layoutContainer

    readonly property ScreenState screenState: ShellState.forScreen(screen)
    readonly property bool usePowerHub: contentItem.Config.session.powerHub === true
    property real sessionReveal: 0
    readonly property bool effectiveTransparency: Tokens.transparency.enabled && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableShellTransparency)
    readonly property bool sessionTranslucent: usePowerHub && ((contentItem.Config.session.powerHubBlur !== false && !GameMode.enabled && !GlobalConfig.appearance.pitchBlack) || effectiveTransparency)

    readonly property HyprlandMonitor monitor: Hypr.monitorFor(screen)
    readonly property HyprlandWorkspace specialWs: Hypr.specialWorkspaceFor(monitor)
    readonly property bool hasFullscreenOnNormalWs: Hypr.hasFullscreenWindowOnWs(monitor?.activeWorkspace)
    readonly property bool hasFullscreen: Hypr.hasFullscreenWindow(monitor)

    property real fsTransitionProg: hasFullscreen ? 1 : 0
    readonly property real sdfBorderOffset: 2 * fsTransitionProg // SDFs joins are not exact, so offset by 2px to ensure nothing shows
    readonly property real borderThickness: contentItem.Config.border.thickness * (1 - fsTransitionProg)
    readonly property real roundingScale: (GameMode.enabled && GlobalConfig.utilities.gameMode.disableHyprlandGaps && (GlobalConfig.utilities.gameMode.options?.["decoration:rounding"] ?? 0) === 0 ? 0 : 1) * (1 - fsTransitionProg)
    readonly property real shadowOpacity: 0.7 * (1 - fsTransitionProg)
    readonly property bool shadowEnabled: GlobalConfig.appearance.shadow !== false && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableHyprlandShadows)
    readonly property real borderLayoutThickness: hasFullscreen ? 0 : contentItem.Config.border.thickness
    readonly property bool panelsAboveToplevels: !hasFullscreen || WlrLayershell.layer === WlrLayer.Overlay
    readonly property real islandPillRadius: Math.min(layoutContainer.Tokens.rounding.extraLarge, Math.round(bar.contentWidth / 2))
    readonly property real topBarCenterCorridorWidth: {
        if (Config.bar.position !== "top" || !(bar.visible || bar.shouldBeVisible))
            return 0;
        if (!bar.hasNotchEntry && (Config.notch.placement ?? "auto") === "below")
            return 0;
        const barContent = bar.barContent;
        if (!barContent)
            return 0;
        const islands = GlobalConfig.appearance.islands;
        const gap = islands ? Math.max(0, GlobalConfig.appearance.islandGap) : layoutContainer.Tokens.spacing.medium;
        const sectionCapPad = barContent.sectionCapPad ?? Math.max(bar.islandPad, layoutContainer.Tokens.padding.small);
        const capPad = islands ? (GlobalConfig.appearance.islandMode === "widgets" ? bar.islandPad : sectionCapPad) : layoutContainer.Tokens.padding.small;
        const vPad = barContent.vPadding ?? 0;
        const startW = bar.startNonNotchWidth;
        const centerOtherW = bar.centerNonNotchWidth;
        const endW = bar.endNonNotchWidth;

        // When explicit Notch sits in start or end, compute total remaining horizontal budget.
        if (bar.hasNotchEntry && (bar.explicitNotchSection === "start" || bar.explicitNotchSection === "end"))
            return Math.max(0, Math.floor(bar.width - (startW + centerOtherW + endW + vPad * 2 + gap * 4 + capPad * 4)));

        // Auto-inline or explicit Notch in center: compute symmetric center corridor minus sibling center entries.
        const leftOccupiedRight = startW > 0 ? (bar.x + bar.contentX + vPad + startW + capPad) : gap;
        const rightOccupiedLeft = endW > 0 ? (bar.x + bar.contentX + bar.width - vPad - endW - capPad) : (root.width - gap);
        const halfAvail = Math.min(root.width / 2 - (leftOccupiedRight + gap), (rightOccupiedLeft - gap) - root.width / 2);
        const totalCenterCorridor = Math.max(0, Math.floor(halfAvail * 2));
        const centerOtherReserve = centerOtherW > 0 ? (centerOtherW + (barContent.spacing ?? gap)) : 0;
        return Math.max(0, Math.floor(totalCenterCorridor - centerOtherReserve));
    }
    readonly property real notchCollapsedWidth: {
        const cw = panels.notch.collapsedWidth ?? 0;
        return cw > 0 ? cw : panels.notch.implicitWidth;
    }
    readonly property bool notchExplicitDynamic: bar.hasNotchEntry && bar.notchUsesDynamicAnchor
    readonly property bool notchInlineInTopBar: notchExplicitDynamic
        ? (Config.bar.position === "top" && (bar.visible || bar.shouldBeVisible) && topBarCenterCorridorWidth >= 80)
        : (Config.bar.position === "top" && (Config.notch.placement ?? "auto") !== "below" && (bar.visible || bar.shouldBeVisible) && topBarCenterCorridorWidth >= 140 && notchCollapsedWidth > 0)
    readonly property bool notchAnchoredInBar: root.notchInlineInTopBar && bar.visible && bar.activeNotchAnchorItem !== null
    readonly property real notchAnchorCenterX: {
        const anchor = bar.activeNotchAnchorItem;
        if (!root.notchAnchoredInBar || !anchor)
            return panels.width * 0.5;
        const sec = anchor.parent;
        const sceneCenterX = bar.x + bar.contentX + (sec ? sec.x : 0) + anchor.x + (anchor.visualOffsetX ?? 0) + anchor.width * 0.5;
        return sceneCenterX - panels.leftMargin;
    }
    readonly property bool dashboardInlineInTopBar: GlobalConfig.appearance.islands
        && GlobalConfig.appearance.islandMode !== "unified"
        && Config.bar.position === "top"
        && (bar.visible || bar.shouldBeVisible)
        && panels.dashboard.implicitWidth > 0
    readonly property bool dashboardYielding: root.dashboardInlineInTopBar && panels.dashboard.shouldBeActive
    readonly property real dashboardYieldLeft: (root.width - panels.dashboard.implicitWidth) * 0.5 - Math.max(0, GlobalConfig.appearance.islandGap) - (bar.x + bar.contentX)
    readonly property real dashboardYieldRight: (root.width + panels.dashboard.implicitWidth) * 0.5 + Math.max(0, GlobalConfig.appearance.islandGap) - (bar.x + bar.contentX)
    readonly property real dashboardRetractDist: bar.contentWidth + Math.max(0, GlobalConfig.appearance.islandGap) + 6
    property list<Region> barIslandMasks: []

    property color surfaceColour: Colours.tPalette.surface

    function fitsInTopBarCenter(itemWidth: real, allowAllStyles = false): bool {
        const islands = GlobalConfig.appearance.islands;
        if (!allowAllStyles && (!islands || GlobalConfig.appearance.islandMode === "unified"))
            return false;
        if (Config.bar.position !== "top" || !(bar.visible || bar.shouldBeVisible))
            return false;
        const barContent = bar.barContent;
        if (!barContent)
            return false;
        if (bar.hasNonNotchCenterEntries)
            return false;
        const gap = islands ? Math.max(0, GlobalConfig.appearance.islandGap) : layoutContainer.Tokens.spacing.medium;
        const sectionCapPad = barContent.sectionCapPad ?? Math.max(bar.islandPad, layoutContainer.Tokens.padding.small);
        const capPad = islands ? (GlobalConfig.appearance.islandMode === "widgets" ? bar.islandPad : sectionCapPad) : layoutContainer.Tokens.padding.small;
        const vPad = barContent.vPadding ?? 0;
        const startW = bar.startNonNotchWidth;
        const endW = bar.endNonNotchWidth;
        const leftOccupiedRight = startW > 0 ? (bar.x + bar.contentX + vPad + startW + capPad) : gap;
        const rightOccupiedLeft = endW > 0 ? (bar.x + bar.contentX + bar.width - vPad - endW - capPad) : (root.width - gap);
        const leftEdge = (root.width - itemWidth) / 2;
        const rightEdge = leftEdge + itemWidth;
        return itemWidth > 0 && leftEdge >= leftOccupiedRight + gap - 0.01 && rightEdge <= rightOccupiedLeft - gap + 0.01;
    }

    function rebuildBarIslandMasks(excludeItem = null): void {
        const masks = [];
        if (GlobalConfig.appearance.islands) {
            const mode = GlobalConfig.appearance.islandMode;
            if (mode === "unified") {
                if (unifiedBarBg?.inputMask)
                    masks.push(unifiedBarBg.inputMask);
            } else if (mode === "sections") {
                for (let i = 0; i < sectionIslandsRepeater.count; i++) {
                    const it = sectionIslandsRepeater.itemAt(i);
                    if (it && it !== excludeItem && it.inputMask)
                        masks.push(it.inputMask);
                }
            } else if (mode === "widgets") {
                for (let i = 0; i < widgetIslandsRepeater.count; i++) {
                    const it = widgetIslandsRepeater.itemAt(i);
                    if (it && it !== excludeItem && it.inputMask)
                        masks.push(it.inputMask);
                }
            }
        }
        root.barIslandMasks = masks;
    }

    function pointInBarBlob(it: Item, px: real, py: real): bool {
        if (!it || !it.visible)
            return false;
        const pos = bar.position;
        const x0 = pos === "left" ? 0 : it.x;
        const x1 = pos === "right" ? root.width : (it.x + it.width);
        const y0 = pos === "top" ? 0 : it.y;
        const y1 = pos === "bottom" ? root.height : (it.y + it.height);
        return px >= x0 && px <= x1 && py >= y0 && py <= y1;
    }

    function pointInBarIsland(px: real, py: real): bool {
        if (!GlobalConfig.appearance.islands || !bar.visible)
            return false;
        const mode = GlobalConfig.appearance.islandMode;
        if (mode === "unified")
            return pointInBarBlob(unifiedBarBg, px, py);
        const rep = mode === "sections" ? sectionIslandsRepeater : widgetIslandsRepeater;
        for (let i = 0; i < rep.count; i++) {
            if (pointInBarBlob(rep.itemAt(i), px, py))
                return true;
        }
        return false;
    }

    Component.onCompleted: rebuildBarIslandMasks()

    Connections {
        target: GlobalConfig.appearance

        function onIslandsChanged(): void {
            root.rebuildBarIslandMasks();
        }

        function onIslandModeChanged(): void {
            root.rebuildBarIslandMasks();
        }
    }

    readonly property int dragMaskPadding: {
        if (!(interactions?.pressed ?? false))
            return 0;

        if (focusGrab.active || panels.popouts.isDetached)
            return 0;

        if (specialWs || monitor?.activeWorkspace?.toplevels.values.length > 0)
            return 0;

        const thresholds = [];
        for (const panel of ["dashboard", "launcher", "session", "sidebar"])
            if (contentItem.Config[panel].enabled)
                thresholds.push(contentItem.Config[panel].dragThreshold);
        return thresholds.length > 0 ? Math.max(...thresholds) : 0;
    }

    onHasFullscreenChanged: {
        screenState.launcher = false;
        if (!usePowerHub)
            screenState.session = false;
        screenState.dashboard = false;
        panels.notch.expanded = false;
        panels.popouts.close();
    }

    name: "drawers"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: ((hasFullscreen || fsTransitionProg > 0) && (contentItem.Config.general.showOverFullscreen || fsTransitionProg < 1 || panels.notch.visible || bar.visible)) || (specialWs && hasFullscreenOnNormalWs) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: screenState.launcher || (!usePowerHub && screenState.session) || screenState.dashboard || screenState.sidebar || panels.popouts.hasCurrent
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None

    mask: hasFullscreen ? emptyRegion : regions

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    Behavior on fsTransitionProg {
        Anim {}
    }

    Behavior on surfaceColour {
        CAnim {}
    }

    Region {
        id: emptyRegion

        x: panels.notifications.x + panels.leftMargin
        y: panels.notifications.y + panels.topMargin
        width: panels.notifications.width
        height: panels.notifications.height

        Region {
            x: panels.sidePanelsOnLeft ? 0 : (root.width - width)
            y: panels.osdWrapper.y + panels.topMargin
            width: panels.osdWrapper.width * (1 - panels.osd.offsetScale) + (panels.sidePanelsOnLeft ? panels.leftMargin : panels.rightMargin)
            height: panels.osd.height
        }
    }

    Regions {
        id: regions

        bar: bar
        panels: panels
        win: root
    }

    HyprlandFocusGrab {
        id: focusGrab

        active: {
            const s = root.screenState;
            const conf = root.contentItem.Config;
            if (s.session && conf.session.powerHub === true) return false;
            if (s.workspaceDrawer) return true;
            if ((s.launcher && conf.launcher.enabled) || (conf.session.powerHub !== true && s.session && conf.session.enabled))
                return true;
            if (s.sidebar && conf.sidebar.enabled && !Visibilities.desktopWidgetsUnlocked && (!conf.sidebar.showOnHover || interactions.sidebarShortcutActive))
                return true;
            if (!conf.dashboard.showOnHover && s.dashboard && conf.dashboard.enabled)
                return true;
            if (panels.popouts.currentName.startsWith("traymenu") && (panels.popouts.current as StackView)?.depth > 1)
                return true;
            return false;
        }
        windows: [root]
        onCleared: {
            root.screenState.workspaceDrawer = false;
            root.screenState.launcher = false;
            if (!root.usePowerHub)
                root.screenState.session = false;
            root.screenState.sidebar = false;
            root.screenState.dashboard = false;
            panels.popouts.hasCurrent = false;
            bar.closeTray();
        }
    }

    StyledRect {
        anchors.fill: parent
        opacity: (!root.usePowerHub && root.screenState.session && Config.session.enabled) || panels.popouts.detachedMode !== "" ? 0.5 : 0
        color: Qt.rgba(0, 0, 0, 1)

        Behavior on opacity {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }

    Component {
        id: drawerShadowEffect

        MultiEffect {
            shadowEnabled: true
            autoPaddingEnabled: false
            blurMax: 15
            shadowColor: Qt.alpha("black", Math.max(0, root.shadowOpacity))
        }
    }

    Item {
        id: layoutContainer

        Config.screen: root.screen.name
        anchors.fill: parent
        opacity: (GlobalConfig.appearance.pitchBlack ? 1 : (root.effectiveTransparency ? Tokens.transparency.base : root.surfaceColour.a)) * (root.sessionTranslucent ? (1 - root.sessionReveal) : 1)
        layer.enabled: root.shadowEnabled || layoutContainer.opacity < 0.999
        layer.effect: root.shadowEnabled ? drawerShadowEffect : null

        BlobGroup {
            id: blobGroup

            color: GlobalConfig.appearance.pitchBlack ? "#000000" : root.surfaceColour
            smoothing: GlobalConfig.appearance.islands ? 1.5 : root.contentItem.Config.border.smoothing
        }

        BlobInvertedRect {
            Config.screen: root.screen.name
            anchors.fill: parent
            anchors.margins: -50 // Make border thicker to smooth out bulge from closed drawers
            group: GlobalConfig.appearance.islands ? null : blobGroup
            visible: !GlobalConfig.appearance.islands
            radius: contentItem.Config.border.rounding * root.roundingScale
            borderLeft: (Config.bar.position === "left" ? bar.implicitWidth : root.borderThickness) - anchors.margins - root.sdfBorderOffset
            borderRight: (Config.bar.position === "right" ? bar.implicitWidth : root.borderThickness) - anchors.margins - root.sdfBorderOffset
            borderTop: (Config.bar.position === "top" ? bar.implicitHeight : root.borderThickness) - anchors.margins - root.sdfBorderOffset
            borderBottom: (Config.bar.position === "bottom" ? bar.implicitHeight : root.borderThickness) - anchors.margins - root.sdfBorderOffset
        }

        BlobRect {
            id: unifiedBarBg

            Config.screen: root.screen.name
            visible: GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === "unified" && bar.visible
            group: visible ? blobGroup : null
            x: bar.x + bar.contentX
            y: bar.y + bar.contentY
            implicitWidth: bar.isHorizontal ? bar.width : bar.contentWidth
            implicitHeight: bar.isHorizontal ? bar.contentWidth : bar.height
            radius: root.islandPillRadius
            deformScale: (0.1 * Config.appearance.deformScale) / 10000

            readonly property Region inputMask: Region {
                Config.screen: root.screen.name
                x: bar.position === "left" ? 0 : Math.floor(unifiedBarBg.x)
                y: bar.position === "top" ? 0 : Math.floor(unifiedBarBg.y)
                width: unifiedBarBg.visible
                    ? Math.max(0, bar.position === "left"
                        ? Math.ceil(unifiedBarBg.x + unifiedBarBg.width)
                        : (bar.position === "right"
                            ? Math.ceil(root.width - Math.floor(unifiedBarBg.x))
                            : Math.ceil(unifiedBarBg.width)))
                    : 0
                height: unifiedBarBg.visible
                    ? Math.max(0, bar.position === "top"
                        ? Math.ceil(unifiedBarBg.y + unifiedBarBg.height)
                        : (bar.position === "bottom"
                            ? Math.ceil(root.height - Math.floor(unifiedBarBg.y))
                            : Math.ceil(unifiedBarBg.height)))
                    : 0
                intersection: Intersection.Subtract
            }
        }

        Repeater {
            id: sectionIslandsRepeater

            model: (GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === "sections") ? bar.islandGroups : []
            onItemAdded: root.rebuildBarIslandMasks()
            onItemRemoved: (index, item) => root.rebuildBarIslandMasks(item)

            delegate: BlobRect {
                id: sectionBlob

                required property var modelData

                Config.screen: root.screen.name
                readonly property int capPad: bar.barContent?.sectionCapPad ?? Math.max(bar.islandPad, layoutContainer.Tokens.padding.small)
                readonly property Item sec: modelData?.section ?? null
                readonly property var groupItems: modelData?.items ?? []
                readonly property var yieldInfo: {
                    if (!sec || !groupItems || groupItems.length === 0)
                        return { nonYieldCount: 0, avgYield: 0, maxYield: 0, unoccMin: 0, unoccMax: 0, hasUnocc: false };
                    let nonYieldCount = 0;
                    let sumYield = 0;
                    let maxYield = 0;
                    let count = 0;
                    let unoccMin = 1e9;
                    let unoccMax = -1e9;
                    let hasUnocc = false;
                    for (let i = 0; i < groupItems.length; i++) {
                        const it = groupItems[i];
                        if (!it || !it.visible)
                            continue;
                        const sz = bar.isHorizontal ? it.width : it.height;
                        if (sz <= 0)
                            continue;
                        const yp = it.dashboardYieldProg ?? 0;
                        sumYield += yp;
                        maxYield = Math.max(maxYield, yp);
                        count++;
                        if (!it.inDashboardPath) {
                            nonYieldCount++;
                            const pos = bar.isHorizontal ? (it.x + (it.visualOffsetX ?? 0)) : (it.y + (it.visualOffsetY ?? 0));
                            unoccMin = Math.min(unoccMin, pos);
                            unoccMax = Math.max(unoccMax, pos + sz);
                            hasUnocc = true;
                        }
                    }
                    return {
                        nonYieldCount: nonYieldCount,
                        avgYield: count > 0 ? (sumYield / count) : 0,
                        maxYield: maxYield,
                        unoccMin: unoccMin,
                        unoccMax: unoccMax,
                        hasUnocc: hasUnocc
                    };
                }
                readonly property var groupBounds: {
                    if (!sec || !groupItems || groupItems.length === 0)
                        return { valid: false, minA: 0, maxA: 0 };
                    const p = bar.barContent?.editPreview ?? null;
                    const pActive = Boolean(p && p.active);
                    const sameSrc = pActive && ((p.sourceType === "bar" && p.sourceSection === sec.sectionKey)
                        || (p.sourceType === "autoNotch" && sec.sectionKey === "center"));
                    const sameDst = pActive && !p.removing && p.targetSection === sec.sectionKey;
                    const sp = bar.barContent?.spacing ?? 0;
                    const slotSz = pActive ? (p.targetSlotSize ?? 0) : 0;
                    let minA = 1e9;
                    let maxA = -1e9;
                    let found = false;
                    for (let i = 0; i < groupItems.length; i++) {
                        const it = groupItems[i];
                        if (!it || !it.visible)
                            continue;
                        const sz = bar.isHorizontal ? it.width : it.height;
                        if (sz <= 0)
                            continue;
                        if (it.isDraggedItem) {
                            if (sameSrc && sameDst) {
                                const basePos = bar.isHorizontal ? it.x : it.y;
                                minA = Math.min(minA, basePos);
                                maxA = Math.max(maxA, basePos + sz);
                                found = true;
                            }
                            continue;
                        }
                        const pos = bar.isHorizontal ? (it.x + (it.visualOffsetX ?? 0)) : (it.y + (it.visualOffsetY ?? 0));
                        minA = Math.min(minA, pos);
                        maxA = Math.max(maxA, pos + sz);
                        found = true;
                    }
                    if (!sameSrc && sameDst && slotSz > 0) {
                        const delta = slotSz + sp;
                        if (!found) {
                            minA = 0;
                            maxA = slotSz;
                            found = true;
                        } else if (sec.sectionKey === "start") {
                            maxA += delta;
                        } else if (sec.sectionKey === "end") {
                            minA -= delta;
                        } else {
                            minA -= delta * 0.5;
                            maxA += delta * 0.5;
                        }
                    }
                    if (found && sectionBlob.yieldInfo.nonYieldCount > 0 && sectionBlob.yieldInfo.hasUnocc && sectionBlob.yieldInfo.maxYield > 0.001) {
                        const t = sectionBlob.yieldInfo.maxYield;
                        minA = minA + (sectionBlob.yieldInfo.unoccMin - minA) * t;
                        maxA = maxA + (sectionBlob.yieldInfo.unoccMax - maxA) * t;
                    }
                    return found ? { valid: true, minA: minA, maxA: maxA } : { valid: false, minA: 0, maxA: 0 };
                }
                readonly property bool fullyYielded: sectionBlob.yieldInfo.nonYieldCount === 0 && sectionBlob.yieldInfo.avgYield >= 0.995
                readonly property real fullYieldOffsetY: (bar.isHorizontal && sectionBlob.yieldInfo.nonYieldCount === 0)
                    ? (-bar.dashboardRetractDist * sectionBlob.yieldInfo.avgYield)
                    : 0
                readonly property bool hasContent: groupBounds.valid && (groupBounds.maxA - groupBounds.minA) > 0 && !fullyYielded

                visible: GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === "sections" && bar.visible && hasContent
                group: visible ? blobGroup : null
                x: bar.isHorizontal ? (bar.x + bar.contentX + (sec?.x ?? 0) + groupBounds.minA - capPad) : (bar.x + bar.contentX)
                y: bar.isHorizontal ? (bar.y + bar.contentY + sectionBlob.fullYieldOffsetY) : (bar.y + bar.contentY + (sec?.y ?? 0) + groupBounds.minA - capPad)
                implicitWidth: bar.isHorizontal ? ((groupBounds.maxA - groupBounds.minA) + capPad * 2) : bar.contentWidth
                implicitHeight: bar.isHorizontal ? bar.contentWidth : ((groupBounds.maxA - groupBounds.minA) + capPad * 2)
                radius: root.islandPillRadius
                deformScale: (0.1 * Config.appearance.deformScale) / 10000

                readonly property Region inputMask: Region {
                    Config.screen: root.screen.name
                    readonly property bool maskActive: sectionBlob.visible && (sectionBlob.yieldInfo.nonYieldCount > 0 || sectionBlob.yieldInfo.avgYield < 0.05)
                    x: bar.position === "left" ? 0 : Math.floor(sectionBlob.x)
                    y: bar.position === "top" ? 0 : Math.floor(sectionBlob.y)
                    width: maskActive
                        ? Math.max(0, bar.position === "left"
                            ? Math.ceil(sectionBlob.x + sectionBlob.width)
                            : (bar.position === "right"
                                ? Math.ceil(root.width - Math.floor(sectionBlob.x))
                                : Math.ceil(sectionBlob.width)))
                        : 0
                    height: maskActive
                        ? Math.max(0, bar.position === "top"
                            ? Math.ceil(sectionBlob.y + sectionBlob.height)
                            : (bar.position === "bottom"
                                ? Math.ceil(root.height - Math.floor(sectionBlob.y))
                                : Math.ceil(sectionBlob.height)))
                        : 0
                    intersection: Intersection.Subtract
                }
            }
        }

        BlobRect {
            id: liftedSectionItemBlob

            Config.screen: root.screen.name
            readonly property var lr: bar.liftedVisualRect
            readonly property int pad: bar.barContent?.sectionCapPad ?? Math.max(bar.islandPad, layoutContainer.Tokens.padding.small)
            readonly property real pillW: bar.isHorizontal ? Math.max(bar.contentWidth, lr.width + pad * 2) : bar.contentWidth
            readonly property real pillH: bar.isHorizontal ? bar.contentWidth : Math.max(bar.contentWidth, lr.height + pad * 2)

            visible: GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === "sections" && bar.visible && lr.valid
            group: visible ? blobGroup : null
            x: bar.isHorizontal
                ? (bar.x + bar.contentX + lr.x + (lr.width - pillW) * 0.5)
                : (bar.x + bar.contentX)
            y: bar.isHorizontal
                ? (bar.y + bar.contentY)
                : (bar.y + bar.contentY + lr.y + (lr.height - pillH) * 0.5)
            implicitWidth: pillW
            implicitHeight: pillH
            radius: root.islandPillRadius
            deformScale: (0.1 * Config.appearance.deformScale) / 10000
        }

        Repeater {
            id: widgetIslandsRepeater

            model: (GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === "widgets") ? bar.widgetEntries : []
            onItemAdded: root.rebuildBarIslandMasks()
            onItemRemoved: (index, item) => root.rebuildBarIslandMasks(item)

            delegate: BlobRect {
                id: widgetBlob

                required property var modelData

                Config.screen: root.screen.name
                readonly property Item sec: modelData?.section ?? null
                readonly property Item entry: modelData?.item ?? null
                readonly property int pad: bar.islandPad
                readonly property real shiftX: entry?.visualOffsetX ?? 0
                readonly property real shiftY: entry?.visualOffsetY ?? 0
                readonly property int liftExtra: Math.max(0, Math.round(((entry?.visualScale ?? 1.0) - 1.0) * 20))
                readonly property bool hiddenByEdit: Boolean(entry?.editHidden ?? false)
                readonly property real yieldProg: entry?.dashboardYieldProg ?? 0
                readonly property bool hasContent: sec !== null && entry !== null && entry.visible && entry.width > 0 && entry.height > 0 && !hiddenByEdit && yieldProg < 0.995

                visible: GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === "widgets" && bar.visible && hasContent
                group: visible ? blobGroup : null
                x: {
                    if (!sec || !entry || !bar.isHorizontal)
                        return bar.x + bar.contentX + shiftX - liftExtra * 0.5;
                    const w = Math.max(bar.contentWidth, entry.width + pad * 2) + liftExtra;
                    return bar.x + bar.contentX + sec.x + entry.x + shiftX + (entry.width - w) / 2;
                }
                y: {
                    if (!sec || !entry || bar.isHorizontal)
                        return bar.y + bar.contentY + shiftY - liftExtra * 0.5;
                    const h = Math.max(bar.contentWidth, entry.height + pad * 2) + liftExtra;
                    return bar.y + bar.contentY + sec.y + entry.y + shiftY + (entry.height - h) / 2;
                }
                implicitWidth: bar.isHorizontal ? (Math.max(bar.contentWidth, (entry?.width ?? 0) + pad * 2) + liftExtra) : (bar.contentWidth + liftExtra)
                implicitHeight: bar.isHorizontal ? (bar.contentWidth + liftExtra) : (Math.max(bar.contentWidth, (entry?.height ?? 0) + pad * 2) + liftExtra)
                radius: root.islandPillRadius
                deformScale: (0.1 * Config.appearance.deformScale) / 10000

                readonly property Region inputMask: Region {
                    Config.screen: root.screen.name
                    readonly property bool maskActive: widgetBlob.visible && widgetBlob.yieldProg < 0.05
                    x: bar.position === "left" ? 0 : Math.floor(widgetBlob.x)
                    y: bar.position === "top" ? 0 : Math.floor(widgetBlob.y)
                    width: maskActive
                        ? Math.max(0, bar.position === "left"
                            ? Math.ceil(widgetBlob.x + widgetBlob.width)
                            : (bar.position === "right"
                                ? Math.ceil(root.width - Math.floor(widgetBlob.x))
                                : Math.ceil(widgetBlob.width)))
                        : 0
                    height: maskActive
                        ? Math.max(0, bar.position === "top"
                            ? Math.ceil(widgetBlob.y + widgetBlob.height)
                            : (bar.position === "bottom"
                                ? Math.ceil(root.height - Math.floor(widgetBlob.y))
                                : Math.ceil(widgetBlob.height)))
                        : 0
                    intersection: Intersection.Subtract
                }
            }
        }

        PanelBg {
            id: dashBg

            panel: panels.dashboard
            deformAmount: 0.1
        }

        PanelBg {
            id: notchBg

            readonly property bool classicInlineContained: !GlobalConfig.appearance.islands
                && root.notchInlineInTopBar
                && (panels.notch.y + panels.topMargin + panels.notch.height) <= bar.implicitHeight + 0.5

            panel: panels.notch
            visible: panel.visible && !classicInlineContained && !panel.editHidden
            group: visible ? blobGroup : null
            deformAmount: panels.notch.shouldBeActive ? 0.42 : 0.1
            y: GlobalConfig.appearance.islands ? (panels.notch.y + panels.topMargin) : Math.max(panels.topMargin - panels.notch.height - 2, panels.notch.y + panels.topMargin)
            implicitWidth: panels.notch.width
            implicitHeight: panels.notch.height
        }

        PanelBg {
            id: launcherBg

            panel: panels.launcher
            deformAmount: 0.1
        }

        PanelBg {
            id: sessionBg

            panel: panels.sessionWrapper
            deformAmount: 0.2
            x: panels.sessionWrapper.x + panels.leftMargin
            implicitWidth: panels.sessionWrapper.width
        }

        PanelBg {
            id: sidebarBg

            panel: panels.sidebar
            deformAmount: 0.03
            implicitHeight: panel.height * (1 / rawDeformMatrix.m22) + 2

            readonly property real slideR: Math.max(0, Math.min(1, panels.sidebar.offsetScale / 0.3)) * radius
            property bool connectedToPopout: !GlobalConfig.appearance.islands
                && (Config.bar.position === "top" || Config.bar.position === "bottom")
                && panels.popouts.sidebarOpen
                && panels.popouts.currentSection === (panels.sidebarOnLeft ? "start" : "end")
                && panels.popouts.implicitWidth <= panels.sidebar.implicitWidth + 1
                && !panels.popouts.isDockPopout

            exclude: {
                let arr = [];
                if (panels.sidebarSharesUtilitiesSide && panels.sidebar.offsetScale <= 0.08)
                    arr.push(utilsBg);
                if (connectedToPopout)
                    arr.push(popoutBg);
                return arr;
            }

            topLeftRadius: {
                if (GlobalConfig.appearance.islands)
                    return radius;
                if (Config.bar.position === "top" && connectedToPopout)
                    return 0;
                if (panels.sidebarSharesUtilitiesSide)
                    return Config.bar.position === "bottom" ? slideR : radius;
                return panels.sidebarOnLeft ? slideR : radius;
            }
            topRightRadius: {
                if (GlobalConfig.appearance.islands)
                    return radius;
                if (Config.bar.position === "top" && connectedToPopout)
                    return 0;
                if (panels.sidebarSharesUtilitiesSide)
                    return Config.bar.position === "bottom" ? slideR : radius;
                return panels.sidebarOnLeft ? radius : slideR;
            }
            bottomLeftRadius: {
                if (GlobalConfig.appearance.islands)
                    return radius;
                if (Config.bar.position === "bottom" && connectedToPopout)
                    return 0;
                if (panels.sidebarSharesUtilitiesSide)
                    return panels.sidebarOnLeft ? radius : slideR;
                return panels.sidebarOnLeft ? slideR : radius;
            }
            bottomRightRadius: {
                if (GlobalConfig.appearance.islands)
                    return radius;
                if (Config.bar.position === "bottom" && connectedToPopout)
                    return 0;
                if (panels.sidebarSharesUtilitiesSide)
                    return panels.sidebarOnLeft ? slideR : radius;
                return panels.sidebarOnLeft ? radius : slideR;
            }
        }

        PanelBg {
            id: osdBg

            panel: panels.osdWrapper
            deformAmount: 0.25
            x: panels.osdWrapper.x + panels.leftMargin
            implicitWidth: panels.osdWrapper.width
        }

        PanelBg {
            id: workspaceOverviewBg
            
            panel: panels.workspaceOverview
            deformAmount: 0.03
            
            exclude: []
            
            property bool isAnchoredRight: Config.bar.position === "right"
            topRightRadius: GlobalConfig.appearance.islands ? radius : (!isAnchoredRight ? radius : Math.max(0, Math.min(1, panels.workspaceOverview.offsetScale / 0.3)) * radius)
            bottomRightRadius: GlobalConfig.appearance.islands ? radius : (!isAnchoredRight ? radius : Math.max(0, Math.min(1, panels.workspaceOverview.offsetScale / 0.3)) * radius)
            topLeftRadius: GlobalConfig.appearance.islands ? radius : (isAnchoredRight ? radius : Math.max(0, Math.min(1, panels.workspaceOverview.offsetScale / 0.3)) * radius)
            bottomLeftRadius: GlobalConfig.appearance.islands ? radius : (isAnchoredRight ? radius : Math.max(0, Math.min(1, panels.workspaceOverview.offsetScale / 0.3)) * radius)
        }

        PanelBg {
            id: notifsBg

            panel: panels.notifications
        }

        PanelBg {
            id: utilsBg

            readonly property real sidebarSlideR: panels.sidebarSharesUtilitiesSide ? (Math.max(0, Math.min(1, panels.sidebar.offsetScale / 0.3)) * radius) : radius

            panel: panels.utilities
            deformAmount: (panels.sidebarSharesUtilitiesSide && panels.sidebar.visible) ? 0.1 : 0.15
            exclude: (!panels.sidebarSharesUtilitiesSide || panels.sidebar.offsetScale > 0.08) ? [] : [sidebarBg]
            topLeftRadius: GlobalConfig.appearance.islands ? radius : (Config.bar.position === "right" ? radius : (Config.bar.position === "bottom" ? radius : sidebarSlideR))
            topRightRadius: GlobalConfig.appearance.islands ? radius : (Config.bar.position === "right" ? sidebarSlideR : (Config.bar.position === "bottom" ? radius : sidebarSlideR))
            bottomLeftRadius: GlobalConfig.appearance.islands ? radius : (Config.bar.position === "bottom" ? sidebarSlideR : radius)
            bottomRightRadius: GlobalConfig.appearance.islands ? radius : (Config.bar.position === "bottom" ? sidebarSlideR : radius)
        }

        PanelBg {
            id: popoutBg

            // Extra width/height to prevent dynamic movement deformation partially detaching panel from bar
            property real extraShift: (panels.popouts.isDetached || GlobalConfig.appearance.islands) ? 0 : 0.2
            property bool connectedToSidebar: !GlobalConfig.appearance.islands && (bar.position === "top" || bar.position === "bottom") && panels.popouts.sidebarOpen && panels.popouts.currentSection === (panels.sidebarOnLeft ? "start" : "end") && panels.popouts.implicitWidth <= panels.sidebar.implicitWidth + 1 && !panels.popouts.isDockPopout

            panel: panels.popoutsWrapper
            deformAmount: connectedToSidebar ? 0.03 : (panels.popouts.isDetached ? 0.05 : panels.popouts.hasCurrent ? 0.15 : 0.1)
            exclude: connectedToSidebar ? [sidebarBg] : []
            
            x: {
                const baseX = panels.popoutsWrapper.x + panels.popouts.x + panels.leftMargin;
                if (bar.position === "left")
                    return baseX - panels.popouts.implicitWidth * extraShift;
                return baseX;
            }
            implicitWidth: {
                if (bar.position === "left" || bar.position === "right")
                    return panels.popouts.implicitWidth * (1 + extraShift);
                return panels.popouts.implicitWidth;
            }
            
            bottomLeftRadius: GlobalConfig.appearance.islands ? radius : ((bar.position === "top" && connectedToSidebar) ? 0 : radius)
            bottomRightRadius: GlobalConfig.appearance.islands ? radius : ((bar.position === "top" && connectedToSidebar) ? 0 : radius)
            topLeftRadius: GlobalConfig.appearance.islands ? radius : ((bar.position === "bottom" && connectedToSidebar) ? 0 : radius)
            topRightRadius: GlobalConfig.appearance.islands ? radius : ((bar.position === "bottom" && connectedToSidebar) ? 0 : radius)

            y: {
                const baseY = panels.popoutsWrapper.y + panels.popouts.y + panels.topMargin;
                if (bar.position === "top")
                    return baseY - panels.popouts.implicitHeight * extraShift;
                if (bar.position === "bottom" && connectedToSidebar)
                    return baseY - Tokens.spacing.medium - 10;
                return baseY;
            }
            implicitHeight: {
                if (bar.position === "top" || bar.position === "bottom") {
                    let h = panels.popouts.implicitHeight * (1 + extraShift);
                    if (connectedToSidebar) h += Tokens.spacing.medium + 10;
                    return h;
                }
                return panels.popouts.implicitHeight;
            }

            Behavior on extraShift {
                Anim {
                    type: Anim.DefaultSpatial
                }
            }
        }
    }

    Interactions {
        id: interactions

        screen: root.screen
        win: root
        popouts: panels.popouts
        screenState: root.screenState
        panels: panels
        bar: bar
        borderThickness: root.borderLayoutThickness
        fullscreen: root.hasFullscreen

        states: [
            State {
                name: "left"
                Config.screen: root.screen.name
                when: Config.bar.position === "left"

                AnchorChanges {
                    target: bar
                    anchors.left: parent.left
                    anchors.right: undefined
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                }
                PropertyChanges {
                    target: bar
                    width: bar.implicitWidth
                    height: undefined
                    anchors.topMargin: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
                    anchors.bottomMargin: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
                    anchors.leftMargin: 0
                    anchors.rightMargin: 0
                }
            },

            State {
                name: "right"
                Config.screen: root.screen.name
                when: Config.bar.position === "right"

                AnchorChanges {
                    target: bar
                    anchors.left: undefined
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                }
                PropertyChanges {
                    target: bar
                    width: bar.implicitWidth
                    height: undefined
                    anchors.topMargin: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
                    anchors.bottomMargin: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
                    anchors.leftMargin: 0
                    anchors.rightMargin: 0
                }
            },

            State {
                name: "top"
                Config.screen: root.screen.name
                when: Config.bar.position === "top"

                AnchorChanges {
                    target: bar
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: undefined
                }
                PropertyChanges {
                    target: bar
                    width: undefined
                    height: bar.implicitHeight
                    anchors.leftMargin: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
                    anchors.rightMargin: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
                    anchors.topMargin: 0
                    anchors.bottomMargin: 0
                }
            },

            State {
                name: "bottom"
                Config.screen: root.screen.name
                when: Config.bar.position === "bottom"

                AnchorChanges {
                    target: bar
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: undefined
                    anchors.bottom: parent.bottom
                }
                PropertyChanges {
                    target: bar
                    width: undefined
                    height: bar.implicitHeight
                    anchors.leftMargin: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
                    anchors.rightMargin: GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0
                    anchors.bottomMargin: 0
                    anchors.topMargin: 0
                }
            }
        ]

        Panels {
            id: panels

            z: (panels.notch.expanded
                || (root.notchInlineInTopBar && panels.notch.height > bar.contentWidth + 2)
                || screenState.dashboard
                || Boolean(bar.barContent?.editPreview?.active && !bar.barContent.editPreview.removing && (bar.barContent.editPreview.sourceType === "autoNotch" || bar.barContent.editPreview.compId === "notch"))) ? 2 : 0
            screen: root.screen
            screenState: root.screenState
            bar: bar
            borderThickness: root.borderThickness
            fullscreen: root.hasFullscreen

            utilities.horizontalStretch: panels.sidebarSharesUtilitiesSide ? ((sidebarBg.rawDeformMatrix.m11 - 1) / 2 + 1) : 1
            utilities.deformMatrix: utilsBg.rawDeformMatrix

            dashboard.inlineInTopBar: root.dashboardInlineInTopBar
            dashboard.inlineOffset: Math.max(0, GlobalConfig.appearance.islandGap) - panels.topMargin
            dashboard.transform: Matrix4x4 {
                matrix: dashBg.deformMatrix
            }
            notch.embeddedInBar: bar.hasNotchEntry && !bar.notchUsesDynamicAnchor
            notch.inlineInTopBar: root.notchInlineInTopBar
            notch.hasAnchorX: root.notchAnchoredInBar
            notch.anchorCenterX: root.notchAnchorCenterX
            notch.editOffsetY: bar.activeNotchAnchorItem?.visualOffsetY ?? 0
            notch.editHidden: Boolean(bar.activeNotchAnchorItem?.editHidden ?? false)
            notch.editLifted: Boolean(bar.activeNotchAnchorItem?.isDraggedItem && !bar.activeNotchAnchorItem?.editHidden)
            notch.inlineOffset: (GlobalConfig.appearance.islands ? Math.max(0, GlobalConfig.appearance.islandGap) : 0) - panels.topMargin
            notch.targetCollapsedHeight: root.notchInlineInTopBar ? Math.round(bar.contentWidth) : 0
            notch.maxPillWidth: root.notchInlineInTopBar ? Math.floor(Math.max(120, root.topBarCenterCorridorWidth)) : 0
            notch.transform: Matrix4x4 {
                matrix: notchBg.deformMatrix
            }
            launcher.transform: Matrix4x4 {
                matrix: launcherBg.deformMatrix
            }
            session.transform: Matrix4x4 {
                matrix: sessionBg.deformMatrix
            }
            sidebar.transform: Matrix4x4 {
                matrix: sidebarBg.deformMatrix
            }
            osd.transform: Matrix4x4 {
                matrix: osdBg.deformMatrix
            }
            notifications.transform: Matrix4x4 {
                matrix: notifsBg.deformMatrix
            }
            workspaceOverview.transform: Matrix4x4 {
                matrix: workspaceOverviewBg.deformMatrix
            }
            utilities.transform: Matrix4x4 {
                matrix: utilsBg.deformMatrix
            }
            popouts.transform: Matrix4x4 {
                matrix: popoutBg.deformMatrix
            }
        }

        BarWrapper {
            id: bar

            z: 1
            screen: root.screen
            screenState: root.screenState
            popouts: panels.popouts
            fullscreen: root.hasFullscreen
            autoInlineNotchActive: !bar.hasNotchEntry && root.notchInlineInTopBar
                && (panels.notch.shouldBeActive || panels.notch.visible || (screenState.dashboard && Config.notch.enabled && panels.notch.persistent) || (Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab === "taskbar"))
            dynamicNotchWidth: (panels.notch.shouldBeActive || panels.notch.visible || (screenState.dashboard && Config.notch.enabled && panels.notch.persistent))
                ? Math.round(root.notchCollapsedWidth)
                : ((bar.hasNotchEntry && Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab === "taskbar") ? 120 : 0)
            dashboardYielding: root.dashboardYielding
            dashboardYieldLeft: root.dashboardYieldLeft
            dashboardYieldRight: root.dashboardYieldRight
            dashboardRetractDist: root.dashboardRetractDist
        }
    }

    InvertedCorners {
        anchors.fill: parent
        radius: root.contentItem.Config.border.screenRounding * root.roundingScale
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "rootWindow"
        component: root
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "interactionWrapper"
        component: interactions
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "bar"
        component: bar
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "panels"
        component: panels
    }

    component PanelBg: BlobRect {
        required property Item panel
        property real deformAmount: 0.15
        Config.screen: root.screen.name

        visible: panel.visible
        group: panel.visible ? blobGroup : null
        x: panel.x + panels.leftMargin
        y: panel.y + panels.topMargin
        implicitWidth: panel.width
        implicitHeight: panel.height
        radius: Tokens.rounding.extraLarge
        deformScale: (deformAmount * Config.appearance.deformScale) / 10000
    }
}
