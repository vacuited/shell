pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components.controls
import qs.modules.nexus.common
import qs.services

PageBase {
    id: root

    readonly property list<MenuItem> positionItems: [
        MenuItem {
            property string value: "top"

            text: qsTr("Top")
        },
        MenuItem {
            property string value: "bottom"

            text: qsTr("Bottom")
        },
        MenuItem {
            property string value: "left"

            text: qsTr("Left")
        },
        MenuItem {
            property string value: "right"

            text: qsTr("Right")
        }
    ]

    title: qsTr("Taskbar")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Behaviour
        SectionHeader {
            first: true
            text: Tr.tr("Behaviour")
        }

        NavRow {
            first: true
            icon: "dashboard_customize"
            text: qsTr("Edit live on desktop")
            subtext: qsTr("Arrange taskbar components and style directly on your live desktop")
            onClicked: {
                if (typeof Visibilities.openDesktopEdit === "function")
                    Visibilities.openDesktopEdit("taskbar", root.nState.targetScreen);
                else
                    Visibilities.desktopWidgetsUnlocked = true;
            }
        }

        ToggleRow {
            text: qsTr("Persistent")
            subtext: qsTr("Keep the bar visible at all times")
            configNode: root.targetConfig.bar
            propertyName: "persistent"
            checked: root.targetConfig.bar.persistent
            onToggled: {
                root.targetConfig.bar.persistent = checked;
                root.targetConfig.save();
            }
        }

        SelectRow {
            Layout.fillWidth: true
            label: qsTr("Position")
            subtext: qsTr("Screen edge to place the bar on")
            configNode: root.targetConfig.bar
            propertyName: "position"
            active: {
                for (let i = 0; i < positionItems.length; i++) {
                    if (positionItems[i].value === root.targetConfig.bar.position)
                        return positionItems[i];
                }
                return positionItems[0];
            }
            menuItems: positionItems
            onSelected: item => {
                root.targetConfig.bar.position = item.value;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show on hover")
            subtext: qsTr("Reveal the bar when the cursor reaches the screen edge")
            configNode: root.targetConfig.bar
            propertyName: "showOnHover"
            checked: root.targetConfig.bar.showOnHover
            onToggled: {
                root.targetConfig.bar.showOnHover = checked;
                root.targetConfig.save();
            }
        }

        StepperRow {
            last: true
            label: qsTr("Drag threshold")
            subtext: qsTr("Pixels dragged before the bar reveals")
            configNode: root.targetConfig.bar
            propertyName: "dragThreshold"
            value: root.targetConfig.bar.dragThreshold
            from: 0
            to: 200
            stepSize: 5
            onMoved: v => {
                root.targetConfig.bar.dragThreshold = v;
                root.targetConfig.save();
            }
        }

        // Components
        SectionHeader {
            text: Tr.tr("Components")
        }

        NavRow {
            first: true
            icon: "view_agenda"
            text: qsTr("Taskbar components")
            subtext: qsTr("Add, remove or reorder components")
            onClicked: root.nState.openSubPage(6)
        }

        NavRow {
            icon: "power_settings_new"
            text: qsTr("Power hub")
            subtext: root.targetConfig.session.powerHub === true ? qsTr("Enabled · radial menu, emblem") : qsTr("Disabled · classic side drawer")
            onClicked: root.nState.openSubPage(19)
        }

        NavRow {
            icon: "workspaces"
            text: qsTr("Workspaces")
            subtext: qsTr("Indicators, window icons")
            onClicked: root.nState.openSubPage(7)
        }

        NavRow {
            icon: "web_asset"
            text: qsTr("Active window")
            subtext: qsTr("Title display, popout")
            onClicked: root.nState.openSubPage(8)
        }

        NavRow {
            icon: "dock"
            text: qsTr("Dock")
            subtext: qsTr("Positioning, recoloring")
            onClicked: root.nState.openSubPage(12)
        }

        NavRow {
            icon: "widgets"
            text: qsTr("Tray")
            subtext: qsTr("System tray icons")
            onClicked: root.nState.openSubPage(9)
        }

        NavRow {
            icon: "signal_cellular_alt"
            text: qsTr("Status icons")
            subtext: qsTr("Visible indicators")
            onClicked: root.nState.openSubPage(10)
        }

        NavRow {
            icon: "schedule"
            text: qsTr("Clock")
            subtext: qsTr("Date, icon, background")
            onClicked: root.nState.openSubPage(11)
        }

        NavRow {
            icon: "code"
            text: qsTr("GitHub")
            subtext: qsTr("Contributions, token setup")
            onClicked: root.nState.openSubPage(13)
        }

        NavRow {
            last: true
            icon: "music_note"
            text: qsTr("Spotify")
            subtext: qsTr("Visualizer, title length, background")
            onClicked: root.nState.openSubPage(14)
        }

        // Scroll actions
        SectionHeader {
            text: Tr.tr("Scroll actions")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Workspaces")
            subtext: Tr.tr("Scroll over the workspace indicator to switch workspaces")
            checked: Config.bar.scrollActions.workspaces
            onToggled: GlobalConfig.bar.scrollActions.workspaces = checked
        }

        ToggleRow {
            text: Tr.tr("Volume")
            subtext: Tr.tr("Scroll on the top half of the bar to adjust volume")
            checked: Config.bar.scrollActions.volume
            onToggled: GlobalConfig.bar.scrollActions.volume = checked
        }

        ToggleRow {
            last: true
            text: Tr.tr("Brightness")
            subtext: Tr.tr("Scroll on the bottom half of the bar to adjust brightness")
            checked: Config.bar.scrollActions.brightness
            onToggled: GlobalConfig.bar.scrollActions.brightness = checked
        }

        // Pomodoro
        SectionHeader {
            text: qsTr("Pomodoro")
        }

        ToggleRow {
            first: true
            text: qsTr("Show popout")
            subtext: qsTr("Show the Pomodoro controls popout on hover")
            configNode: root.targetConfig.bar.popouts
            propertyName: "pomodoro"
            checked: root.targetConfig.bar.popouts.pomodoro ?? true
            onToggled: {
                if ("pomodoro" in root.targetConfig.bar.popouts) {
                    root.targetConfig.bar.popouts.pomodoro = checked;
                    root.targetConfig.save();
                }
            }
        }

        ToggleRow {
            text: qsTr("Show subject")
            subtext: qsTr("Display the active study subject pill next to the timer")
            configNode: root.targetConfig.bar.pomodoro ?? null
            propertyName: "showSubject"
            checked: root.targetConfig.bar.pomodoro?.showSubject ?? true
            onToggled: {
                if (root.targetConfig.bar.pomodoro) {
                    root.targetConfig.bar.pomodoro.showSubject = checked;
                    root.targetConfig.save();
                }
            }
        }

        ToggleRow {
            last: true
            text: qsTr("Auto-hide")
            subtext: qsTr("Hide the Pomodoro entry when no focus session is active")
            configNode: root.targetConfig.bar.pomodoro ?? null
            propertyName: "autoHide"
            checked: root.targetConfig.bar.pomodoro?.autoHide ?? false
            onToggled: {
                if (root.targetConfig.bar.pomodoro) {
                    root.targetConfig.bar.pomodoro.autoHide = checked;
                    root.targetConfig.save();
                }
            }
        }
    }
}
