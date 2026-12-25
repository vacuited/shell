pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.modules.nexus

ColumnLayout {
    id: root

    property string screenName: ""
    property var screenState: null

    readonly property var effectiveConfig: root.screenName !== "" ? GlobalConfig.forScreen(root.screenName) : GlobalConfig
    readonly property string sidebarPosition: String(effectiveConfig.sidebar.position ?? "auto")
    readonly property real uiScale: Math.max(0.70, Math.min(1.30, Number(GlobalConfig.appearance.scale ?? 1.0)))
    readonly property bool islandsEnabled: Boolean(GlobalConfig.appearance.islands)
    readonly property int islandGap: Math.round(Number(GlobalConfig.appearance.islandGap ?? 8))
    readonly property int islandBarPadding: Math.round(Number(GlobalConfig.appearance.islandBarPadding ?? 4))
    readonly property int islandWidgetGap: Math.round(Number(GlobalConfig.appearance.islandWidgetGap ?? 6))

    readonly property list<var> sidebarPositions: [
        { key: "auto", label: qsTr("Auto"), icon: "sync_alt" },
        { key: "left", label: qsTr("Left"), icon: "dock_to_left" },
        { key: "right", label: qsTr("Right"), icon: "dock_to_right" }
    ]

    readonly property list<real> scalePresets: [0.75, 0.85, 1.0, 1.15, 1.25]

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

    function toggleSidebarHover(): void {
        const target = targetForSidebarProp("showOnHover");
        target.sidebar.showOnHover = !root.effectiveConfig.sidebar.showOnHover;
        target.save();
    }

    function togglePreviewSidebar(): void {
        if (root.screenState)
            root.screenState.sidebar = !root.screenState.sidebar;
    }

    function setUiScale(nextScale: real): void {
        const clamped = Math.max(0.70, Math.min(1.30, Math.round(nextScale * 20) / 20));
        GlobalConfig.appearance.scale = clamped;
        GlobalConfig.save();
    }

    function stepAppearanceInt(propKey: string, delta: int, minVal: int, maxVal: int, fallbackVal: int): void {
        if (!(propKey in GlobalConfig.appearance))
            return;
        const cur = Number(GlobalConfig.appearance[propKey] ?? fallbackVal);
        const next = Math.max(minVal, Math.min(maxVal, Math.round(cur + delta)));
        GlobalConfig.appearance[propKey] = next;
        GlobalConfig.save();
    }

    spacing: Tokens.spacing.medium

    // Sidebar section
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small

        StyledText {
            text: qsTr("Sidebar")
            color: Colours.palette.onSurfaceVariant
            font: root.Tokens.font.label.small
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            Repeater {
                model: root.sidebarPositions

                delegate: EditChip {
                    required property var modelData

                    text: modelData.label
                    icon: modelData.icon
                    compact: true
                    active: root.sidebarPosition === modelData.key
                    onClicked: root.setSidebarPosition(modelData.key)
                }
            }

            EditChip {
                text: qsTr("Show on Hover")
                icon: "mouse"
                compact: true
                active: Boolean(root.effectiveConfig.sidebar.showOnHover)
                onClicked: root.toggleSidebarHover()
            }

            EditChip {
                text: qsTr("Preview Sidebar")
                icon: "view_sidebar"
                compact: true
                active: Boolean(root.screenState?.sidebar)
                disabled: !root.screenState
                onClicked: root.togglePreviewSidebar()
            }
        }
    }

    // UI Scale section
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small

        StyledText {
            text: qsTr("UI Scale")
            color: Colours.palette.onSurfaceVariant
            font: root.Tokens.font.label.small
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            Flow {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: root.Tokens.spacing.small

                Repeater {
                    model: root.scalePresets

                    delegate: EditChip {
                        required property real modelData

                        text: modelData.toFixed(2) + "×"
                        compact: true
                        active: Math.abs(root.uiScale - modelData) < 0.01
                        onClicked: root.setUiScale(modelData)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: false
                Layout.alignment: Qt.AlignVCenter
                spacing: root.Tokens.spacing.extraSmall

                EditChip {
                    icon: "remove"
                    compact: true
                    disabled: root.uiScale <= 0.701
                    onClicked: root.setUiScale(root.uiScale - 0.05)
                }

                EditChip {
                    text: root.uiScale.toFixed(2) + "×"
                    compact: true
                    active: Math.abs(root.uiScale - 1.0) > 0.005
                    onClicked: root.setUiScale(1.0)
                }

                EditChip {
                    icon: "add"
                    compact: true
                    disabled: root.uiScale >= 1.299
                    onClicked: root.setUiScale(root.uiScale + 0.05)
                }
            }
        }
    }

    // Islands Spacing section (shown only in Islands mode)
    ColumnLayout {
        visible: root.islandsEnabled
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small

        StyledText {
            text: qsTr("Islands Spacing")
            color: Colours.palette.onSurfaceVariant
            font: root.Tokens.font.label.small
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            IslandStepper {
                label: qsTr("Island Gap")
                value: root.islandGap
                minVal: 0
                maxVal: 24
                onDecremented: root.stepAppearanceInt("islandGap", -2, 0, 24, 8)
                onIncremented: root.stepAppearanceInt("islandGap", 2, 0, 24, 8)
            }

            IslandStepper {
                label: qsTr("Bar Padding")
                value: root.islandBarPadding
                minVal: 0
                maxVal: 14
                onDecremented: root.stepAppearanceInt("islandBarPadding", -1, 0, 14, 4)
                onIncremented: root.stepAppearanceInt("islandBarPadding", 1, 0, 14, 4)
            }

            IslandStepper {
                label: qsTr("Widget Gap")
                value: root.islandWidgetGap
                minVal: 2
                maxVal: 20
                onDecremented: root.stepAppearanceInt("islandWidgetGap", -2, 2, 20, 6)
                onIncremented: root.stepAppearanceInt("islandWidgetGap", 2, 2, 20, 6)
            }
        }
    }

    // Surface & Deep Settings row
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.small

        StyledText {
            text: qsTr("Surface & Deep Settings")
            color: Colours.palette.onSurfaceVariant
            font: root.Tokens.font.label.small
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            Flow {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: root.Tokens.spacing.small

                EditChip {
                    text: qsTr("Transparency")
                    icon: "blur_on"
                    compact: true
                    active: Boolean(GlobalConfig.appearance.transparency.enabled)
                    onClicked: {
                        GlobalConfig.appearance.transparency.enabled = !GlobalConfig.appearance.transparency.enabled;
                        GlobalConfig.save();
                    }
                }

                EditChip {
                    text: qsTr("Shadows")
                    icon: "shadow"
                    compact: true
                    active: GlobalConfig.appearance.shadow !== false
                    onClicked: {
                        GlobalConfig.appearance.shadow = !(GlobalConfig.appearance.shadow !== false);
                        GlobalConfig.save();
                    }
                }
            }

            EditChip {
                Layout.fillWidth: false
                text: qsTr("Open Full Nexus")
                icon: "open_in_new"
                compact: true
                onClicked: WindowFactory.openPage(PageRegistry.indexOfKey("panels"), 0)
            }
        }
    }

    component IslandStepper: StyledRect {
        id: stepper

        required property string label
        required property int value
        required property int minVal
        required property int maxVal

        signal decremented()
        signal incremented()

        implicitWidth: Math.round(stepperRow.implicitWidth + root.Tokens.padding.medium * 2)
        implicitHeight: Math.round(stepperRow.implicitHeight + root.Tokens.padding.small * 2)
        radius: root.Tokens.rounding.large
        color: Colours.palette.surfaceContainerHigh
        border.width: 1
        border.color: Qt.alpha(Colours.palette.outlineVariant, 0.45)

        RowLayout {
            id: stepperRow

            anchors.centerIn: parent
            spacing: root.Tokens.spacing.small

            StyledText {
                text: stepper.label
                color: Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.small
                Layout.alignment: Qt.AlignVCenter
            }

            EditChip {
                icon: "remove"
                compact: true
                disabled: stepper.value <= stepper.minVal
                onClicked: stepper.decremented()
            }

            StyledText {
                Layout.preferredWidth: 34
                horizontalAlignment: Text.AlignHCenter
                text: stepper.value + "px"
                color: Colours.palette.onSurface
                font: root.Tokens.font.label.medium
                Layout.alignment: Qt.AlignVCenter
            }

            EditChip {
                icon: "add"
                compact: true
                disabled: stepper.value >= stepper.maxVal
                onClicked: stepper.incremented()
            }
        }
    }
}
