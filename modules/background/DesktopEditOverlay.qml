pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.effects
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
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        color: "transparent"
        surfaceFormat.opaque: false

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        mask: Region {
            x: Math.floor(hudColumn.x) - 4
            y: Math.floor(hudColumn.y) - 4
            width: Math.ceil(hudColumn.width) + 8
            height: Math.ceil(hudColumn.height) + 8
        }

        Shortcut {
            sequence: "Escape"
            enabled: Visibilities.desktopWidgetsUnlocked
            onActivated: {
                if (Visibilities.desktopEditTab !== "")
                    Visibilities.desktopEditTab = "";
                else
                    Visibilities.closeDesktopEdit();
            }
        }

        Item {
            id: hudRoot

            readonly property bool dockAtTop: hudRoot.Config.bar.position === "bottom"
            readonly property bool sheetOpen: Visibilities.desktopEditTab !== ""

            readonly property list<var> editTabs: [
                { key: "widgets", label: qsTr("Widgets"), icon: "widgets" },
                { key: "taskbar", label: qsTr("Taskbar"), icon: "view_agenda" },
                { key: "notch", label: qsTr("Notch"), icon: "dock_to_top" },
                { key: "layout", label: qsTr("Layout"), icon: "dashboard_customize" }
            ]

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

            function toggleTab(key: string): void {
                Visibilities.desktopEditTab = (Visibilities.desktopEditTab === key) ? "" : key;
            }

            anchors.fill: parent
            Config.screen: win.screen.name
            Tokens.screen: win.screen.name

            Item {
                id: hudColumn

                readonly property int hudGap: hudRoot.Tokens.spacing.small + 2

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: hudRoot.dockAtTop ? parent.top : undefined
                anchors.topMargin: hudRoot.dockAtTop ? 22 : 0
                anchors.bottom: hudRoot.dockAtTop ? undefined : parent.bottom
                anchors.bottomMargin: hudRoot.dockAtTop ? 0 : 22

                width: Math.round(Math.max(dockPill.width, sheetCard.visible ? sheetCard.width : 0))
                height: Math.round(dockPill.height + (sheetCard.visible ? sheetCard.height + hudGap : 0))

                // Expandable sheet panel (above dock when !dockAtTop, below dock when dockAtTop)
                Item {
                    id: sheetCard

                    readonly property int maxSheetHeight: Math.max(220, Math.min(Math.round(hudRoot.height - 150), 400))
                    readonly property int contentHeight: tabLoader.item ? Math.ceil(tabLoader.item.implicitHeight) : 140
                    readonly property int desiredHeight: Math.round(sheetHeader.implicitHeight + contentHeight + hudRoot.Tokens.padding.large * 2 + hudRoot.Tokens.spacing.medium + 2)

                    visible: hudRoot.sheetOpen
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: hudRoot.dockAtTop ? (dockPill.height + hudColumn.hudGap) : 0
                    width: Math.max(320, Math.min(Math.round(hudRoot.width - 48), 680))
                    height: Math.min(maxSheetHeight, Math.max(160, desiredHeight))

                    Elevation {
                        anchors.fill: sheetSurface
                        radius: sheetSurface.radius
                        level: 3
                    }

                    StyledRect {
                        id: sheetSurface

                        anchors.fill: parent
                        radius: hudRoot.Tokens.rounding.extraLarge
                        color: Colours.palette.surfaceContainer
                        border.width: 1
                        border.color: Colours.palette.outlineVariant

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: hudRoot.Tokens.padding.large
                            spacing: hudRoot.Tokens.spacing.medium

                            RowLayout {
                                id: sheetHeader

                                Layout.fillWidth: true
                                spacing: hudRoot.Tokens.spacing.small

                                MaterialIcon {
                                    text: hudRoot.tabIconFor(Visibilities.desktopEditTab)
                                    fill: 1
                                    color: Colours.palette.primary
                                    fontStyle: hudRoot.Tokens.font.icon.small
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: hudRoot.tabTitleFor(Visibilities.desktopEditTab)
                                    color: Colours.palette.onSurface
                                    font: hudRoot.Tokens.font.title.small
                                    elide: Text.ElideRight
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                EditChip {
                                    icon: "close"
                                    compact: true
                                    onClicked: Visibilities.desktopEditTab = ""
                                }
                            }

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

                                Loader {
                                    id: tabLoader

                                    width: sheetFlick.width
                                    active: hudRoot.sheetOpen
                                    sourceComponent: {
                                        switch (Visibilities.desktopEditTab) {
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

                // Floating Edit Dock Pill
                Item {
                    id: dockPill

                    anchors.horizontalCenter: parent.horizontalCenter
                    y: hudRoot.dockAtTop ? 0 : (sheetCard.visible ? sheetCard.height + hudColumn.hudGap : 0)
                    width: Math.round(dockRow.implicitWidth + hudRoot.Tokens.padding.medium * 2 + 4)
                    height: Math.round(dockRow.implicitHeight + hudRoot.Tokens.padding.small * 2)

                    Elevation {
                        anchors.fill: dockSurface
                        radius: dockSurface.radius
                        level: 3
                    }

                    StyledRect {
                        id: dockSurface

                        anchors.fill: parent
                        radius: hudRoot.Tokens.rounding.full
                        color: Colours.palette.surfaceContainer
                        border.width: 1
                        border.color: Colours.palette.outlineVariant

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                        }

                        RowLayout {
                            id: dockRow

                            anchors.centerIn: parent
                            spacing: hudRoot.Tokens.spacing.small

                            RowLayout {
                                Layout.leftMargin: hudRoot.Tokens.padding.small
                                Layout.rightMargin: hudRoot.Tokens.padding.extraSmall
                                spacing: hudRoot.Tokens.spacing.extraSmall + 2

                                MaterialIcon {
                                    text: "tune"
                                    color: Colours.palette.primary
                                    fontStyle: hudRoot.Tokens.font.icon.small
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                StyledText {
                                    text: qsTr("Edit Desktop")
                                    color: Colours.palette.onSurfaceVariant
                                    font: hudRoot.Tokens.font.label.medium
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }

                            Repeater {
                                model: hudRoot.editTabs

                                delegate: EditChip {
                                    required property var modelData

                                    text: modelData.label
                                    icon: modelData.icon
                                    active: Visibilities.desktopEditTab === modelData.key
                                    onClicked: hudRoot.toggleTab(modelData.key)
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 20
                                Layout.alignment: Qt.AlignVCenter
                                color: Colours.palette.outlineVariant
                                opacity: 0.7
                            }

                            EditChip {
                                text: qsTr("Done")
                                icon: "check"
                                active: true
                                onClicked: Visibilities.closeDesktopEdit()
                            }
                        }
                    }
                }
            }

            Component {
                id: widgetsTabComp

                WidgetsEditTab {
                    screenName: win.screen.name
                }
            }

            Component {
                id: taskbarTabComp

                TaskbarEditTab {
                    screenName: win.screen.name
                }
            }

            Component {
                id: notchTabComp

                NotchEditTab {
                    screenName: win.screen.name
                }
            }

            Component {
                id: layoutTabComp

                LayoutEditTab {
                    screenName: win.screen.name
                    screenState: ShellState.forScreen(win.screen)
                }
            }
        }
    }
}
