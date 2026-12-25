pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.components.containers
import qs.services
import "edit"

Variants {
    model: {
        const list = Screens.screens;
        if (!list || list.length === 0)
            return [];
        const targetName = Visibilities.desktopEditScreen || (Hypr.focusedMonitor?.name ?? "") || list[0].name;
        const found = list.filter(s => s.name === targetName);
        return found.length > 0 ? [found[0]] : [list[0]];
    }

    StyledWindow {
        id: win

        required property ShellScreen modelData

        screen: modelData
        name: "desktop-edit-hud"
        animType: StyledWindow.NoAnim
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        // CRITICAL: Never steal keyboard focus from terminals, browsers, or chat!
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        surfaceFormat.opaque: false

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        function syncBlurRule(): void {
            if (!Hypr?.extras)
                return;
            const trEnabled = hudContent.effectiveTransparency;
            const blur = trEnabled && hudContent.Tokens.transparency.blurEnabled;
            const ignoreAlpha = Math.max(0.05, hudContent.Tokens.transparency.base - 0.05);
            const rule = `eval hl.layer_rule({ match = { namespace = "%1" }, %2 = %3 })`;
            Hypr.extras.batchMessage([
                `eval hl.layer_rule({ match = { namespace = "${win.WlrLayershell.namespace}" }, no_anim = true })`,
                rule.arg(win.WlrLayershell.namespace).arg("blur").arg(blur),
                rule.arg(win.WlrLayershell.namespace).arg("ignore_alpha").arg(ignoreAlpha)
            ]);
        }

        Component.onCompleted: {
            Visibilities.desktopEditKeepLoaded = true;
            win.syncBlurRule();
            hudContent.startEntrance();
        }

        Component.onDestruction: {
            if (!Visibilities.desktopWidgetsUnlocked)
                Visibilities.desktopEditKeepLoaded = false;
        }

        readonly property alias hudContent: hudContent

        readonly property Region dockMaskRegion: Region {
            x: Math.max(0, Math.floor(hudContent.dockMaskX) - 2)
            y: Math.max(0, Math.floor(hudContent.dockMaskY) - 2)
            width: (Visibilities.desktopWidgetsUnlocked && hudContent.dockMaskW > 0 && hudContent.dockMaskH > 0)
                ? Math.ceil(hudContent.dockMaskW) + 4
                : 0
            height: (Visibilities.desktopWidgetsUnlocked && hudContent.dockMaskW > 0 && hudContent.dockMaskH > 0)
                ? Math.ceil(hudContent.dockMaskH) + 4
                : 0
        }

        readonly property Region sheetMaskRegion: Region {
            x: Math.max(0, Math.floor(hudContent.sheetMaskX) - 2)
            y: Math.max(0, Math.floor(hudContent.sheetMaskY) - 2)
            width: (Visibilities.desktopWidgetsUnlocked && hudContent.sheetOpen && hudContent.sheetMaskW > 0 && hudContent.sheetMaskH > 0)
                ? Math.ceil(hudContent.sheetMaskW) + 4
                : 0
            height: (Visibilities.desktopWidgetsUnlocked && hudContent.sheetOpen && hudContent.sheetMaskW > 0 && hudContent.sheetMaskH > 0)
                ? Math.ceil(hudContent.sheetMaskH) + 4
                : 0
        }

        mask: Region {
            regions: Visibilities.desktopWidgetsUnlocked
                ? (hudContent.sheetOpen ? [win.dockMaskRegion, win.sheetMaskRegion] : [win.dockMaskRegion])
                : []
        }

        StudioHudContent {
            id: hudContent

            anchors.fill: parent
            targetScreen: win.screen
            screenName: win.screen.name
            onBlurRuleInvalidated: win.syncBlurRule()
        }
    }
}
