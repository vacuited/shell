pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    property Item hostOverlay: null
    property var viewCfg: GlobalConfig
    property string barPosition: "top"
    property bool isHorizontal: true
    property var barStripRect: ({ x: 0, y: 0, width: 0, height: 0 })
    property bool effectiveTransparency: false
    property bool shadowEnabled: true
    property bool open: false
    property string selectedSection: ""
    property int selectedIndex: -1
    property string selectedCompId: ""
    property real anchorX: 0
    property real anchorY: 0
    property real anchorW: 0
    property real anchorH: 0
    property bool canMovePrev: false
    property bool canMoveNext: false
    property var statusIconLabels: ({})

    readonly property int cardW: 276
    readonly property int cardH: Math.round(inspectorCol.implicitHeight + root.Tokens.padding.medium * 2)
    readonly property int gap: 10
    readonly property string activeZone: root.selectedSection === "autoNotch" ? "center" : root.selectedSection
    readonly property real safeShadowOpacity: root.effectiveTransparency
        ? Math.min(0.18, Math.max(0.08, root.Tokens.transparency.base - 0.12))
        : 0.34
    readonly property real surfaceAlpha: root.effectiveTransparency
        ? Math.max(0.92, root.Tokens.transparency.base)
        : 1.0

    readonly property var zoneOptions: root.isHorizontal
        ? [
            { key: "start", label: qsTr("Left"), icon: "align_horizontal_left" },
            { key: "center", label: qsTr("Center"), icon: "align_horizontal_center" },
            { key: "end", label: qsTr("Right"), icon: "align_horizontal_right" }
        ]
        : [
            { key: "start", label: qsTr("Top"), icon: "align_vertical_top" },
            { key: "center", label: qsTr("Center"), icon: "align_vertical_center" },
            { key: "end", label: qsTr("Bottom"), icon: "align_vertical_bottom" }
        ]

    function labelFor(compId: string): string {
        if (root.hostOverlay && typeof root.hostOverlay.labelFor === "function")
            return root.hostOverlay.labelFor(compId);
        return String(compId || "");
    }

    function iconFor(compId: string): string {
        if (root.hostOverlay && typeof root.hostOverlay.iconFor === "function")
            return root.hostOverlay.iconFor(compId);
        return "widgets";
    }

    function safeMaxX(): real {
        const pw = root.parent ? root.parent.width : 1920;
        return Math.max(12, pw - root.cardW - 12);
    }

    function safeMaxY(): real {
        const ph = root.parent ? root.parent.height : 1080;
        return Math.max(12, ph - root.cardH - 12);
    }

    readonly property real targetX: {
        if (root.isHorizontal)
            return Math.round(Math.max(12, Math.min(root.safeMaxX(), root.anchorX + root.anchorW * 0.5 - root.cardW * 0.5)));
        if (root.barPosition === "left")
            return Math.round(Math.min(root.safeMaxX(), root.barStripRect.x + root.barStripRect.width + root.gap));
        return Math.round(Math.max(12, root.barStripRect.x - root.cardW - root.gap));
    }

    readonly property real targetY: {
        if (!root.isHorizontal)
            return Math.round(Math.max(12, Math.min(root.safeMaxY(), root.anchorY + root.anchorH * 0.5 - root.cardH * 0.5)));
        if (root.barPosition === "top")
            return Math.round(Math.min(root.safeMaxY(), root.barStripRect.y + root.barStripRect.height + root.gap));
        return Math.round(Math.max(12, root.barStripRect.y - root.cardH - root.gap));
    }

    onOpenChanged: {
        if (root.open) {
            inspectorAnim.positioned = false;
            inspectorAnim.reveal = 1;
            inspectorAnim.opacityReveal = 1;
            positionArmTimer.restart();
        } else {
            positionArmTimer.stop();
            inspectorAnim.positioned = false;
            inspectorAnim.reveal = 0;
            inspectorAnim.opacityReveal = 0;
        }
    }

    Item {
        id: inspectorAnim

        property bool positioned: false
        property real reveal: root.open ? 1 : 0
        property real opacityReveal: root.open ? 1 : 0

        Behavior on reveal {
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on opacityReveal {
            Anim {
                type: Anim.FastEffects
            }
        }

        Timer {
            id: positionArmTimer

            interval: 32
            repeat: false
            onTriggered: {
                if (root.open)
                    inspectorAnim.positioned = true;
            }
        }
    }

    visible: root.open || inspectorAnim.opacityReveal > 0.005
    opacity: Math.max(0, Math.min(1, inspectorAnim.opacityReveal))
    scale: 0.95 + 0.05 * inspectorAnim.reveal
    x: targetX
    y: targetY
    width: cardW
    height: cardH

    Behavior on x {
        enabled: inspectorAnim.positioned && root.open
        Anim {
            type: Anim.FastSpatial
        }
    }

    Behavior on y {
        enabled: inspectorAnim.positioned && root.open
        Anim {
            type: Anim.FastSpatial
        }
    }

    transformOrigin: {
        if (root.barPosition === "top")
            return Item.Top;
        if (root.barPosition === "bottom")
            return Item.Bottom;
        if (root.barPosition === "left")
            return Item.Left;
        return Item.Right;
    }

    transform: Translate {
        x: {
            if (root.barPosition === "left")
                return -(1 - inspectorAnim.reveal) * 8;
            if (root.barPosition === "right")
                return (1 - inspectorAnim.reveal) * 8;
            return 0;
        }
        y: {
            if (root.barPosition === "top")
                return -(1 - inspectorAnim.reveal) * 8;
            if (root.barPosition === "bottom")
                return (1 - inspectorAnim.reveal) * 8;
            return 0;
        }
    }

    // Hyprland-safe soft drop shadow (strictly below ignore_alpha threshold to prevent blur smudge)
    Item {
        anchors.fill: parent
        anchors.margins: -16
        layer.enabled: root.shadowEnabled && root.visible && root.safeShadowOpacity > 0.01
        layer.effect: MultiEffect {
            shadowEnabled: true
            autoPaddingEnabled: false
            blurMax: 16
            shadowBlur: 0.7
            shadowVerticalOffset: 4
            shadowOpacity: root.safeShadowOpacity
            shadowColor: "black"
        }

        StyledRect {
            anchors.fill: parent
            anchors.margins: 16
            radius: root.Tokens.rounding.extraLarge
            color: Qt.alpha(Colours.palette.surface, root.surfaceAlpha)
        }
    }

    StyledRect {
        anchors.fill: parent
        radius: root.Tokens.rounding.extraLarge
        color: Qt.alpha(Colours.palette.surface, root.surfaceAlpha)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
        }

        ColumnLayout {
            id: inspectorCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.Tokens.padding.medium
            spacing: root.Tokens.spacing.small

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: root.Tokens.spacing.small

                StyledRect {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: root.Tokens.rounding.medium
                    color: Colours.palette.primaryContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: root.iconFor(root.selectedCompId)
                        fill: 1
                        fontStyle: root.Tokens.font.icon.small
                        color: Colours.palette.onPrimaryContainer
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.labelFor(root.selectedCompId)
                    color: Colours.palette.onSurface
                    font: root.Tokens.font.label.builders.large.weight(Font.DemiBold).build()
                    elide: Text.ElideRight
                }

                IconButton {
                    icon: "close"
                    type: IconButton.Tonal
                    isRound: true
                    shapeMorph: true
                    padding: root.Tokens.padding.extraSmall + 1
                    font: root.Tokens.font.icon.small
                    onClicked: root.hostOverlay?.closeInspector?.()
                }
            }

            // Quick Zone Move + Nudge Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: root.Tokens.rounding.full
                    color: Colours.tPalette.surfaceContainerLow

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 2

                        Repeater {
                            model: root.zoneOptions

                            delegate: StyledRect {
                                id: zoneBtn

                                required property var modelData
                                readonly property bool active: root.activeZone === modelData.key

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: 1
                                Layout.minimumWidth: 0
                                radius: root.Tokens.rounding.full
                                color: zoneBtn.active
                                    ? Colours.palette.primaryContainer
                                    : (zoneMouse.containsMouse ? Colours.tPalette.surfaceContainerHigh : "transparent")

                                StyledText {
                                    anchors.centerIn: parent
                                    text: zoneBtn.modelData.label
                                    color: zoneBtn.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant
                                    font: root.Tokens.font.label.builders.small.weight(zoneBtn.active ? Font.DemiBold : Font.Medium).build()
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: zoneMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.hostOverlay?.moveSelectedToSection?.(zoneBtn.modelData.key)
                                }
                            }
                        }
                    }
                }

                IconButton {
                    icon: root.isHorizontal ? "chevron_left" : "arrow_upward"
                    type: IconButton.Tonal
                    isRound: true
                    padding: root.Tokens.padding.extraSmall + 1
                    font: root.Tokens.font.icon.small
                    disabled: !root.canMovePrev
                    onClicked: root.hostOverlay?.nudgeSelected?.(-1)
                }

                IconButton {
                    icon: root.isHorizontal ? "chevron_right" : "arrow_downward"
                    type: IconButton.Tonal
                    isRound: true
                    padding: root.Tokens.padding.extraSmall + 1
                    font: root.Tokens.font.icon.small
                    disabled: !root.canMoveNext
                    onClicked: root.hostOverlay?.nudgeSelected?.(1)
                }
            }

            // Per-module inline controls
            ColumnLayout {
                visible: root.selectedCompId === "clock"
                Layout.fillWidth: true
                spacing: 4

                MiniSwitch {
                    label: qsTr("Date")
                    checked: Boolean(root.viewCfg.bar.clock.showDate)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("clock", "showDate", v)
                }
                MiniSwitch {
                    label: qsTr("Seconds")
                    checked: Boolean(root.viewCfg.bar.clock.showSeconds)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("clock", "showSeconds", v)
                }
                MiniSwitch {
                    label: qsTr("Icon")
                    checked: Boolean(root.viewCfg.bar.clock.showIcon)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("clock", "showIcon", v)
                }
                MiniSwitch {
                    label: qsTr("Background")
                    checked: Boolean(root.viewCfg.bar.clock.background)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("clock", "background", v)
                }
            }

            ColumnLayout {
                visible: root.selectedCompId === "workspaces"
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Shown")
                        color: Colours.palette.onSurface
                        font: root.Tokens.font.label.builders.small.weight(Font.Medium).build()
                    }

                    StyledText {
                        text: String(root.viewCfg.bar.workspaces.shown)
                        color: Colours.palette.primary
                        font: root.Tokens.font.mono.builders.small.weight(Font.DemiBold).build()
                    }

                    IconButton {
                        icon: "remove"
                        type: IconButton.Tonal
                        isRound: true
                        padding: root.Tokens.padding.extraSmall + 1
                        font: root.Tokens.font.icon.small
                        disabled: root.viewCfg.bar.workspaces.shown <= 1
                        onClicked: root.hostOverlay?.setBarSubInt?.("workspaces", "shown", Math.max(1, root.viewCfg.bar.workspaces.shown - 1))
                    }

                    IconButton {
                        icon: "add"
                        type: IconButton.Tonal
                        isRound: true
                        padding: root.Tokens.padding.extraSmall + 1
                        font: root.Tokens.font.icon.small
                        disabled: root.viewCfg.bar.workspaces.shown >= 12
                        onClicked: root.hostOverlay?.setBarSubInt?.("workspaces", "shown", Math.min(12, root.viewCfg.bar.workspaces.shown + 1))
                    }
                }

                MiniSwitch {
                    label: qsTr("Windows")
                    checked: Boolean(root.viewCfg.bar.workspaces.showWindows)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("workspaces", "showWindows", v)
                }
                MiniSwitch {
                    label: qsTr("Occupied BG")
                    checked: Boolean(root.viewCfg.bar.workspaces.occupiedBg)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("workspaces", "occupiedBg", v)
                }
                MiniSwitch {
                    label: qsTr("Active Trail")
                    checked: Boolean(root.viewCfg.bar.workspaces.activeTrail)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("workspaces", "activeTrail", v)
                }
                MiniSwitch {
                    label: qsTr("Per Monitor")
                    checked: Boolean(root.viewCfg.bar.workspaces.perMonitor)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("workspaces", "perMonitor", v)
                }
            }

            ColumnLayout {
                visible: root.selectedCompId === "activeWindow"
                Layout.fillWidth: true
                spacing: 4

                MiniSwitch {
                    label: qsTr("Compact")
                    checked: Boolean(root.viewCfg.bar.activeWindow.compact)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("activeWindow", "compact", v)
                }
                MiniSwitch {
                    label: qsTr("Hover Popout")
                    checked: Boolean(root.viewCfg.bar.activeWindow.showOnHover)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("activeWindow", "showOnHover", v)
                }
            }

            ColumnLayout {
                visible: root.selectedCompId === "tray"
                Layout.fillWidth: true
                spacing: 4

                MiniSwitch {
                    label: qsTr("Compact")
                    checked: Boolean(root.viewCfg.bar.tray.compact)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("tray", "compact", v)
                }
                MiniSwitch {
                    label: qsTr("Recolor")
                    checked: Boolean(root.viewCfg.bar.tray.recolour)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("tray", "recolour", v)
                }
                MiniSwitch {
                    label: qsTr("Background")
                    checked: Boolean(root.viewCfg.bar.tray.background)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("tray", "background", v)
                }
            }

            ColumnLayout {
                visible: root.selectedCompId === "spotify"
                Layout.fillWidth: true
                spacing: 4

                MiniSwitch {
                    label: qsTr("Visualiser")
                    checked: Boolean(root.viewCfg.bar.spotify.showVisualiser)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("spotify", "showVisualiser", v)
                }
                MiniSwitch {
                    label: qsTr("Auto-hide")
                    checked: Boolean(root.viewCfg.bar.spotify.autoHide)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("spotify", "autoHide", v)
                }
                MiniSwitch {
                    label: qsTr("Background")
                    checked: Boolean(root.viewCfg.bar.spotify.background)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("spotify", "background", v)
                }
            }

            ColumnLayout {
                visible: root.selectedCompId === "pomodoro"
                Layout.fillWidth: true
                spacing: 4

                MiniSwitch {
                    label: qsTr("Subject")
                    checked: Boolean(root.viewCfg.bar.pomodoro.showSubject)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("pomodoro", "showSubject", v)
                }
                MiniSwitch {
                    label: qsTr("Auto-hide")
                    checked: Boolean(root.viewCfg.bar.pomodoro.autoHide)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("pomodoro", "autoHide", v)
                }
            }

            ColumnLayout {
                visible: root.selectedCompId === "dock"
                Layout.fillWidth: true
                spacing: 4

                MiniSwitch {
                    label: qsTr("Center")
                    checked: Boolean(root.viewCfg.bar.dock.monitorCenter)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("dock", "monitorCenter", v)
                }
                MiniSwitch {
                    label: qsTr("Recolor")
                    checked: Boolean(root.viewCfg.bar.dock.recolourIcons)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("dock", "recolourIcons", v)
                }
            }

            ColumnLayout {
                visible: root.selectedCompId === "github"
                Layout.fillWidth: true
                spacing: 4

                MiniSwitch {
                    label: qsTr("Recolor")
                    checked: Boolean(root.viewCfg.bar.github.recolourIcons)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("github", "recolourIcons", v)
                }
                MiniSwitch {
                    label: qsTr("Background")
                    checked: Boolean(root.viewCfg.bar.github.background)
                    onToggled: v => root.hostOverlay?.setBarSubBool?.("github", "background", v)
                }
            }

            MiniSwitch {
                visible: root.selectedCompId === "power"
                label: qsTr("Power Hub")
                checked: Boolean(root.viewCfg.session.powerHub ?? true)
                onToggled: v => {
                    if (!root.hostOverlay || typeof root.hostOverlay.sessionTarget !== "function")
                        return;
                    const t = root.hostOverlay.sessionTarget("powerHub");
                    t.session.powerHub = v;
                    t.save();
                }
            }

            ColumnLayout {
                visible: root.selectedCompId === "notch"
                Layout.fillWidth: true
                spacing: 4

                MiniSwitch {
                    label: qsTr("Clock")
                    checked: Boolean(root.viewCfg.notch.showClock ?? false)
                    onToggled: v => {
                        if (!root.hostOverlay || typeof root.hostOverlay.notchTarget !== "function")
                            return;
                        const t = root.hostOverlay.notchTarget("showClock");
                        t.notch.showClock = v;
                        t.save();
                    }
                }
                MiniSwitch {
                    label: qsTr("Music")
                    checked: Boolean(root.viewCfg.notch.showMusic ?? true)
                    onToggled: v => {
                        if (!root.hostOverlay || typeof root.hostOverlay.notchTarget !== "function")
                            return;
                        const t = root.hostOverlay.notchTarget("showMusic");
                        t.notch.showMusic = v;
                        t.save();
                    }
                }
                MiniSwitch {
                    label: qsTr("Pomodoro")
                    checked: Boolean(root.viewCfg.notch.showFocus ?? true)
                    onToggled: v => {
                        if (!root.hostOverlay || typeof root.hostOverlay.notchTarget !== "function")
                            return;
                        const t = root.hostOverlay.notchTarget("showFocus");
                        t.notch.showFocus = v;
                        t.save();
                    }
                }

                IconTextButton {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    icon: "graphic_eq"
                    text: qsTr("Notch Settings")
                    isRound: true
                    shapeMorph: true
                    type: IconTextButton.Tonal
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                    horizontalPadding: root.Tokens.padding.medium
                    verticalPadding: root.Tokens.padding.extraSmall + 2
                    inactiveColour: Colours.palette.secondaryContainer
                    inactiveOnColour: Colours.palette.onSecondaryContainer
                    onClicked: {
                        root.hostOverlay?.closeInspector?.();
                        Visibilities.desktopEditTab = "notch";
                    }
                }
            }

            Flow {
                visible: root.selectedCompId === "statusIcons"
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: root.viewCfg.bar.statusIcons.values

                    delegate: StyledRect {
                        id: siChip

                        required property var modelData
                        readonly property string iconId: String(modelData?.id ?? "")
                        readonly property bool active: Boolean(modelData?.enabled ?? false)

                        width: Math.round(siLbl.implicitWidth + 18)
                        height: 26
                        radius: root.Tokens.rounding.full
                        color: siChip.active ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHigh

                        StyledText {
                            id: siLbl

                            anchors.centerIn: parent
                            text: root.statusIconLabels[siChip.iconId] ?? siChip.iconId
                            color: siChip.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurfaceVariant
                            font: root.Tokens.font.label.builders.small.weight(siChip.active ? Font.DemiBold : Font.Medium).build()
                        }

                        StateLayer {
                            radius: siChip.radius
                            onClicked: root.hostOverlay?.toggleStatusIcon?.(siChip.iconId)
                        }
                    }
                }
            }

            // Footer Remove Button
            IconTextButton {
                Layout.fillWidth: true
                Layout.topMargin: 2
                icon: "delete"
                text: qsTr("Remove")
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                horizontalPadding: root.Tokens.padding.medium
                verticalPadding: root.Tokens.padding.extraSmall + 3
                inactiveColour: Colours.palette.errorContainer
                inactiveOnColour: Colours.palette.onErrorContainer
                activeColour: Colours.palette.error
                activeOnColour: Colours.palette.onError
                onClicked: root.hostOverlay?.removeEntry?.(root.selectedSection, root.selectedIndex)
            }
        }
    }

    component MiniSwitch: RowLayout {
        id: msRow

        required property string label
        property bool checked: false

        signal toggled(bool state)

        Layout.fillWidth: true

        StyledText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: msRow.label
            color: Colours.palette.onSurface
            font: root.Tokens.font.label.builders.small.weight(Font.Medium).build()
            elide: Text.ElideRight
        }

        StyledSwitch {
            checked: msRow.checked
            cLayer: 2
            onToggled: msRow.toggled(checked)
        }
    }
}
