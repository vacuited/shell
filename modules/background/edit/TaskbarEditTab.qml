pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls

ColumnLayout {
    id: root

    property string screenName: ""
    property string selectedSection: "center"
    property int selectedIndex: -1
    property bool addPaletteOpen: true

    readonly property string resolvedScreen: root.screenName !== "" ? root.screenName : (Config.screen || "")
    readonly property var scrCfg: resolvedScreen !== "" ? GlobalConfig.forScreen(resolvedScreen) : null
    readonly property var viewCfg: scrCfg ?? GlobalConfig

    readonly property string barPosition: root.viewCfg.bar.position
    readonly property bool isHorizontal: barPosition === "top" || barPosition === "bottom"
    readonly property bool barPersistent: root.viewCfg.bar.persistent
    readonly property bool powerHubEnabled: root.viewCfg.session.powerHub ?? true

    readonly property string activeStyleKey: {
        if (!GlobalConfig.appearance.islands)
            return "classic";
        return String(GlobalConfig.appearance.islandMode || "unified");
    }

    readonly property var startEntries: root.viewCfg.bar.entries.start.values
    readonly property var centerEntries: root.viewCfg.bar.entries.center.values
    readonly property var endEntries: root.viewCfg.bar.entries.end.values

    readonly property var activeSectionEntries: {
        if (root.selectedSection === "start")
            return root.startEntries;
        if (root.selectedSection === "end")
            return root.endEntries;
        return root.centerEntries;
    }

    readonly property var selectedEntry: {
        const list = root.activeSectionEntries;
        if (!list || root.selectedIndex < 0 || root.selectedIndex >= list.length)
            return null;
        return list[root.selectedIndex];
    }

    readonly property bool selectedCanMoveBack: root.selectedEntry !== null
        && !(root.selectedSection === "start" && root.selectedIndex === 0)
    readonly property bool selectedCanMoveForward: root.selectedEntry !== null
        && !(root.selectedSection === "end" && root.selectedIndex >= root.endEntries.length - 1)

    readonly property var edgeOptions: [
        { key: "top", label: qsTr("Top"), icon: "border_top" },
        { key: "bottom", label: qsTr("Bottom"), icon: "border_bottom" },
        { key: "left", label: qsTr("Left"), icon: "border_left" },
        { key: "right", label: qsTr("Right"), icon: "border_right" }
    ]

    readonly property var styleOptions: [
        { key: "classic", label: qsTr("Classic"), icon: "web_asset" },
        { key: "unified", label: qsTr("Unified"), icon: "crop_16_9" },
        { key: "sections", label: qsTr("Sections"), icon: "view_column" },
        { key: "widgets", label: qsTr("Widgets"), icon: "grid_view" }
    ]

    readonly property var sectionChoices: [
        { key: "start", label: root.sectionLabel("start") },
        { key: "center", label: root.sectionLabel("center") },
        { key: "end", label: root.sectionLabel("end") }
    ]

    readonly property var componentCatalog: [
        { id: "logo", label: qsTr("Logo"), icon: "auto_awesome" },
        { id: "workspaces", label: qsTr("Workspaces"), icon: "workspaces" },
        { id: "activeWindow", label: qsTr("Active Window"), icon: "web_asset" },
        { id: "notch", label: qsTr("Notch"), icon: "graphic_eq" },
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
        notch: { label: qsTr("Notch"), icon: "graphic_eq" },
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

    Component.onCompleted: ensureValidSelection()

    function ensureValidSelection(): void {
        if (root.selectedEntry !== null)
            return;
        const order = ["start", "center", "end"];
        for (let i = 0; i < order.length; i++) {
            const sec = order[i];
            const vals = root.viewCfg.bar.entries[sec].values;
            if (vals && vals.length > 0) {
                root.selectedSection = sec;
                root.selectedIndex = 0;
                return;
            }
        }
        root.selectedIndex = -1;
    }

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
            return root.isHorizontal ? qsTr("Start") : qsTr("Top");
        if (sec === "end")
            return root.isHorizontal ? qsTr("End") : qsTr("Bottom");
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
        return meta ? meta.icon : "widgets";
    }

    function selectItem(sec: string, idx: int): void {
        root.selectedSection = sec;
        root.selectedIndex = idx;
    }

    function setBarPosition(edge: string): void {
        const target = barPropTarget("position");
        target.bar.position = edge;
        target.save();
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

    function setPersistent(nextVal: bool): void {
        const target = barPropTarget("persistent");
        target.bar.persistent = nextVal;
        target.save();
    }

    function setPowerHub(nextVal: bool): void {
        const target = sessionPropTarget("powerHub");
        target.session.powerHub = nextVal;
        target.save();
    }

    function setEntryEnabled(sec: string, idx: int, nextVal: bool): void {
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || idx < 0 || idx >= list.count)
            return;
        const entry = list.at(idx);
        if (!entry)
            return;
        entry.enabled = nextVal;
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
        if (root.selectedSection === sec) {
            if (list.count === 0)
                root.selectedIndex = -1;
            else
                root.selectedIndex = Math.min(idx, list.count - 1);
        }
    }

    function addEntry(compId: string): void {
        const sec = root.selectedSection;
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list)
            return;
        list.insert({ id: compId, enabled: true });
        target.save();
        root.selectedIndex = list.count - 1;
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
        let insertedIdx = dstList.count;
        if (toIdx >= 0 && toIdx <= dstList.count) {
            dstList.insert(payload, toIdx);
            insertedIdx = toIdx;
        } else {
            dstList.insert(payload);
        }
        srcTarget.save();
        if (dstTarget !== srcTarget)
            dstTarget.save();
        root.selectedSection = toSec;
        root.selectedIndex = insertedIdx;
    }

    function moveEntryBack(sec: string, idx: int): void {
        if (idx > 0) {
            const target = sectionTarget(sec);
            const list = target.bar.entries[sec];
            if (!list || idx >= list.count)
                return;
            list.move(idx, idx - 1);
            target.save();
            root.selectedSection = sec;
            root.selectedIndex = idx - 1;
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
            root.selectedSection = sec;
            root.selectedIndex = idx + 1;
            return;
        }
        if (sec === "start")
            moveEntryAcross("start", idx, "center", 0);
        else if (sec === "center")
            moveEntryAcross("center", idx, "end", 0);
    }

    spacing: root.Tokens.spacing.medium

    // 1. Interactive Miniature Taskbar Preview + Live Item Controls
    StudioCard {
        title: qsTr("Interactive Taskbar Preview")
        subtitle: qsTr("Tap any pill to reorder, move across sections, toggle, or remove")
        icon: "dock_to_bottom"

        // Miniature Taskbar Shell
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: Math.max(88, Math.round(previewZonesRow.implicitHeight + root.Tokens.padding.small * 2 + 2))
            radius: root.Tokens.rounding.large + 2
            color: Qt.alpha(Colours.palette.surfaceContainerLowest, Colours.mode === ColoursImpl.Light ? 0.9 : 0.72)
            border.width: 1
            border.color: Qt.alpha(Colours.palette.outlineVariant, 0.36)

            RowLayout {
                id: previewZonesRow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.Tokens.padding.small
                spacing: root.Tokens.spacing.small

                PreviewZone {
                    sectionKey: "start"
                    entries: root.startEntries
                }

                PreviewZone {
                    sectionKey: "center"
                    entries: root.centerEntries
                }

                PreviewZone {
                    sectionKey: "end"
                    entries: root.endEntries
                }
            }
        }

        // Selected Item Inspector Bar
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: Math.max(46, Math.round(inspectorRow.implicitHeight + root.Tokens.padding.small * 2))
            radius: root.Tokens.rounding.large
            color: root.selectedEntry !== null
                ? Qt.alpha(Colours.palette.primaryContainer, Colours.mode === ColoursImpl.Light ? 0.45 : 0.28)
                : Qt.alpha(Colours.palette.surfaceContainerHighest, 0.35)
            border.width: 1
            border.color: root.selectedEntry !== null
                ? Qt.alpha(Colours.palette.primary, 0.42)
                : Qt.alpha(Colours.palette.outlineVariant, 0.24)

            RowLayout {
                id: inspectorRow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: root.Tokens.padding.medium
                anchors.rightMargin: root.Tokens.padding.small + 2
                spacing: root.Tokens.spacing.small

                StyledRect {
                    visible: root.selectedEntry !== null
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    Layout.alignment: Qt.AlignVCenter
                    radius: root.Tokens.rounding.medium
                    color: Colours.palette.primaryContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: root.selectedEntry ? root.iconFor(root.selectedEntry.id) : "widgets"
                        fill: 1
                        fontStyle: root.Tokens.font.icon.small
                        color: Colours.palette.onPrimaryContainer
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.selectedEntry
                            ? root.labelFor(root.selectedEntry.id)
                            : qsTr("No component selected")
                        color: Colours.palette.onSurface
                        font: root.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.selectedEntry
                            ? qsTr("In %1 · %2")
                                .arg(root.sectionLabel(root.selectedSection))
                                .arg((root.selectedEntry.enabled ?? true) ? qsTr("Visible") : qsTr("Hidden"))
                            : qsTr("Tap a pill above or add one below")
                        color: Colours.palette.onSurfaceVariant
                        font: root.Tokens.font.label.small
                        elide: Text.ElideRight
                    }
                }

                // Move Left / Right ButtonRow
                ButtonRow {
                    visible: root.selectedEntry !== null
                    Layout.fillWidth: false
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 4

                    IconButton {
                        icon: root.isHorizontal ? "chevron_left" : "arrow_upward"
                        type: IconButton.Tonal
                        isRound: true
                        shapeMorph: true
                        disabled: !root.selectedCanMoveBack
                        padding: root.Tokens.padding.extraSmall + 2
                        font: root.Tokens.font.icon.small
                        onClicked: root.moveEntryBack(root.selectedSection, root.selectedIndex)
                    }

                    IconButton {
                        icon: root.isHorizontal ? "chevron_right" : "arrow_downward"
                        type: IconButton.Tonal
                        isRound: true
                        shapeMorph: true
                        disabled: !root.selectedCanMoveForward
                        padding: root.Tokens.padding.extraSmall + 2
                        font: root.Tokens.font.icon.small
                        onClicked: root.moveEntryForward(root.selectedSection, root.selectedIndex)
                    }
                }

                // Live Visibility Switch
                StyledSwitch {
                    visible: root.selectedEntry !== null
                    Layout.fillWidth: false
                    Layout.alignment: Qt.AlignVCenter
                    checked: root.selectedEntry ? (root.selectedEntry.enabled ?? true) : false
                    cLayer: 2
                    onToggled: root.setEntryEnabled(root.selectedSection, root.selectedIndex, checked)
                }

                // Remove Button
                IconButton {
                    visible: root.selectedEntry !== null
                    Layout.fillWidth: false
                    Layout.alignment: Qt.AlignVCenter
                    icon: "delete"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    padding: root.Tokens.padding.extraSmall + 2
                    font: root.Tokens.font.icon.small
                    inactiveColour: Colours.palette.errorContainer
                    inactiveOnColour: Colours.palette.onErrorContainer
                    onClicked: root.removeEntry(root.selectedSection, root.selectedIndex)
                }
            }
        }
    }

    // 2. Collapsible + Add Component Palette
    StudioCard {
        title: qsTr("Add Component")
        subtitle: qsTr("Inserts directly into %1").arg(root.sectionLabel(root.selectedSection))
        icon: "add_circle"

        headerAccessory: [
            StyledRect {
                Layout.preferredWidth: Math.round(secRow.implicitWidth + 8)
                Layout.preferredHeight: 28
                radius: root.Tokens.rounding.full
                color: Qt.alpha(Colours.palette.surfaceContainerHighest, 0.65)

                Row {
                    id: secRow

                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: root.sectionChoices

                        delegate: StyledRect {
                            id: secPill

                            required property var modelData
                            readonly property bool active: root.selectedSection === secPill.modelData.key

                            width: Math.round(secLbl.implicitWidth + 14)
                            height: 22
                            radius: root.Tokens.rounding.full
                            color: secPill.active ? Colours.palette.primaryContainer : "transparent"

                            StateLayer {
                                radius: secPill.radius
                                color: secPill.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                                onClicked: {
                                    root.selectedSection = secPill.modelData.key;
                                    const vals = root.viewCfg.bar.entries[secPill.modelData.key].values;
                                    root.selectedIndex = (vals && vals.length > 0) ? 0 : -1;
                                }
                            }

                            StyledText {
                                id: secLbl

                                anchors.centerIn: parent
                                text: secPill.modelData.label
                                color: secPill.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant
                                font: root.Tokens.font.label.builders.small.weight(secPill.active ? Font.DemiBold : Font.Medium).build()
                            }
                        }
                    }
                }
            },

            IconButton {
                icon: root.addPaletteOpen ? "expand_less" : "expand_more"
                type: IconButton.Tonal
                isRound: true
                padding: root.Tokens.padding.extraSmall + 1
                font: root.Tokens.font.icon.small
                onClicked: root.addPaletteOpen = !root.addPaletteOpen
            }
        ]

        Flow {
            visible: root.addPaletteOpen
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall + 2

            Repeater {
                model: root.componentCatalog

                delegate: StyledRect {
                    id: addPill

                    required property var modelData

                    implicitWidth: Math.round(addRow.implicitWidth + root.Tokens.padding.medium * 2 - 4)
                    implicitHeight: 32
                    radius: root.Tokens.rounding.full
                    color: addState.containsMouse
                        ? Qt.alpha(Colours.palette.secondaryContainer, 0.9)
                        : Qt.alpha(Colours.palette.surfaceContainerHighest, Colours.mode === ColoursImpl.Light ? 0.65 : 0.44)
                    border.width: 1
                    border.color: addState.containsMouse
                        ? Qt.alpha(Colours.palette.primary, 0.45)
                        : Qt.alpha(Colours.palette.outlineVariant, 0.28)
                    scale: addState.pressed ? 0.96 : 1.0

                    Behavior on scale {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    StateLayer {
                        id: addState

                        radius: addPill.radius
                        color: Colours.palette.onSecondaryContainer
                        onClicked: root.addEntry(addPill.modelData.id)
                    }

                    RowLayout {
                        id: addRow

                        anchors.centerIn: parent
                        spacing: root.Tokens.spacing.extraSmall + 1

                        MaterialIcon {
                            text: addPill.modelData.icon
                            fontStyle: root.Tokens.font.icon.small
                            color: Colours.palette.primary
                            Layout.alignment: Qt.AlignVCenter
                        }

                        StyledText {
                            text: addPill.modelData.label
                            color: Colours.palette.onSurface
                            font: root.Tokens.font.label.builders.small.weight(Font.Medium).build()
                            Layout.alignment: Qt.AlignVCenter
                        }

                        MaterialIcon {
                            text: "add"
                            fontStyle: root.Tokens.font.icon.small
                            color: Colours.palette.onSurfaceVariant
                            opacity: 0.7
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }
            }
        }
    }

    // 3. Bar Edge, Style & Behavior
    StudioCard {
        title: qsTr("Edge, Style & Behavior")
        icon: "tune"
        contentSpacing: root.Tokens.spacing.small + 2

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            StyledText {
                text: qsTr("Bar Edge")
                color: Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.small
            }

            StudioSegmentedRow {
                options: root.edgeOptions
                currentKey: root.barPosition
                onSelected: key => root.setBarPosition(key)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            StyledText {
                text: qsTr("Bar Style")
                color: Colours.palette.onSurfaceVariant
                font: root.Tokens.font.label.small
            }

            StudioSegmentedRow {
                options: root.styleOptions
                currentKey: root.activeStyleKey
                onSelected: key => root.setBarStyle(key)
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: root.Tokens.spacing.small
            rowSpacing: root.Tokens.spacing.small

            StudioSwitchTile {
                compact: true
                icon: "push_pin"
                label: qsTr("Persistent")
                sublabel: qsTr("Keep bar pinned visible")
                checked: root.barPersistent
                onToggled: nextVal => root.setPersistent(nextVal)
            }

            StudioSwitchTile {
                compact: true
                icon: "power_settings_new"
                label: qsTr("Power Hub")
                sublabel: qsTr("Radial power menu")
                checked: root.powerHubEnabled
                onToggled: nextVal => root.setPowerHub(nextVal)
            }
        }
    }

    component PreviewZone: StyledRect {
        id: zone

        required property string sectionKey
        required property var entries

        readonly property bool isSelectedZone: root.selectedSection === zone.sectionKey

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        implicitHeight: Math.max(72, Math.round(zoneCol.implicitHeight + root.Tokens.padding.small * 2))
        radius: root.Tokens.rounding.large
        color: zone.isSelectedZone
            ? Qt.alpha(Colours.palette.primaryContainer, Colours.mode === ColoursImpl.Light ? 0.30 : 0.18)
            : Qt.alpha(Colours.palette.surfaceContainer, 0.55)
        border.width: zone.isSelectedZone ? 1 : 1
        border.color: zone.isSelectedZone
            ? Qt.alpha(Colours.palette.primary, 0.62)
            : Qt.alpha(Colours.palette.outlineVariant, 0.25)
        clip: true

        Behavior on border.color {
            CAnim {}
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.selectedSection = zone.sectionKey;
                if (zone.entries.length > 0)
                    root.selectedIndex = Math.min(Math.max(0, root.selectedIndex), zone.entries.length - 1);
                else
                    root.selectedIndex = -1;
            }
        }

        ColumnLayout {
            id: zoneCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.Tokens.padding.small
            spacing: root.Tokens.spacing.extraSmall + 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.sectionLabel(zone.sectionKey)
                    color: zone.isSelectedZone ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                    elide: Text.ElideRight
                }

                StyledRect {
                    implicitWidth: Math.max(20, Math.round(zCount.implicitWidth + 10))
                    implicitHeight: 18
                    radius: root.Tokens.rounding.full
                    color: zone.isSelectedZone
                        ? Colours.palette.primary
                        : Qt.alpha(Colours.palette.surfaceContainerHighest, 0.92)

                    StyledText {
                        id: zCount

                        anchors.centerIn: parent
                        text: String(zone.entries.length)
                        color: zone.isSelectedZone ? Colours.palette.onPrimary : Colours.palette.onSurfaceVariant
                        font: root.Tokens.font.label.small
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: zone.entries

                    delegate: StyledRect {
                        id: barPill

                        required property var modelData
                        required property int index

                        readonly property bool entryEnabled: barPill.modelData?.enabled ?? true
                        readonly property bool isSelected: root.selectedSection === zone.sectionKey && root.selectedIndex === barPill.index

                        implicitWidth: Math.min(zoneCol.width, Math.round(pillRow.implicitWidth + 16))
                        implicitHeight: 28
                        radius: root.Tokens.rounding.full
                        color: barPill.isSelected
                            ? Colours.palette.primaryContainer
                            : (barPill.entryEnabled
                                ? Qt.alpha(Colours.palette.surfaceContainerHighest, Colours.mode === ColoursImpl.Light ? 0.85 : 0.65)
                                : Qt.alpha(Colours.palette.surfaceContainer, 0.42))
                        border.width: barPill.isSelected ? 1 : 1
                        border.color: barPill.isSelected
                            ? Colours.palette.primary
                            : Qt.alpha(Colours.palette.outlineVariant, barPill.entryEnabled ? 0.35 : 0.16)
                        opacity: barPill.entryEnabled ? 1.0 : 0.52
                        scale: pillMouse.pressed ? 0.95 : 1.0
                        clip: true

                        Behavior on scale {
                            Anim {
                                type: Anim.FastSpatial
                            }
                        }

                        MouseArea {
                            id: pillMouse

                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            onClicked: mouse => {
                                root.selectItem(zone.sectionKey, barPill.index);
                                if (mouse.button === Qt.RightButton)
                                    root.toggleEntry(zone.sectionKey, barPill.index);
                            }
                            onDoubleClicked: root.toggleEntry(zone.sectionKey, barPill.index)
                        }

                        RowLayout {
                            id: pillRow

                            anchors.centerIn: parent
                            spacing: 4

                            MaterialIcon {
                                text: root.iconFor(barPill.modelData.id)
                                fill: barPill.entryEnabled ? 1 : 0
                                fontStyle: root.Tokens.font.icon.small
                                color: barPill.isSelected
                                    ? Colours.palette.onPrimaryContainer
                                    : (barPill.entryEnabled ? Colours.palette.primary : Colours.palette.outline)
                                Layout.alignment: Qt.AlignVCenter
                            }

                            StyledText {
                                Layout.maximumWidth: Math.max(40, zoneCol.width - 42)
                                text: root.labelFor(barPill.modelData.id)
                                color: barPill.isSelected
                                    ? Colours.palette.onPrimaryContainer
                                    : (barPill.entryEnabled ? Colours.palette.onSurface : Colours.palette.outline)
                                font: root.Tokens.font.label.builders.small.weight(barPill.isSelected ? Font.DemiBold : Font.Medium).build()
                                elide: Text.ElideRight
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }
                    }
                }
            }

            StyledText {
                visible: zone.entries.length === 0
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                text: qsTr("Empty")
                color: Colours.palette.outline
                font: root.Tokens.font.label.small
            }
        }
    }
}
