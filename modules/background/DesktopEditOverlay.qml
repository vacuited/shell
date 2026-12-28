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
        WlrLayershell.layer: WlrLayer.Overlay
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

        readonly property Region drawerMaskRegion: Region {
            x: Math.max(0, Math.floor(hudContent.drawerMaskX) - 2)
            y: Math.max(0, Math.floor(hudContent.drawerMaskY) - 2)
            width: (Visibilities.desktopWidgetsUnlocked && hudContent.drawerMaskW > 0 && hudContent.drawerMaskH > 0)
                ? Math.ceil(hudContent.drawerMaskW) + 4
                : 0
            height: (Visibilities.desktopWidgetsUnlocked && hudContent.drawerMaskW > 0 && hudContent.drawerMaskH > 0)
                ? Math.ceil(hudContent.drawerMaskH) + 4
                : 0
        }

        readonly property Region barMaskRegion: Region {
            x: Math.max(0, Math.floor(hudContent.barMaskX))
            y: Math.max(0, Math.floor(hudContent.barMaskY))
            width: (Visibilities.desktopWidgetsUnlocked && hudContent.directBarEditActive && hudContent.barMaskW > 0 && hudContent.barMaskH > 0)
                ? Math.ceil(hudContent.barMaskW)
                : 0
            height: (Visibilities.desktopWidgetsUnlocked && hudContent.directBarEditActive && hudContent.barMaskW > 0 && hudContent.barMaskH > 0)
                ? Math.ceil(hudContent.barMaskH)
                : 0
        }

        readonly property Region barInspectorMaskRegion: Region {
            x: Math.max(0, Math.floor(hudContent.barInspectorMaskX) - 2)
            y: Math.max(0, Math.floor(hudContent.barInspectorMaskY) - 2)
            width: (Visibilities.desktopWidgetsUnlocked && hudContent.directBarEditActive && hudContent.barInspectorMaskW > 0 && hudContent.barInspectorMaskH > 0)
                ? Math.ceil(hudContent.barInspectorMaskW) + 4
                : 0
            height: (Visibilities.desktopWidgetsUnlocked && hudContent.directBarEditActive && hudContent.barInspectorMaskW > 0 && hudContent.barInspectorMaskH > 0)
                ? Math.ceil(hudContent.barInspectorMaskH) + 4
                : 0
        }

        readonly property Region fullDragMaskRegion: Region {
            x: 0
            y: 0
            width: (Visibilities.desktopWidgetsUnlocked && hudContent.activeDragSession) ? Math.ceil(win.width) : 0
            height: (Visibilities.desktopWidgetsUnlocked && hudContent.activeDragSession) ? Math.ceil(win.height) : 0
        }

        mask: Region {
            regions: {
                if (!Visibilities.desktopWidgetsUnlocked)
                    return [];
                if (hudContent.activeDragSession)
                    return [win.fullDragMaskRegion];
                const out = [win.drawerMaskRegion];
                if (hudContent.directBarEditActive && hudContent.barMaskW > 0 && hudContent.barMaskH > 0)
                    out.push(win.barMaskRegion);
                if (hudContent.directBarEditActive && hudContent.barInspectorMaskW > 0 && hudContent.barInspectorMaskH > 0)
                    out.push(win.barInspectorMaskRegion);
                return out;
            }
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
