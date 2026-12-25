pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.modules.nexus.common
import qs.services

PageBase {
    id: root

    title: Tr.tr("Sidebar")
    isSubPage: true

    readonly property list<string> positionValues: ["auto", "left", "right"]
    readonly property list<MenuItem> positionItems: [
        MenuItem { text: Tr.tr("Auto (opposite bar)") },
        MenuItem { text: Tr.tr("Left") },
        MenuItem { text: Tr.tr("Right") }
    ]
    readonly property string currentPosition: root.targetConfig.sidebar.position ?? "auto"
    readonly property int currentPositionIndex: Math.max(0, positionValues.indexOf(currentPosition))

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        SectionHeader {
            first: true
            text: Tr.tr("General")
        }

        ToggleRow {
            first: true
            Layout.fillWidth: true
            text: qsTr("Enabled")
            configNode: root.targetConfig.sidebar
            propertyName: "enabled"
            checked: root.targetConfig.sidebar.enabled
            onToggled: {
                root.targetConfig.sidebar.enabled = checked;
                root.targetConfig.save();
            }
        }

        SelectRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing
            Layout.fillWidth: true
            label: Tr.tr("Position")
            subtext: Tr.tr("Screen edge where the sidebar opens")
            configNode: root.targetConfig.sidebar
            propertyName: "position"
            menuItems: root.positionItems
            active: root.positionItems[root.currentPositionIndex]
            onSelected: item => {
                const idx = root.positionItems.indexOf(item);
                if (idx !== -1) {
                    root.targetConfig.sidebar.position = root.positionValues[idx];
                    root.targetConfig.save();
                }
            }
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing
            Layout.fillWidth: true
            text: Tr.tr("Show on hover")
            subtext: Tr.tr("Reveal when the cursor reaches the screen edge")
            configNode: root.targetConfig.sidebar
            propertyName: "showOnHover"
            checked: root.targetConfig.sidebar.showOnHover
            onToggled: {
                root.targetConfig.sidebar.showOnHover = checked;
                root.targetConfig.save();
            }
        }

        StepperRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing
            Layout.fillWidth: true
            last: true
            label: qsTr("Drag threshold")
            subtext: qsTr("Pixels dragged before the sidebar opens")
            configNode: root.targetConfig.sidebar
            propertyName: "dragThreshold"
            value: root.targetConfig.sidebar.dragThreshold
            from: 0
            to: 200
            stepSize: 5
            onMoved: v => {
                root.targetConfig.sidebar.dragThreshold = v;
                root.targetConfig.save();
            }
        }

        // News
        SectionHeader {
            text: qsTr("News")
        }

        ToggleRow {
            Layout.fillWidth: true
            first: true
            last: true
            text: qsTr("Show News Tab")
            subtext: qsTr("Show the Arch Linux news tab in the sidebar")
            configNode: root.targetConfig.sidebar
            propertyName: "showNews"
            checked: root.targetConfig.sidebar.showNews !== false
            onToggled: {
                root.targetConfig.sidebar.showNews = checked;
                root.targetConfig.save();
            }
        }

        // AI Assistant
        SectionHeader {
            text: qsTr("AI Assistant")
        }

        ToggleRow {
            Layout.fillWidth: true
            first: true
            text: qsTr("Enable Assistant")
            subtext: qsTr("Show the AI Assistant in the sidebar")
            configNode: root.targetConfig.ai
            propertyName: "enableOllama"
            checked: root.targetConfig.ai.enableOllama
            onToggled: {
                root.targetConfig.ai.enableOllama = checked;
                root.targetConfig.ai.enableOpenRouter = checked;
                root.targetConfig.save();
            }
        }

        NavRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing
            Layout.fillWidth: true
            icon: "hub"
            text: qsTr("AI Providers")
            subtext: qsTr("%1 configured (%2 active)").arg(AiProviders.providers.length).arg(AiProviders.activeProvider ? AiProviders.activeProvider.name : "")
            onClicked: root.nState.openSubPage(15)
        }

        NavRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing
            Layout.fillWidth: true
            last: true
            icon: "build"
            text: qsTr("AI Tools")
            subtext: root.targetConfig.ai.enableCelestialMode ? qsTr("Enabled (Search, Vision, Media...)") : qsTr("Disabled")
            onClicked: root.nState.openSubPage(16)
        }
    }
}
