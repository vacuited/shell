pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.modules.nexus

ColumnLayout {
    id: root

    property string screenName: ""
    property var screenState: null

    readonly property var effectiveConfig: root.screenName !== "" ? GlobalConfig.forScreen(root.screenName) : GlobalConfig
    readonly property string sidebarPosition: String(effectiveConfig.sidebar.position ?? "auto")
    readonly property real uiScale: Math.max(0.75, Math.min(1.25, Number(GlobalConfig.appearance.scale ?? 1.0)))
    readonly property bool islandsEnabled: Boolean(GlobalConfig.appearance.islands)
    readonly property int islandGap: Math.round(Number(GlobalConfig.appearance.islandGap ?? 8))
    readonly property int islandBarPadding: Math.round(Number(GlobalConfig.appearance.islandBarPadding ?? 4))
    readonly property int islandWidgetGap: Math.round(Number(GlobalConfig.appearance.islandWidgetGap ?? 6))

    readonly property var sidebarPositions: [
        { key: "auto", label: qsTr("Auto"), icon: "sync_alt" },
        { key: "left", label: qsTr("Left"), icon: "dock_to_left" },
        { key: "right", label: qsTr("Right"), icon: "dock_to_right" }
    ]

    readonly property var scalePresetOptions: [
        { key: "0.75", label: "0.75×" },
        { key: "0.85", label: "0.85×" },
        { key: "1.00", label: "1.00×" },
        { key: "1.15", label: "1.15×" },
        { key: "1.25", label: "1.25×" }
    ]

    function targetForSidebarProp(propKey: string): var {
        if (root.screenName === "")
            return GlobalConfig;
        const scrCfg = GlobalConfig.forScreen(root.screenName);
        if (!scrCfg)
            return GlobalConfig;
        return scrCfg.sidebar.isOverride(propKey) ? scrCfg : GlobalConfig;
    }

    function setSidebarPosition(pos: string): void {
        const target = targetForSidebarProp("position");
        if ("position" in target.sidebar) {
            target.sidebar.position = pos;
            target.save();
        }
    }

    function setSidebarHover(nextVal: bool): void {
        const target = targetForSidebarProp("showOnHover");
        target.sidebar.showOnHover = nextVal;
        target.save();
    }

    function togglePreviewSidebar(): void {
        if (root.screenState)
            root.screenState.sidebar = !root.screenState.sidebar;
    }

    function setUiScale(nextScale: real, commit = true): void {
        const clamped = Math.max(0.75, Math.min(1.25, Math.round(nextScale * 20) / 20));
        GlobalConfig.appearance.scale = clamped;
        if (commit)
            GlobalConfig.save();
    }

    function setAppearanceInt(propKey: string, nextVal: int, minVal: int, maxVal: int, commit = true): void {
        if (!(propKey in GlobalConfig.appearance))
            return;
        GlobalConfig.appearance[propKey] = Math.max(minVal, Math.min(maxVal, Math.round(nextVal)));
        if (commit)
            GlobalConfig.save();
    }

    spacing: root.Tokens.spacing.medium

    // 1. Sidebar Placement & Preview
    StudioCard {
        Layout.topMargin: 2
        title: qsTr("Sidebar")
        subtitle: qsTr("Choose which screen edge hosts notifications & AI")
        icon: "view_sidebar"
        contentSpacing: root.Tokens.spacing.small + 2

        headerAccessory: [
            IconTextButton {
                icon: "view_sidebar"
                text: Boolean(root.screenState?.sidebar) ? qsTr("Hide Preview") : qsTr("Preview Sidebar")
                isRound: true
                shapeMorph: true
                isToggle: false
                disabled: !root.screenState
                type: IconTextButton.Tonal
                checked: Boolean(root.screenState?.sidebar)
                internalChecked: Boolean(root.screenState?.sidebar)
                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                horizontalPadding: root.Tokens.padding.medium
                verticalPadding: root.Tokens.padding.extraSmall + 2
                activeColour: Colours.palette.primaryContainer
                activeOnColour: Colours.palette.onPrimaryContainer
                onClicked: root.togglePreviewSidebar()
            }
        ]

        StudioSegmentedRow {
            options: root.sidebarPositions
            currentKey: root.sidebarPosition
            onSelected: key => root.setSidebarPosition(key)
        }

        StudioSwitchTile {
            compact: true
            icon: "mouse"
            label: qsTr("Show on Hover")
            sublabel: qsTr("Slide open when cursor hits the sidebar edge")
            checked: Boolean(root.effectiveConfig.sidebar.showOnHover)
            onToggled: nextVal => root.setSidebarHover(nextVal)
        }
    }

    // 2. UI Scale Slider + Quick-Snap Presets
    StudioCard {
        title: qsTr("UI Scale")
        subtitle: qsTr("Uniformly scales bars, notch, popouts, and drawers")
        icon: "aspect_ratio"
        contentSpacing: root.Tokens.spacing.small + 2

        StudioSliderRow {
            icon: "format_size"
            label: qsTr("Interface Scale")
            value: root.uiScale
            minVal: 0.75
            maxVal: 1.25
            step: 0.05
            defaultVal: 1.0
            hasDefault: true
            showStepDots: true
            valueText: root.uiScale.toFixed(2) + "×"
            onValueEdited: (nextVal, commit) => root.setUiScale(nextVal, commit)
        }

        StudioSegmentedRow {
            compact: true
            options: root.scalePresetOptions
            currentKey: root.uiScale.toFixed(2)
            onSelected: key => root.setUiScale(Number(key), true)
        }
    }

    // 3. Islands Spacing Sliders (visible in Islands mode)
    StudioCard {
        visible: root.islandsEnabled
        title: qsTr("Islands Spacing")
        subtitle: qsTr("Fine-tune gaps around floating islands and pills")
        icon: "space_dashboard"
        contentSpacing: root.Tokens.spacing.medium

        StudioSliderRow {
            icon: "horizontal_distribute"
            label: qsTr("Island Gap")
            value: root.islandGap
            minVal: 0
            maxVal: 24
            step: 2
            defaultVal: 8
            hasDefault: true
            showStepDots: true
            valueText: root.islandGap + "px"
            onValueEdited: (nextVal, commit) => root.setAppearanceInt("islandGap", Math.round(nextVal), 0, 24, commit)
        }

        StudioSliderRow {
            icon: "fit_screen"
            label: qsTr("Bar Padding")
            value: root.islandBarPadding
            minVal: 0
            maxVal: 14
            step: 1
            defaultVal: 4
            hasDefault: true
            valueText: root.islandBarPadding + "px"
            onValueEdited: (nextVal, commit) => root.setAppearanceInt("islandBarPadding", Math.round(nextVal), 0, 14, commit)
        }

        StudioSliderRow {
            icon: "grid_view"
            label: qsTr("Widget Gap")
            value: root.islandWidgetGap
            minVal: 2
            maxVal: 20
            step: 2
            defaultVal: 6
            hasDefault: true
            showStepDots: true
            valueText: root.islandWidgetGap + "px"
            onValueEdited: (nextVal, commit) => root.setAppearanceInt("islandWidgetGap", Math.round(nextVal), 2, 20, commit)
        }
    }

    // 4. Surface & Deep Settings
    StudioCard {
        title: qsTr("Surface & Nexus")
        icon: "auto_awesome"
        contentSpacing: root.Tokens.spacing.small + 2

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: root.Tokens.spacing.small
            rowSpacing: root.Tokens.spacing.small

            StudioSwitchTile {
                compact: true
                icon: "blur_on"
                label: qsTr("Transparency")
                sublabel: qsTr("Translucent glass surfaces")
                checked: Boolean(GlobalConfig.appearance.transparency.enabled)
                onToggled: nextVal => {
                    GlobalConfig.appearance.transparency.enabled = nextVal;
                    GlobalConfig.save();
                }
            }

            StudioSwitchTile {
                compact: true
                icon: "shadow"
                label: qsTr("Shadows")
                sublabel: qsTr("Soft elevation depth")
                checked: GlobalConfig.appearance.shadow !== false
                onToggled: nextVal => {
                    GlobalConfig.appearance.shadow = nextVal;
                    GlobalConfig.save();
                }
            }
        }

        ButtonRow {
            Layout.fillWidth: true

            IconTextButton {
                fillWidth: true
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                icon: "open_in_new"
                text: qsTr("Open Nexus Settings")
                font: root.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                horizontalPadding: root.Tokens.padding.large
                verticalPadding: root.Tokens.padding.small + 2
                inactiveColour: Colours.palette.secondaryContainer
                inactiveOnColour: Colours.palette.onSecondaryContainer
                onClicked: WindowFactory.openPage(PageRegistry.indexOfKey("panels"), 0)
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: root.Tokens.padding.medium
    }
}
