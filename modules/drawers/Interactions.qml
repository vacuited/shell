import QtQuick
import QtQuick.Controls
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.bar as Bar
import qs.modules.bar.popouts as BarPopouts

CustomMouseArea {
    id: root

    required property ShellScreen screen
    Config.screen: screen.name
    required property var win
    required property BarPopouts.Wrapper popouts
    required property ScreenState screenState
    required property Panels panels
    required property Bar.BarWrapper bar
    required property real borderThickness
    required property bool fullscreen

    property point dragStart
    property bool dashboardShortcutActive
    property bool osdShortcutActive
    property bool utilitiesShortcutActive
    property bool sidebarShortcutActive

    readonly property bool isBarHorizontal: Config.bar.position === "top" || Config.bar.position === "bottom"

    function inBarArea(x: real, y: real): bool {
        if (!bar.visible) {
            if (Config.bar.position === "left")
                return x < Config.border.minThickness;
            if (Config.bar.position === "right")
                return x > screen.width - Config.border.minThickness;
            if (Config.bar.position === "top")
                return y < Config.border.minThickness;
            if (Config.bar.position === "bottom")
                return y > screen.height - Config.border.minThickness;
            return false;
        }
        if (GlobalConfig.appearance.islands)
            return win.pointInBarIsland(x, y);
        if (Config.bar.position === "left")
            return x < bar.x + bar.implicitWidth;
        if (Config.bar.position === "right")
            return x > bar.x;
        if (Config.bar.position === "top")
            return y < bar.y + bar.implicitHeight;
        if (Config.bar.position === "bottom")
            return y > bar.y;
        return false;
    }

    function withinPanelHeight(panel: Item, x: real, y: real): bool {
        const panelY = panels.topMargin + panel.y;
        const panelHeight = panel.content ? panel.content.nonAnimHeight : panel.height;
        return y >= panelY - Config.border.rounding && y <= panelY + panelHeight + Config.border.rounding;
    }

    function withinPanelWidth(panel: Item, x: real, y: real): bool {
        const panelX = panels.leftMargin + panel.x;
        const panelWidth = panel.content ? panel.content.nonAnimWidth : panel.width;
        return x >= panelX - Config.border.rounding && x <= panelX + panelWidth + Config.border.rounding;
    }

    function inLeftPanel(panel: Item, x: real, y: real): bool {
        const panelWidth = panel.content ? panel.content.nonAnimWidth : panel.width;
        const panelHeight = panel.content ? panel.content.nonAnimHeight : panel.height;
        const gapBridge = (GlobalConfig.appearance.islands && panel === panels.popoutsWrapper && !popouts.isDetached) ? Math.max(0, GlobalConfig.appearance.islandGap) : 0;

        if (Config.bar.position === "left")
            return x >= panels.leftMargin + panel.x - gapBridge && x < panels.leftMargin + panel.x + panelWidth && withinPanelHeight(panel, x, y);
        if (Config.bar.position === "right")
            return x <= screen.width - panels.rightMargin + gapBridge && x > screen.width - panels.rightMargin - panelWidth && withinPanelHeight(panel, x, y);
        if (Config.bar.position === "top")
            return y >= panels.topMargin + panel.y - gapBridge && y < panels.topMargin + panel.y + panelHeight && withinPanelWidth(panel, x, y);
        if (Config.bar.position === "bottom")
            return y <= screen.height - panels.bottomMargin + gapBridge && y > screen.height - panels.bottomMargin - panelHeight && withinPanelWidth(panel, x, y);
        return false;
    }

    function inRightPanel(panel: Item, x: real, y: real): bool {
        if (panels.sidePanelsOnLeft)
            return x < Math.max(Config.border.minThickness, panels.leftMargin + panel.x + panel.width) && withinPanelHeight(panel, x, y);
        return x > Math.min(screen.width - Config.border.minThickness, panels.leftMargin + panel.x) && withinPanelHeight(panel, x, y);
    }

    function inSidebarEdgeX(x: real): bool {
        const panel = panels.sidebar;
        const active = panel.visible && panel.offsetScale < 0.999;
        if (panels.sidebarOnLeft) {
            const limit = active ? Math.max(Config.border.minThickness, panels.leftMargin + panel.x + panel.width) : Config.border.minThickness;
            return x < limit;
        }
        const limit = active ? Math.min(screen.width - Config.border.minThickness, panels.leftMargin + panel.x) : (screen.width - Config.border.minThickness);
        return x > limit;
    }

    function inSidebarPanel(x: real, y: real): bool {
        return inSidebarEdgeX(x) && withinPanelHeight(panels.sidebar, x, y);
    }

    function inTopPanel(panel: Item, x: real, y: real): bool {
        const panelHeight = panel.height * (1 - (panel.offsetScale ?? 0)); // qmllint disable missing-property
        const closedTrigger = (GlobalConfig.appearance.islands || Config.bar.position === "top") ? Config.border.minThickness : panels.topMargin;
        const emergingFloor = (panel.shouldBeActive ?? false) ? panels.topMargin : 0; // qmllint disable missing-property
        const limit = (panel.visible && panelHeight > 0)
            ? Math.max(Config.border.minThickness, emergingFloor, panels.topMargin + panel.y + panel.height)
            : Math.max(closedTrigger, emergingFloor);
        return y < limit && withinPanelWidth(panel, x, y);
    }

    function inBottomPanel(panel: Item, x: real, y: real, isCorner = false): bool {
        const panelHeight = panel.height * (1 - (panel.offsetScale ?? 0)); // qmllint disable missing-property
        const closedTrigger = (GlobalConfig.appearance.islands || Config.bar.position === "bottom") ? Config.border.minThickness : panels.bottomMargin;
        const limit = panelHeight > 0 ? Math.max(Config.border.minThickness, panels.bottomMargin + panelHeight) : closedTrigger;
        return y > screen.height - limit - (isCorner && panelHeight > 0 ? Config.border.rounding : 0) && withinPanelWidth(panel, x, y);
    }

    function inNotch(x: real, y: real): bool {
        if (!panels.notch || !panels.notch.visible || panels.notch.offsetScale >= 1)
            return false;
        const nx = panels.leftMargin + panels.notch.x;
        const ny = panels.topMargin + panels.notch.y;
        const topTrigger = panels.notch.inlineInTopBar
            ? Config.border.minThickness
            : Math.max(Config.border.minThickness, ny);
        const nh = panels.notch.height * (1 - panels.notch.offsetScale);
        return x >= nx && x <= nx + panels.notch.width && y >= topTrigger && y <= ny + nh + Tokens.padding.small;
    }

    function inNotchGrace(x: real, y: real, pad: real): bool {
        if (!panels.notch || !panels.notch.visible)
            return false;
        const nx = panels.leftMargin + panels.notch.x;
        const ny = panels.topMargin + panels.notch.y;
        const topTrigger = panels.notch.inlineInTopBar
            ? Config.border.minThickness
            : Math.max(Config.border.minThickness, ny);
        const nh = panels.notch.height;
        return x >= nx - pad && x <= nx + panels.notch.width + pad && y >= topTrigger && y <= ny + nh + pad;
    }

    function onWheel(event: WheelEvent): void {
        if (fullscreen)
            return;
        if (inBarArea(event.x, event.y)) {
            bar.handleWheel(isBarHorizontal ? (event.x - bar.x - bar.contentX) : (event.y - bar.y - bar.contentY), event.angleDelta);
        }
    }

    anchors.fill: parent
    acceptedButtons: fullscreen ? Qt.NoButton : Qt.AllButtons
    hoverEnabled: true

    onPressed: event => {
        dragStart = Qt.point(event.x, event.y);
        if (Config.notch.expandMode === "click" && panels.notch.hasControls && inNotch(event.x, event.y))
            panels.notch.toggleExpanded();
    }
    onContainsMouseChanged: {
        if (!containsMouse) {
            // Only hide if not activated by shortcut
            if (!osdShortcutActive) {
                screenState.osd = false;
                root.panels.osd.hovered = false;
            }

            if (!dashboardShortcutActive)
                screenState.dashboard = false;

            if (!utilitiesShortcutActive)
                screenState.utilities = false;

            if (panels.notch)
                panels.notch.expanded = false;

            if (!popouts.currentName.startsWith("traymenu") || ((popouts.current as StackView)?.depth ?? 0) <= 1) {
                popouts.hasCurrent = false;
                bar.closeTray();
            }

            if (Config.bar.showOnHover)
                bar.isHovered = false;

            if (Config.sidebar.showOnHover && !sidebarShortcutActive)
                screenState.sidebar = false;
        }
    }

    onPositionChanged: event => {
        if (popouts.isDetached)
            return;

        const x = event.x;
        const y = event.y;
        const dragX = x - dragStart.x;
        const dragY = y - dragStart.y;

        if (fullscreen) {
            root.panels.osd.hovered = inRightPanel(panels.osdWrapper, x, y);
            return;
        }

        // Show bar in non-exclusive mode on hover
        if (!screenState.bar && Config.bar.showOnHover && inBarArea(x, y))
            bar.isHovered = true;

        // Show/hide bar on drag
        if (pressed && inBarArea(dragStart.x, dragStart.y)) {
            if (Config.bar.position === "left") {
                if (dragX > Config.bar.dragThreshold)
                    screenState.bar = true;
                else if (dragX < -Config.bar.dragThreshold)
                    screenState.bar = false;
            } else if (Config.bar.position === "right") {
                if (dragX < -Config.bar.dragThreshold)
                    screenState.bar = true;
                else if (dragX > Config.bar.dragThreshold)
                    screenState.bar = false;
            } else if (Config.bar.position === "top") {
                if (dragY > Config.bar.dragThreshold)
                    screenState.bar = true;
                else if (dragY < -Config.bar.dragThreshold)
                    screenState.bar = false;
            } else if (Config.bar.position === "bottom") {
                if (dragY < -Config.bar.dragThreshold)
                    screenState.bar = true;
                else if (dragY > Config.bar.dragThreshold)
                    screenState.bar = false;
            }
        }

        if (panels.sidebar.offsetScale === 1) {
            // Show osd on hover
            const inOsdArea = inRightPanel(panels.osdWrapper, x, y);
            const showOsd = inOsdArea && (Config.osd.showOnHover || screenState.osd);

            // Always update visibility based on hover if not in shortcut mode
            if (!osdShortcutActive) {
                screenState.osd = showOsd;
                root.panels.osd.hovered = showOsd;
            } else if (inOsdArea) {
                // If hovering over OSD area while in shortcut mode, transition to hover control
                osdShortcutActive = false;
                root.panels.osd.hovered = true;
            }

            const showSidebar = pressed && inSidebarEdgeX(dragStart.x);

            // Show sidebar on hover (top corner on sidebar edge, bounded by notification panel height when sharing side)
            if (Config.sidebar.showOnHover && Config.sidebar.enabled) {
                const sidebarTriggerY = (panels.sidebarSharesUtilitiesSide && Config.bar.position !== "bottom")
                    ? Math.max(Config.sidebar.minHoverThreshold, panels.notifications.y + panels.notifications.height + panels.topMargin)
                    : Math.max(Config.sidebar.minHoverThreshold, panels.topMargin);
                const showSidebarHover = inSidebarEdgeX(x) && y <= sidebarTriggerY;
                if (showSidebarHover && !screenState.sidebar)
                    screenState.sidebar = true;
            }

            const sidebarDragOpen = panels.sidebarOnLeft ? dragX > Config.sidebar.dragThreshold : dragX < -Config.sidebar.dragThreshold;
            const inSessionDrag = pressed && inRightPanel(panels.sessionWrapper, dragStart.x, dragStart.y) && withinPanelHeight(panels.sessionWrapper, x, y);

            // Show/hide session on drag
            if (inSessionDrag) {
                const showThreshold = panels.sidePanelsOnLeft ? Config.session.dragThreshold : -Config.session.dragThreshold;
                const hideThreshold = panels.sidePanelsOnLeft ? -Config.session.dragThreshold : Config.session.dragThreshold;

                if (panels.sidePanelsOnLeft ? dragX > showThreshold : dragX < showThreshold)
                    screenState.session = true;
                else if (panels.sidePanelsOnLeft ? dragX < hideThreshold : dragX > hideThreshold)
                    screenState.session = false;

                // Show sidebar on drag if sharing edge with session and session is nearly fully visible
                if (panels.sidebarSharesUtilitiesSide && showSidebar && panels.session.offsetScale <= 0 && sidebarDragOpen)
                    screenState.sidebar = true;
            }
            if (showSidebar && (!panels.sidebarSharesUtilitiesSide || !inSessionDrag) && sidebarDragOpen) {
                // Show sidebar on drag if not blocked by session area on the same edge
                screenState.sidebar = true;
            }
        } else {
            const outOfSidebar = !panels.sidebarSharesUtilitiesSide || (panels.sidePanelsOnLeft
                ? x > panels.leftMargin + panels.sidebar.width * (1 - panels.sidebar.offsetScale)
                : x < screen.width - panels.rightMargin - panels.sidebar.width * (1 - panels.sidebar.offsetScale));
            // Show osd on hover
            const inOsdArea = outOfSidebar && inRightPanel(panels.osdWrapper, x, y);
            const showOsd = inOsdArea && (Config.osd.showOnHover || screenState.osd);

            // Always update visibility based on hover if not in shortcut mode
            if (!osdShortcutActive) {
                screenState.osd = showOsd;
                root.panels.osd.hovered = showOsd;
            } else if (inOsdArea) {
                // If hovering over OSD area while in shortcut mode, transition to hover control
                osdShortcutActive = false;
                root.panels.osd.hovered = true;
            }

            // Show/hide session on drag
            if (pressed && outOfSidebar && inRightPanel(panels.sessionWrapper, dragStart.x, dragStart.y) && withinPanelHeight(panels.sessionWrapper, x, y)) {
                const showThreshold = panels.sidePanelsOnLeft ? Config.session.dragThreshold : -Config.session.dragThreshold;
                const hideThreshold = panels.sidePanelsOnLeft ? -Config.session.dragThreshold : Config.session.dragThreshold;

                if (panels.sidePanelsOnLeft ? dragX > showThreshold : dragX < showThreshold)
                    screenState.session = true;
                else if (panels.sidePanelsOnLeft ? dragX < hideThreshold : dragX > hideThreshold)
                    screenState.session = false;
            }

            // Show/hide sidebar on hover
            if (Config.sidebar.showOnHover && Config.sidebar.enabled && !pressed) {
                const sidebarTriggerY = (panels.sidebarSharesUtilitiesSide && Config.bar.position !== "bottom")
                    ? Math.max(Config.sidebar.minHoverThreshold, panels.notifications.y + panels.notifications.height + panels.topMargin)
                    : Math.max(Config.sidebar.minHoverThreshold, panels.topMargin);
                const showSidebarHover = inSidebarEdgeX(x) && y <= sidebarTriggerY;
                if (showSidebarHover && !screenState.sidebar) {
                    screenState.sidebar = true;
                } else if (!sidebarShortcutActive) {
                    const inSidebarArea = showSidebarHover || inSidebarPanel(x, y)
                        || (panels.sidebarSharesUtilitiesSide && (inRightPanel(panels.sessionWrapper, x, y) || inRightPanel(panels.utilities, x, y)));
                    if (!inSidebarArea)
                        screenState.sidebar = false;
                } else if (showSidebarHover) {
                    // If hovering over sidebar area while in shortcut mode, transition to hover control
                    sidebarShortcutActive = false;
                }
            }

            // Hide sidebar on drag
            if (pressed && inSidebarPanel(dragStart.x, dragStart.y) && (panels.sidebarOnLeft ? dragX < -Config.sidebar.dragThreshold : dragX > Config.sidebar.dragThreshold))
                screenState.sidebar = false;
        }

        // Show launcher on hover, or show/hide on drag if hover is disabled
        if (Config.launcher.showOnHover) {
            if (!screenState.launcher && inBottomPanel(panels.launcher, x, y))
                screenState.launcher = true;
        } else if (pressed && inBottomPanel(panels.launcher, dragStart.x, dragStart.y) && withinPanelWidth(panels.launcher, x, y)) {
            if (dragY < -Config.launcher.dragThreshold)
                screenState.launcher = true;
            else if (dragY > Config.launcher.dragThreshold)
                screenState.launcher = false;
        }

        // Show dashboard on hover (top edge strip always pops out dashboard, including above inline Notch)
        const taskbarEditing = Visibilities.desktopWidgetsUnlocked && Visibilities.desktopEditTab === "taskbar";
        const notchActive = (panels.notch?.visible ?? false) && panels.notch.offsetScale < 1;
        const notchExpandedGrace = notchActive && panels.notch.expanded && inNotchGrace(x, y, Config.notch.expandMode === "hover" ? 16 : 24);
        const hoveringNotch = !screenState.dashboard && !taskbarEditing && notchActive && (inNotch(x, y) || notchExpandedGrace);
        const topBarEntry = (Config.bar.position === "top" && !screenState.dashboard && !taskbarEditing && inBarArea(x, y))
            ? (bar.barContent?.entryAt(x - bar.x - bar.contentX) ?? null)
            : null;
        const hoveringTopBarItem = Config.bar.position === "top"
            && !screenState.dashboard
            && inBarArea(x, y)
            && ((GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode !== "unified")
                || (topBarEntry !== null && topBarEntry.entryId !== "spacer"));
        const showDashboard = !taskbarEditing
            && Config.dashboard.showOnHover
            && inTopPanel(panels.dashboard, x, y)
            && !hoveringNotch
            && !hoveringTopBarItem;

        // Notch hover / click / disabled expansion logic
        if (panels.notch) {
            const mode = Config.notch.expandMode;
            if (taskbarEditing || mode === "none" || !panels.notch.hasControls || showDashboard) {
                panels.notch.expanded = false;
            } else if (mode === "hover") {
                if (inNotch(x, y)) {
                    panels.notch.expanded = true;
                } else if (panels.notch.expanded && !inNotchGrace(x, y, 16)) {
                    panels.notch.expanded = false;
                }
            } else if (panels.notch.expanded && !inNotchGrace(x, y, 24)) {
                panels.notch.expanded = false;
            }
        }

        // Always update visibility based on hover if not in shortcut mode
        if (!dashboardShortcutActive) {
            screenState.dashboard = showDashboard;
        } else if (showDashboard) {
            // If hovering over dashboard area while in shortcut mode, transition to hover control
            dashboardShortcutActive = false;
        }

        // Show/hide dashboard on drag (for touchscreen devices)
        if (!taskbarEditing && pressed && inTopPanel(panels.dashboard, dragStart.x, dragStart.y) && withinPanelWidth(panels.dashboard, x, y)) {
            if (dragY > Config.dashboard.dragThreshold)
                screenState.dashboard = true;
            else if (dragY < -Config.dashboard.dragThreshold)
                screenState.dashboard = false;
        }

        // Show popouts on hover (suppress adjacent bar popouts while hovering expanded Dynamic Notch or editing taskbar)
        if (taskbarEditing) {
            popouts.hasCurrent = false;
            bar.closeTray();
        } else if (!screenState.dashboard && !hoveringNotch && inBarArea(x, y)) {
            bar.checkPopout(isBarHorizontal ? (x - bar.x - bar.contentX) : (y - bar.y - bar.contentY));
        } else if ((!popouts.currentName.startsWith("traymenu") || ((popouts.current as StackView)?.depth ?? 0) <= 1) && !inLeftPanel(panels.popoutsWrapper, x, y)) {
            popouts.hasCurrent = false;
            bar.closeTray();
        }

        // Show utilities on hover
        const showUtilities = Config.utilities.showOnHover && !popouts.hasCurrent && panels.popoutsWrapper.offsetScale > 0.99 && (Config.bar.position === "bottom" ? inTopPanel(panels.utilities, x, y) : inBottomPanel(panels.utilities, x, y, true));

        // Always update visibility based on hover if not in shortcut mode
        if (!utilitiesShortcutActive) {
            screenState.utilities = showUtilities;
        } else if (showUtilities) {
            // If hovering over utilities area while in shortcut mode, transition to hover control
            utilitiesShortcutActive = false;
        }

        // If in shortcut mode, we only check if cursor is STILL in the area, but we DON'T update visibility
        // Instead, if it leaves the area, we exit shortcut mode
        if (utilitiesShortcutActive) {
            if (!(Config.bar.position === "bottom" ? inTopPanel(panels.utilities, x, y) : inBottomPanel(panels.utilities, x, y, true))) {
                utilitiesShortcutActive = false;
            }
        }
    }

    // Monitor individual visibility changes
    Connections {
        function onLauncherChanged() {
            // If launcher is hidden, clear shortcut flags for dashboard and OSD
            if (!root.screenState.launcher) {
                root.dashboardShortcutActive = false;
                root.osdShortcutActive = false;
                root.utilitiesShortcutActive = false;
                root.sidebarShortcutActive = false;

                // Also hide dashboard and OSD if they're not being hovered
                const inDashboardArea = root.inTopPanel(root.panels.dashboard, root.mouseX, root.mouseY);
                const inOsdArea = root.inRightPanel(root.panels.osdWrapper, root.mouseX, root.mouseY);

                if (!inDashboardArea) {
                    root.screenState.dashboard = false;
                }
                if (!inOsdArea) {
                    root.screenState.osd = false;
                    root.panels.osd.hovered = false;
                }
            }
        }

        function onDashboardChanged() {
            if (root.screenState.dashboard) {
                // Dashboard became visible, immediately check if this should be shortcut mode
                const inDashboardArea = root.inTopPanel(root.panels.dashboard, root.mouseX, root.mouseY);
                if (!inDashboardArea) {
                    root.dashboardShortcutActive = true;
                }
            } else {
                // Dashboard hidden, clear shortcut flag
                root.dashboardShortcutActive = false;
            }
        }

        function onOsdChanged() {
            if (root.screenState.osd) {
                // OSD became visible, immediately check if this should be shortcut mode
                // If showOnHover is disabled, the OSD was opened by a non-hover trigger
                if (!root.Config.osd.showOnHover) {
                    root.osdShortcutActive = true;
                } else {
                    const inOsdArea = root.inRightPanel(root.panels.osdWrapper, root.mouseX, root.mouseY);
                    if (!inOsdArea) {
                        root.osdShortcutActive = true;
                    }
                }
            } else {
                // OSD hidden, clear shortcut flag
                root.osdShortcutActive = false;
            }
        }

        function onUtilitiesChanged() {
            if (root.screenState.utilities) {
                // Utilities became visible, immediately check if this should be shortcut mode
                const inUtilitiesArea = Config.bar.position === "bottom" ? root.inTopPanel(root.panels.utilities, root.mouseX, root.mouseY) : root.inBottomPanel(root.panels.utilities, root.mouseX, root.mouseY, true);
                if (!root.Config.utilities.showOnHover || !inUtilitiesArea) {
                    root.utilitiesShortcutActive = true;
                }
            } else {
                // Utilities hidden, clear shortcut flag
                root.utilitiesShortcutActive = false;
            }
        }

        function onSidebarChanged() {
            if (root.screenState.sidebar) {
                // Sidebar became visible, immediately check if this should be shortcut mode
                const inSidebarArea = root.inSidebarPanel(root.mouseX, root.mouseY)
                    || (root.panels.sidebarSharesUtilitiesSide && (root.inRightPanel(root.panels.sessionWrapper, root.mouseX, root.mouseY) || root.inRightPanel(root.panels.utilities, root.mouseX, root.mouseY)));
                if (!inSidebarArea)
                    root.sidebarShortcutActive = true;
            } else {
                // Sidebar hidden, clear shortcut flag
                root.sidebarShortcutActive = false;
            }
        }

        target: root.screenState
    }
}
