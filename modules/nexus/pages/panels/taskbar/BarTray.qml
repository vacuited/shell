pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import Caelestia.Config
import Caelestia.I18n
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Tray")
    isSubPage: true

    readonly property var hiddenIds: GlobalConfig.bar.tray.hiddenIcons ?? []
    readonly property var trayEntries: {
        const seen = {};
        const out = [];
        const hidden = root.hiddenIds;
        const activeItems = SystemTray.items?.values ?? [];
        for (let i = 0; i < activeItems.length; i++) {
            const item = activeItems[i];
            if (!item || item.status === Status.Passive || !item.id || seen[item.id])
                continue;
            seen[item.id] = true;
            const title = (item.title && item.title.length > 0) ? item.title : item.id;
            out.push({
                id: item.id,
                label: title,
                subtext: title !== item.id ? item.id : qsTr("Running tray icon"),
                visible: !hidden.includes(item.id)
            });
        }
        for (let i = 0; i < hidden.length; i++) {
            const id = hidden[i];
            if (!id || seen[id])
                continue;
            seen[id] = true;
            out.push({
                id: id,
                label: id,
                subtext: qsTr("Hidden (not currently running)"),
                visible: false
            });
        }
        return out;
    }

    function setTrayIconVisible(iconId: string, show: bool): void {
        if (!iconId)
            return;
        const current = GlobalConfig.bar.tray.hiddenIcons ? [...GlobalConfig.bar.tray.hiddenIcons] : [];
        const idx = current.indexOf(iconId);
        if (show && idx !== -1) {
            current.splice(idx, 1);
            GlobalConfig.bar.tray.hiddenIcons = current;
            GlobalConfig.save();
        } else if (!show && idx === -1) {
            current.push(iconId);
            GlobalConfig.bar.tray.hiddenIcons = current;
            GlobalConfig.save();
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        ToggleRow {
            first: true
            text: qsTr("Background")
            configNode: root.targetConfig.bar.tray
            propertyName: "background"
            checked: root.targetConfig.bar.tray.background
            onToggled: {
                root.targetConfig.bar.tray.background = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Recolour icons")
            configNode: root.targetConfig.bar.tray
            propertyName: "recolour"
            checked: root.targetConfig.bar.tray.recolour
            onToggled: {
                root.targetConfig.bar.tray.recolour = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Compact")
            configNode: root.targetConfig.bar.tray
            propertyName: "compact"
            checked: root.targetConfig.bar.tray.compact
            onToggled: {
                root.targetConfig.bar.tray.compact = checked;
                root.targetConfig.save();
            }
        }

        ToggleRow {
            last: true
            text: qsTr("Popout on hover")
            subtext: qsTr("Show the tray menu popout when hovering")
            configNode: root.targetConfig.bar.popouts
            propertyName: "tray"
            checked: root.targetConfig.bar.popouts.tray
            onToggled: {
                root.targetConfig.bar.popouts.tray = checked;
                root.targetConfig.save();
            }
        }

        SectionHeader {
            text: qsTr("Tray icons")
        }

        InfoRow {
            visible: root.trayEntries.length === 0
            first: true
            last: true
            icon: "apps"
            label: qsTr("No tray icons detected")
            subtext: qsTr("Running tray apps appear here so you can hide duplicates like nm-applet")
        }

        Repeater {
            model: root.trayEntries

            ToggleRow {
                required property var modelData
                required property int index

                first: index === 0
                last: index === root.trayEntries.length - 1
                text: modelData.label
                subtext: modelData.subtext
                checked: modelData.visible
                onToggled: root.setTrayIconVisible(modelData.id, checked)
            }
        }
    }
}
