pragma Singleton

import Quickshell
import qs.components
import qs.services

Singleton {
    property string launcherInitialSearch: ""
    property string initialSidebarTab: "notifications"
    property string currentSidebarTab: "notifications"
    property bool pendingNewChat: false
    property bool pendingAiFocus: false
    property bool desktopWidgetsUnlocked: false
    property bool desktopEditKeepLoaded: false
    property string desktopEditTab: ""
    property string desktopEditScreen: ""
    property int desktopWidgetEditingCount: 0
    readonly property bool desktopWidgetEditing: desktopWidgetEditingCount > 0

    onDesktopWidgetsUnlockedChanged: {
        if (!desktopWidgetsUnlocked)
            desktopEditTab = "";
    }

    signal requestAiFocus()
    signal requestNewChat()

    // Backwards compatibility for custom modules
    property var bars: ({
        get: function(name) {
            for (let i = 0; i < Screens.screens.length; i++) {
                if (Screens.screens[i].name === name) {
                    const comps = ShellState.componentsFor(Screens.screens[i]);
                    if (comps) return comps.bar;
                }
            }
            return null;
        }
    })

    function load(screen: ShellScreen, visibilities: ScreenState): void {
        // Obsolete, ScreenState handles this
    }

    function registerBar(screen: ShellScreen, barWrapper: var): void {
        // Obsolete, ShellState ComponentRef handles this
    }

    function getForActive(): ScreenState {
        return ShellState.forActive();
    }

    function openDesktopEdit(tab = "", screenName = ""): void {
        if (screenName && screenName !== "")
            desktopEditScreen = screenName;
        desktopEditTab = tab || "";
        desktopWidgetsUnlocked = true;
    }

    function closeDesktopEdit(): void {
        desktopEditTab = "";
        desktopWidgetsUnlocked = false;
    }

    function openTab(tab: string): void {
        initialSidebarTab = tab || "notifications";
        const screenState = ShellState.forActive();
        screenState.sidebar = true;
        if (tab === "ai") {
            pendingAiFocus = true;
            requestAiFocus();
        }
    }

    function toggleTab(tab: string): void {
        const screenState = ShellState.forActive();
        if (screenState.sidebar && currentSidebarTab === tab) {
            screenState.sidebar = false;
            initialSidebarTab = "notifications";
            return;
        }
        initialSidebarTab = tab || "notifications";
        screenState.sidebar = true;
        if (tab === "ai") {
            pendingAiFocus = true;
            requestAiFocus();
        }
    }
}
