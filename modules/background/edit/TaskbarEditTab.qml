pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

ColumnLayout {
    id: root

    property string screenName: ""
    property string selectedSection: "center"

    readonly property string resolvedScreen: root.screenName !== "" ? root.screenName : (Config.screen || "")
    readonly property var scrCfg: resolvedScreen !== "" ? GlobalConfig.forScreen(resolvedScreen) : null
    readonly property var viewCfg: scrCfg ?? GlobalConfig

    readonly property string barPosition: root.viewCfg.bar.position
    readonly property bool isHorizontal: barPosition === "top" || barPosition === "bottom"
    readonly property bool barPersistent: root.viewCfg.bar.persistent
    readonly property bool powerHubEnabled: root.viewCfg.session.powerHub ?? true

    readonly property var edgeOptions: [
        { id: "top", label: qsTr("Top"), icon: "border_top" },
        { id: "bottom", label: qsTr("Bottom"), icon: "border_bottom" },
        { id: "left", label: qsTr("Left"), icon: "border_left" },
        { id: "right", label: qsTr("Right"), icon: "border_right" }
    ]

    readonly property var styleOptions: [
        { id: "classic", label: qsTr("Classic"), icon: "web_asset" },
        { id: "unified", label: qsTr("Unified"), icon: "crop_16_9" },
        { id: "sections", label: qsTr("Sections"), icon: "view_column" },
        { id: "widgets", label: qsTr("Widgets"), icon: "grid_view" }
    ]

    readonly property var componentCatalog: [
        { id: "logo", label: qsTr("Logo"), icon: "auto_awesome" },
        { id: "workspaces", label: qsTr("Workspaces"), icon: "workspaces" },
        { id: "activeWindow", label: qsTr("Active Window"), icon: "web_asset" },
        { id: "notch", label: qsTr("Notch"), icon: "queue_music" },
        { id: "pomodoro", label: qsTr("Pomodoro"), icon: "timer" },
        { id: "dock", label: qsTr("Dock"), icon: "dock" },
        { id: "clock", label: qsTr("Clock"), icon: "schedule" },
        { id: "tray", label: qsTr("Tray"), icon: "widgets" },
        { id: "statusIcons", label: qsTr("Status Icons"), icon: "signal_cellular_alt" },
        { id: "spotify", label: qsTr("Spotify"), icon: "music_note" },
        { id: "github", label: qsTr("GitHub"), icon: "code" },
        { id: "power", label: qsTr("Power"), icon: "power_settings_new" },
        { id: "spacer", label: qsTr("Spacer"), icon: "space_bar" }
    ]

    readonly property var componentMap: ({
        logo: { label: qsTr("Logo"), icon: "auto_awesome" },
        workspaces: { label: qsTr("Workspaces"), icon: "workspaces" },
        activeWindow: { label: qsTr("Active Window"), icon: "web_asset" },
        notch: { label: qsTr("Notch"), icon: "queue_music" },
        pomodoro: { label: qsTr("Pomodoro"), icon: "timer" },
        dock: { label: qsTr("Dock"), icon: "dock" },
        clock: { label: qsTr("Clock"), icon: "schedule" },
        tray: { label: qsTr("Tray"), icon: "widgets" },
        statusIcons: { label: qsTr("Status Icons"), icon: "signal_cellular_alt" },
        spotify: { label: qsTr("Spotify"), icon: "music_note" },
        github: { label: qsTr("GitHub"), icon: "code" },
        power: { label: qsTr("Power"), icon: "power_settings_new" },
        spacer: { label: qsTr("Spacer"), icon: "space_bar" }
    })

    function barPropTarget(propKey: string): var {
        if (root.scrCfg && root.scrCfg.bar.isOverride(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    function sessionPropTarget(propKey: string): var {
        if (root.scrCfg && root.scrCfg.session.isOverride(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    function sectionTarget(sec: string): var {
        if (root.scrCfg && root.scrCfg.bar.entries[sec].isOverride("values"))
            return root.scrCfg;
        return GlobalConfig;
    }

    function sectionLabel(sec: string): string {
        if (sec === "start")
            return root.isHorizontal ? qsTr("Left") : qsTr("Top");
        if (sec === "end")
            return root.isHorizontal ? qsTr("Right") : qsTr("Bottom");
        return qsTr("Center");
    }

    function labelFor(compId: string): string {
        const meta = root.componentMap[compId];
        if (meta)
            return meta.label;
        const formatted = String(compId || "").replace(/([A-Z])/g, " $1").trim();
        return formatted.length > 0 ? formatted.charAt(0).toUpperCase() + formatted.slice(1) : qsTr("Item");
    }

    function iconFor(compId: string): string {
        const meta = root.componentMap[compId];
        return meta ? meta.icon : "extension";
    }

    function setBarPosition(edge: string): void {
        const target = barPropTarget("position");
        target.bar.position = edge;
        target.save();
    }

    function isStyleActive(styleId: string): bool {
        if (styleId === "classic")
            return !GlobalConfig.appearance.islands;
        return GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === styleId;
    }

    function setBarStyle(styleId: string): void {
        if (styleId === "classic") {
            GlobalConfig.appearance.islands = false;
        } else {
            GlobalConfig.appearance.islands = true;
            GlobalConfig.appearance.islandMode = styleId;
        }
        GlobalConfig.save();
    }

    function togglePersistent(): void {
        const target = barPropTarget("persistent");
        target.bar.persistent = !root.barPersistent;
        target.save();
    }

    function togglePowerHub(): void {
        const target = sessionPropTarget("powerHub");
        target.session.powerHub = !root.powerHubEnabled;
        target.save();
    }

    function toggleEntry(sec: string, idx: int): void {
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || idx < 0 || idx >= list.count)
            return;
        const entry = list.at(idx);
        if (!entry)
            return;
        entry.enabled = !entry.enabled;
        target.save();
    }

    function removeEntry(sec: string, idx: int): void {
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || idx < 0 || idx >= list.count)
            return;
        list.remove(idx);
        target.save();
    }

    function addEntry(compId: string): void {
        const target = sectionTarget(root.selectedSection);
        const list = target.bar.entries[root.selectedSection];
        if (!list)
            return;
        list.insert({ id: compId, enabled: true });
        target.save();
    }

    function moveEntryAcross(fromSec: string, fromIdx: int, toSec: string, toIdx: int): void {
        const srcTarget = sectionTarget(fromSec);
        const dstTarget = sectionTarget(toSec);
        const srcList = srcTarget.bar.entries[fromSec];
        const dstList = dstTarget.bar.entries[toSec];
        if (!srcList || !dstList || fromIdx < 0 || fromIdx >= srcList.count)
            return;
        const item = srcList.at(fromIdx);
        if (!item)
            return;
        const payload = { id: item.id, enabled: item.enabled };
        srcList.remove(fromIdx);
        if (toIdx >= 0 && toIdx <= dstList.count)
            dstList.insert(payload, toIdx);
        else
            dstList.insert(payload);
        srcTarget.save();
        if (dstTarget !== srcTarget)
            dstTarget.save();
    }

    function moveEntryBack(sec: string, idx: int): void {
        if (idx > 0) {
            const target = sectionTarget(sec);
            const list = target.bar.entries[sec];
            if (!list || idx >= list.count)
                return;
            list.move(idx, idx - 1);
            target.save();
            return;
        }
        if (sec === "center")
            moveEntryAcross("center", 0, "start", -1);
        else if (sec === "end")
            moveEntryAcross("end", 0, "center", -1);
    }

    function moveEntryForward(sec: string, idx: int): void {
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || idx < 0 || idx >= list.count)
            return;
        if (idx < list.count - 1) {
            list.move(idx, idx + 1);
            target.save();
            return;
        }
        if (sec === "start")
            moveEntryAcross("start", idx, "center", 0);
        else if (sec === "center")
            moveEntryAcross("center", idx, "end", 0);
    }

    spacing: root.Tokens.spacing.medium

    // Bar Edge
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        StyledText {
            text: qsTr("Bar Edge")
            font: root.Tokens.font.label.medium
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            Repeater {
                model: root.edgeOptions

                EditChip {
                    required property var modelData

                    text: modelData.label
                    icon: modelData.icon
                    active: root.barPosition === modelData.id
                    onClicked: root.setBarPosition(modelData.id)
                }
            }
        }
    }

    // Bar Style & Quick Toggles
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        StyledText {
            text: qsTr("Bar Style")
            font: root.Tokens.font.label.medium
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            Repeater {
                model: root.styleOptions

                EditChip {
                    required property var modelData

                    text: modelData.label
                    icon: modelData.icon
                    active: root.isStyleActive(modelData.id)
                    onClicked: root.setBarStyle(modelData.id)
                }
            }

            EditChip {
                text: qsTr("Persistent")
                icon: "push_pin"
                active: root.barPersistent
                onClicked: root.togglePersistent()
            }

            EditChip {
                text: qsTr("Power Hub")
                icon: "power_settings_new"
                active: root.powerHubEnabled
                onClicked: root.togglePowerHub()
            }
        }
    }

    // 3-Section Visual Bar Lane Editor
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: qsTr("Bar Sections")
                font: root.Tokens.font.label.medium
                color: Colours.palette.onSurfaceVariant
                elide: Text.ElideRight
            }

            StyledText {
                text: qsTr("Click item to toggle · Arrows reorder across lanes")
                font: root.Tokens.font.label.small
                color: Colours.palette.outline
                elide: Text.ElideRight
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            SectionLane {
                sectionKey: "start"
            }

            SectionLane {
                sectionKey: "center"
            }

            SectionLane {
                sectionKey: "end"
            }
        }
    }

    // Component Add Tray
    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            MaterialIcon {
                text: "add_circle"
                fontStyle: root.Tokens.font.icon.small
                color: Colours.palette.primary
                fill: 1
            }

            StyledText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: qsTr("Add to %1").arg(root.sectionLabel(root.selectedSection))
                font: root.Tokens.font.label.medium
                color: Colours.palette.onSurfaceVariant
                elide: Text.ElideRight
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            Repeater {
                model: root.componentCatalog

                EditChip {
                    required property var modelData

                    compact: true
                    text: modelData.label
                    icon: modelData.icon
                    onClicked: root.addEntry(modelData.id)
                }
            }
        }
    }

    component LaneActionBtn: StyledRect {
        id: actBtn

        required property string iconName
        property bool danger: false
        property bool disabled: false

        signal clicked()

        implicitWidth: 22
        implicitHeight: 22
        radius: root.Tokens.rounding.full
        color: actState.containsMouse && !disabled
            ? (danger ? Qt.alpha(Colours.palette.errorContainer, 0.85) : Qt.alpha(Colours.palette.secondaryContainer, 0.8))
            : "transparent"
        opacity: disabled ? 0.28 : 1.0

        StateLayer {
            id: actState

            radius: actBtn.radius
            disabled: actBtn.disabled
            onClicked: actBtn.clicked()
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: actBtn.iconName
            fontStyle: root.Tokens.font.icon.small
            color: actBtn.danger && actState.containsMouse
                ? Colours.palette.onErrorContainer
                : Colours.palette.onSurfaceVariant
        }
    }

    component SectionLane: StyledRect {
        id: lane

        required property string sectionKey

        readonly property bool isSelected: root.selectedSection === lane.sectionKey
        readonly property var sectionNode: root.viewCfg.bar.entries[lane.sectionKey]
        readonly property var entries: sectionNode ? sectionNode.values : []

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignTop
        implicitHeight: Math.max(96, Math.round(laneCol.implicitHeight + root.Tokens.padding.medium * 2))
        radius: root.Tokens.rounding.large
        color: lane.isSelected
            ? Qt.alpha(Colours.palette.primaryContainer, 0.22)
            : Colours.tPalette.surfaceContainerLow
        border.width: lane.isSelected ? 2 : 1
        border.color: lane.isSelected ? Colours.palette.primary : Colours.palette.outlineVariant
        clip: true

        Behavior on border.color {
            CAnim {}
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.selectedSection = lane.sectionKey
        }

        ColumnLayout {
            id: laneCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.Tokens.padding.medium
            spacing: root.Tokens.spacing.extraSmall

            // Lane Header
            RowLayout {
                Layout.fillWidth: true
                spacing: root.Tokens.spacing.extraSmall

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.sectionLabel(lane.sectionKey)
                    font: root.Tokens.font.label.medium
                    color: lane.isSelected ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                    elide: Text.ElideRight
                }

                StyledRect {
                    implicitWidth: Math.max(20, Math.round(countText.implicitWidth + root.Tokens.padding.small * 2))
                    implicitHeight: 18
                    radius: root.Tokens.rounding.full
                    color: lane.isSelected ? Colours.palette.primary : Colours.tPalette.surfaceContainerHighest

                    StyledText {
                        id: countText

                        anchors.centerIn: parent
                        text: String(lane.entries.length)
                        font: root.Tokens.font.label.small
                        color: lane.isSelected ? Colours.palette.onPrimary : Colours.palette.onSurfaceVariant
                    }
                }
            }

            // Lane Entries
            Repeater {
                model: lane.entries

                StyledRect {
                    id: entryCard

                    required property var modelData
                    required property int index

                    readonly property bool entryEnabled: entryCard.modelData?.enabled ?? true
                    readonly property bool canMoveBack: !(lane.sectionKey === "start" && entryCard.index === 0)
                    readonly property bool canMoveForward: !(lane.sectionKey === "end" && entryCard.index === lane.entries.length - 1)

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    implicitHeight: Math.max(30, Math.round(entryRow.implicitHeight + root.Tokens.padding.extraSmall * 2))
                    radius: root.Tokens.rounding.medium
                    color: entryCard.entryEnabled
                        ? Colours.tPalette.surfaceContainerHigh
                        : Qt.alpha(Colours.tPalette.surfaceContainer, 0.55)
                    border.width: 1
                    border.color: entryCard.entryEnabled
                        ? Qt.alpha(Colours.palette.outlineVariant, 0.55)
                        : Qt.alpha(Colours.palette.outlineVariant, 0.22)

                    RowLayout {
                        id: entryRow

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: root.Tokens.padding.small
                        anchors.rightMargin: root.Tokens.padding.extraSmall
                        spacing: 2

                        Item {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: Math.max(22, Math.round(toggleRow.implicitHeight + 2))

                            StateLayer {
                                radius: root.Tokens.rounding.small
                                onClicked: {
                                    root.selectedSection = lane.sectionKey;
                                    root.toggleEntry(lane.sectionKey, entryCard.index);
                                }
                            }

                            RowLayout {
                                id: toggleRow

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: root.Tokens.spacing.extraSmall

                                MaterialIcon {
                                    text: root.iconFor(entryCard.modelData.id)
                                    fontStyle: root.Tokens.font.icon.small
                                    color: entryCard.entryEnabled ? Colours.palette.primary : Colours.palette.outline
                                    opacity: entryCard.entryEnabled ? 1.0 : 0.55
                                    fill: entryCard.entryEnabled ? 1 : 0
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: root.labelFor(entryCard.modelData.id)
                                    font: root.Tokens.font.label.medium
                                    color: entryCard.entryEnabled ? Colours.palette.onSurface : Colours.palette.outline
                                    opacity: entryCard.entryEnabled ? 1.0 : 0.6
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        LaneActionBtn {
                            iconName: root.isHorizontal ? "chevron_left" : "arrow_upward"
                            disabled: !entryCard.canMoveBack
                            onClicked: {
                                root.selectedSection = lane.sectionKey;
                                root.moveEntryBack(lane.sectionKey, entryCard.index);
                            }
                        }

                        LaneActionBtn {
                            iconName: root.isHorizontal ? "chevron_right" : "arrow_downward"
                            disabled: !entryCard.canMoveForward
                            onClicked: {
                                root.selectedSection = lane.sectionKey;
                                root.moveEntryForward(lane.sectionKey, entryCard.index);
                            }
                        }

                        LaneActionBtn {
                            iconName: "close"
                            danger: true
                            onClicked: {
                                root.selectedSection = lane.sectionKey;
                                root.removeEntry(lane.sectionKey, entryCard.index);
                            }
                        }
                    }
                }
            }

            // Empty Placeholder
            StyledText {
                visible: lane.entries.length === 0
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: root.Tokens.spacing.small
                Layout.bottomMargin: root.Tokens.spacing.small
                text: qsTr("Empty")
                font: root.Tokens.font.label.small
                color: Colours.palette.outline
            }
        }
    }
}
