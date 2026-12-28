pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services
import "../edit"

StudioPopoverShell {
    id: root

    property string clockStyle: "classic"
    property string surfaceStyle: "glass"
    property real clockScale: 1.0
    property bool cardBackground: false
    property bool bgBlur: true
    property real bgOpacity: 0.7
    property bool shadowEnabled: true
    property bool invertColors: false
    property bool hasCustomPos: false
    property var clockOptions: ({})

    readonly property var cookieShapeCatalog: WidgetMetrics.shapeCatalog.filter(s => s.shape >= 0)
    readonly property string activeCookieShape: String(clockOptions?.shape ?? "Cookie9Sided")

    readonly property var fullPaletteRoles: [
        { key: "primary", label: qsTr("Primary"), swatch: Colours.palette.primary },
        { key: "secondary", label: qsTr("Secondary"), swatch: Colours.palette.secondary },
        { key: "tertiary", label: qsTr("Tertiary"), swatch: Colours.palette.tertiary },
        { key: "onSurface", label: qsTr("On Surface"), swatch: Colours.palette.onSurface },
        { key: "inverseSurface", label: qsTr("Inverse"), swatch: Colours.palette.inverseSurface },
        { key: "primaryContainer", label: qsTr("Primary C"), swatch: Colours.palette.primaryContainer },
        { key: "secondaryContainer", label: qsTr("Secondary C"), swatch: Colours.palette.secondaryContainer },
        { key: "tertiaryContainer", label: qsTr("Tertiary C"), swatch: Colours.palette.tertiaryContainer }
    ]

    readonly property var accentPaletteRoles: [
        { key: "default", label: qsTr("Default"), swatch: Colours.palette.primary },
        { key: "primary", label: qsTr("Primary"), swatch: Colours.palette.primary },
        { key: "secondary", label: qsTr("Secondary"), swatch: Colours.palette.secondary },
        { key: "tertiary", label: qsTr("Tertiary"), swatch: Colours.palette.tertiary },
        { key: "onSurface", label: qsTr("On Surface"), swatch: Colours.palette.onSurface },
        { key: "inverseSurface", label: qsTr("Inverse"), swatch: Colours.palette.inverseSurface }
    ]

    readonly property var smoothPaletteRoles: [
        { key: "onSurface", label: qsTr("On Surface"), swatch: Colours.palette.onSurface },
        { key: "primary", label: qsTr("Primary"), swatch: Colours.palette.primary },
        { key: "secondary", label: qsTr("Secondary"), swatch: Colours.palette.secondary },
        { key: "tertiary", label: qsTr("Tertiary"), swatch: Colours.palette.tertiary },
        { key: "inverseSurface", label: qsTr("Inverse"), swatch: Colours.palette.inverseSurface }
    ]

    signal styleSelected(string style)
    signal surfaceStyleSelected(string style)
    signal cardBackgroundToggled(bool enabled)
    signal toggleGlassBlur()
    signal opacityChangedLive(real opacity, bool save)
    signal scaleChangedLive(real scale, bool save)
    signal shadowToggled(bool enabled)
    signal invertColorsToggled(bool enabled)
    signal optionPatched(var patch)
    signal centerRequested()
    signal resetPositionRequested()
    signal hideClockRequested()
    signal openNexusRequested()

    function roleLabel(roles: var, key: string): string {
        for (let i = 0; i < roles.length; i++) {
            if (roles[i].key === key)
                return roles[i].label;
        }
        return roles.length > 0 ? roles[0].label : "";
    }

    title: qsTr("Desktop Clock")
    icon: "schedule"
    cardWidth: 340
    headerShapeEnum: root.clockStyle === "cookie"
        ? WidgetMetrics.resolveShapeEnum(root.activeCookieShape, "Cookie9Sided")
        : -1

    footerData: [
        IconTextButton {
            Layout.fillWidth: true
            icon: "tune"
            text: qsTr("Nexus")
            isRound: true
            shapeMorph: true
            type: IconTextButton.Tonal
            font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
            horizontalPadding: root.Tokens.padding.medium
            verticalPadding: root.Tokens.padding.small
            inactiveColour: Colours.tPalette.surfaceContainerHigh
            inactiveOnColour: Colours.palette.onSurface
            onClicked: {
                root.closed();
                root.openNexusRequested();
            }
        },
        IconTextButton {
            Layout.preferredWidth: 96
            icon: "visibility_off"
            text: qsTr("Hide")
            isRound: true
            shapeMorph: true
            type: IconTextButton.Tonal
            font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
            horizontalPadding: root.Tokens.padding.medium
            verticalPadding: root.Tokens.padding.small
            inactiveColour: Colours.palette.errorContainer
            inactiveOnColour: Colours.palette.onErrorContainer
            activeColour: Colours.palette.error
            activeOnColour: Colours.palette.onError
            onClicked: {
                root.hideClockRequested();
                root.closed();
            }
        }
    ]

    // 1. Style
    SectionBox {
        ChipGroup {
            label: qsTr("Style")
            activeKey: root.clockStyle
            useSecondaryAccent: false
            items: [
                { key: "classic", label: qsTr("Classic") },
                { key: "cookie", label: qsTr("Cookie") },
                { key: "pixel", label: qsTr("Pixel") },
                { key: "stacked", label: qsTr("Stacked") },
                { key: "smooth", label: qsTr("Smooth") }
            ]
            onPicked: key => root.styleSelected(key)
        }
    }

    // 2. Surface & Opacity
    SectionBox {
        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Surface")
                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                color: Colours.palette.onSurfaceVariant
            }

            StyledRect {
                visible: root.surfaceStyle === "glass" || !root.bgBlur
                implicitWidth: Math.round(glassBlurBadge.implicitWidth + root.Tokens.padding.small * 2)
                implicitHeight: 22
                radius: root.Tokens.rounding.full
                color: root.bgBlur ? Colours.tPalette.surfaceContainerHigh : Colours.palette.tertiaryContainer

                StyledText {
                    id: glassBlurBadge

                    anchors.centerIn: parent
                    text: root.bgBlur ? qsTr("Blur On") : qsTr("Blur Off")
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                    color: root.bgBlur ? Colours.palette.onSurface : Colours.palette.onTertiaryContainer
                }

                StateLayer {
                    radius: root.Tokens.rounding.full
                    onClicked: root.toggleGlassBlur()
                }
            }
        }

        StudioSegmentedRow {
            compact: true
            currentKey: root.surfaceStyle
            options: [
                { key: "glass", label: qsTr("Glass") },
                { key: "blur", label: qsTr("Blur") },
                { key: "frosted", label: qsTr("Frosted") },
                { key: "material", label: qsTr("Material") }
            ]
            onSelected: key => root.surfaceStyleSelected(key)
        }

        SwitchRow {
            visible: root.clockStyle !== "cookie"
            label: qsTr("Card Background")
            checked: root.cardBackground
            onToggled: state => root.cardBackgroundToggled(state)
        }

        StudioSliderRow {
            label: qsTr("Opacity")
            value: root.bgOpacity
            minVal: 0.1
            maxVal: 1.0
            step: 0.05
            defaultVal: 0.7
            hasDefault: true
            disabled: !(root.clockStyle === "cookie" || root.cardBackground || (root.clockStyle !== "classic" && root.surfaceStyle !== "material"))
            valueText: Math.round(root.bgOpacity * 100) + "%"
            onValueEdited: (v, save) => root.opacityChangedLive(v, save)
        }
    }

    // 3. Size & Position
    SectionBox {
        StudioSliderRow {
            label: qsTr("Scale")
            value: root.clockScale
            minVal: 0.5
            maxVal: 3.0
            step: 0.05
            defaultVal: 1.0
            hasDefault: true
            valueText: root.clockScale.toFixed(2) + "×"
            onValueEdited: (v, save) => root.scaleChangedLive(v, save)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            IconTextButton {
                Layout.fillWidth: true
                icon: "center_focus_strong"
                text: qsTr("Center")
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                horizontalPadding: root.Tokens.padding.small
                verticalPadding: root.Tokens.padding.extraSmall + 3
                inactiveColour: Colours.tPalette.surfaceContainerHigh
                inactiveOnColour: Colours.palette.onSurface
                onClicked: root.centerRequested()
            }

            IconTextButton {
                Layout.fillWidth: true
                icon: "restart_alt"
                text: qsTr("Reset Anchor")
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                disabled: !root.hasCustomPos
                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                horizontalPadding: root.Tokens.padding.small
                verticalPadding: root.Tokens.padding.extraSmall + 3
                inactiveColour: Colours.tPalette.surfaceContainerHigh
                inactiveOnColour: Colours.palette.onSurface
                onClicked: root.resetPositionRequested()
            }
        }
    }

    // 4a. Cookie Options
    SectionBox {
        visible: root.clockStyle === "cookie"

        StyledText {
            text: qsTr("Shape")
            font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
            color: Colours.palette.onSurfaceVariant
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 6
            columnSpacing: 6
            rowSpacing: 6

            Repeater {
                model: root.cookieShapeCatalog

                delegate: StyledRect {
                    id: shapeTile

                    required property var modelData
                    readonly property bool active: root.activeCookieShape === modelData.key

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 40
                    radius: root.Tokens.rounding.medium
                    color: active ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHigh

                    MaterialShape {
                        anchors.centerIn: parent
                        width: 22
                        height: 22
                        shape: shapeTile.modelData.shape
                        color: shapeTile.active ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                    }

                    StateLayer {
                        radius: shapeTile.radius
                        onClicked: root.optionPatched({ shape: shapeTile.modelData.key })
                    }
                }
            }
        }

        SwitchRow {
            label: qsTr("Rotate Shape")
            checked: Boolean(root.clockOptions?.constantlyRotate ?? false)
            onToggled: state => root.optionPatched({ constantlyRotate: state })
        }

        SwitchRow {
            label: qsTr("Digital Backdrop")
            checked: Boolean(root.clockOptions?.timeIndicators ?? true)
            onToggled: state => root.optionPatched({ timeIndicators: state })
        }

        ChipGroup {
            label: qsTr("Hour Hand")
            activeKey: String(root.clockOptions?.hourHandStyle ?? "classic")
            items: [
                { key: "classic", label: qsTr("Classic") },
                { key: "fill", label: qsTr("Fill") },
                { key: "hollow", label: qsTr("Hollow") },
                { key: "hide", label: qsTr("Hide") }
            ]
            onPicked: key => root.optionPatched({ hourHandStyle: key })
        }

        ChipGroup {
            label: qsTr("Minute Hand")
            activeKey: String(root.clockOptions?.minuteHandStyle ?? "classic")
            items: [
                { key: "classic", label: qsTr("Classic") },
                { key: "thin", label: qsTr("Thin") },
                { key: "medium", label: qsTr("Medium") },
                { key: "bold", label: qsTr("Bold") },
                { key: "hide", label: qsTr("Hide") }
            ]
            onPicked: key => root.optionPatched({ minuteHandStyle: key })
        }

        ChipGroup {
            label: qsTr("Second Hand")
            activeKey: String(root.clockOptions?.secondHandStyle ?? "line")
            items: [
                { key: "line", label: qsTr("Line") },
                { key: "dot", label: qsTr("Dot") },
                { key: "both", label: qsTr("Both") },
                { key: "hide", label: qsTr("Hide") }
            ]
            onPicked: key => root.optionPatched({ secondHandStyle: key })
        }

        ChipGroup {
            label: qsTr("Dial")
            activeKey: String(root.clockOptions?.dialNumberStyle ?? "full")
            items: [
                { key: "full", label: qsTr("Ticks") },
                { key: "dots", label: qsTr("Dots") },
                { key: "numbers", label: qsTr("Numbers") },
                { key: "none", label: qsTr("None") }
            ]
            onPicked: key => root.optionPatched({ dialNumberStyle: key })
        }

        ChipGroup {
            label: qsTr("Date Badge")
            activeKey: (root.clockOptions?.showDate === false)
                ? "hide"
                : String(root.clockOptions?.dateStyle ?? "bubble")
            items: [
                { key: "bubble", label: qsTr("Bubble") },
                { key: "rect", label: qsTr("Filled") },
                { key: "border", label: qsTr("Outline") },
                { key: "hide", label: qsTr("Hide") }
            ]
            onPicked: key => root.optionPatched({
                dateStyle: key,
                showDate: key !== "hide"
            })
        }
    }

    // 4b. Classic Options
    SectionBox {
        visible: root.clockStyle === "classic"

        SwitchRow {
            label: qsTr("Show Seconds")
            checked: Boolean(root.clockOptions?.showSeconds ?? false)
            onToggled: state => root.optionPatched({ showSeconds: state })
        }

        SwitchRow {
            label: qsTr("Show Date")
            checked: Boolean(root.clockOptions?.showDate ?? true)
            onToggled: state => root.optionPatched({ showDate: state })
        }

        SwitchRow {
            label: qsTr("Invert Colors")
            checked: root.invertColors
            onToggled: state => root.invertColorsToggled(state)
        }

        ColorSwatchGroup {
            label: qsTr("Accent")
            activeKey: {
                const raw = String(root.clockOptions?.colorRole ?? "");
                return raw === "" ? "default" : raw;
            }
            roles: root.accentPaletteRoles
            onPicked: key => root.optionPatched({ colorRole: key === "default" ? "" : key })
        }
    }

    // 4c. Pixel Options
    SectionBox {
        visible: root.clockStyle === "pixel"

        ChipGroup {
            label: qsTr("Orientation")
            activeKey: String(root.clockOptions?.orientation ?? "vertical")
            items: [
                { key: "vertical", label: qsTr("Vertical") },
                { key: "horizontal", label: qsTr("Horizontal") }
            ]
            onPicked: key => root.optionPatched({ orientation: key })
        }

        ChipGroup {
            label: qsTr("Font")
            activeKey: String(root.clockOptions?.font ?? "gsans")
            items: [
                { key: "gsans", label: qsTr("Google Sans") },
                { key: "titan", label: qsTr("Titan One") },
                { key: "clock", label: qsTr("Clock Font") }
            ]
            onPicked: key => root.optionPatched({ font: key })
        }

        SwitchRow {
            label: qsTr("Show Date")
            checked: Boolean(root.clockOptions?.showDate ?? false)
            onToggled: state => root.optionPatched({ showDate: state })
        }

        ColorSwatchGroup {
            label: qsTr("Bold Digit")
            activeKey: String(root.clockOptions?.boldColor ?? "inverseSurface")
            roles: root.fullPaletteRoles
            onPicked: key => root.optionPatched({ boldColor: key })
        }

        ColorSwatchGroup {
            label: qsTr("Soft Digit")
            activeKey: String(root.clockOptions?.softColor ?? "primary")
            roles: root.fullPaletteRoles
            onPicked: key => root.optionPatched({ softColor: key })
        }
    }

    // 4d. Stacked Options
    SectionBox {
        visible: root.clockStyle === "stacked"

        StudioSegmentedRow {
            compact: true
            currentKey: String(root.clockOptions?.alignment ?? "left")
            options: [
                { key: "left", label: qsTr("Left"), icon: "format_align_left" },
                { key: "center", label: qsTr("Center"), icon: "format_align_center" },
                { key: "right", label: qsTr("Right"), icon: "format_align_right" }
            ]
            onSelected: key => root.optionPatched({ alignment: key })
        }

        SwitchRow {
            label: qsTr("Show Date")
            checked: Boolean(root.clockOptions?.showDate ?? true)
            onToggled: state => root.optionPatched({ showDate: state })
        }

        SwitchRow {
            label: qsTr("Show Seconds")
            checked: Boolean(root.clockOptions?.showSeconds ?? false)
            onToggled: state => root.optionPatched({ showSeconds: state })
        }

        ChipGroup {
            label: qsTr("Weight")
            activeKey: String(root.clockOptions?.weight ?? root.clockOptions?.fontWeight ?? "medium")
            items: [
                { key: "light", label: qsTr("Light") },
                { key: "regular", label: qsTr("Regular") },
                { key: "medium", label: qsTr("Medium") },
                { key: "bold", label: qsTr("Bold") }
            ]
            onPicked: key => root.optionPatched({ weight: key })
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Time Size")
                font: root.Tokens.font.label.small
                color: Colours.palette.onSurfaceVariant
            }

            StyledText {
                text: Math.round(Number(root.clockOptions?.fontSize ?? 84)) + "px"
                font: root.Tokens.font.mono.builders.small.weight(Font.DemiBold).build()
                color: Colours.palette.onSurface
            }

            IconButton {
                icon: "remove"
                type: IconButton.Tonal
                isRound: true
                shapeMorph: true
                padding: root.Tokens.padding.extraSmall + 2
                font: root.Tokens.font.icon.small
                inactiveColour: Colours.tPalette.surfaceContainerHigh
                inactiveOnColour: Colours.palette.onSurface
                onClicked: {
                    const cur = Math.round(Number(root.clockOptions?.fontSize ?? 84));
                    root.optionPatched({ fontSize: Math.max(36, cur - 4) });
                }
            }

            IconButton {
                icon: "add"
                type: IconButton.Tonal
                isRound: true
                shapeMorph: true
                padding: root.Tokens.padding.extraSmall + 2
                font: root.Tokens.font.icon.small
                inactiveColour: Colours.tPalette.surfaceContainerHigh
                inactiveOnColour: Colours.palette.onSurface
                onClicked: {
                    const cur = Math.round(Number(root.clockOptions?.fontSize ?? 84));
                    root.optionPatched({ fontSize: Math.min(160, cur + 4) });
                }
            }
        }

        ColorSwatchGroup {
            label: qsTr("Time Color")
            activeKey: String(root.clockOptions?.timeColor ?? "primary")
            roles: root.fullPaletteRoles
            onPicked: key => root.optionPatched({ timeColor: key })
        }

        ColorSwatchGroup {
            label: qsTr("Date Color")
            activeKey: String(root.clockOptions?.labelColor ?? "onSurface")
            roles: root.fullPaletteRoles
            onPicked: key => root.optionPatched({ labelColor: key })
        }
    }

    // 4e. Smooth Options
    SectionBox {
        visible: root.clockStyle === "smooth"

        SwitchRow {
            label: qsTr("Date & Weather")
            checked: Boolean(root.clockOptions?.showDateAndWeather ?? true)
            onToggled: state => root.optionPatched({ showDateAndWeather: state })
        }

        SwitchRow {
            label: qsTr("Show Seconds")
            checked: Boolean(root.clockOptions?.showSeconds ?? false)
            onToggled: state => root.optionPatched({ showSeconds: state })
        }

        ColorSwatchGroup {
            label: qsTr("Time Color")
            activeKey: String(root.clockOptions?.timeColor ?? "onSurface")
            roles: root.smoothPaletteRoles
            onPicked: key => root.optionPatched({ timeColor: key })
        }
    }

    // 5. Behavior
    SectionBox {
        SwitchRow {
            label: qsTr("Hide with windows")
            checked: Boolean(root.clockOptions?.hideWithWindows ?? false)
            onToggled: state => root.optionPatched({ hideWithWindows: state })
        }

        SwitchRow {
            label: qsTr("Drop shadow")
            checked: root.shadowEnabled
            onToggled: state => root.shadowToggled(state)
        }
    }

    component SectionBox: StyledRect {
        id: sec

        default property alias body: secCol.data

        Layout.fillWidth: true
        implicitHeight: Math.round(secCol.implicitHeight + root.Tokens.padding.medium * 2)
        radius: root.Tokens.rounding.large
        color: Colours.tPalette.surfaceContainer

        ColumnLayout {
            id: secCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.Tokens.padding.medium
            spacing: root.Tokens.spacing.small
        }
    }

    component SwitchRow: RowLayout {
        id: swRow

        required property string label
        property bool checked: false

        signal toggled(bool state)

        Layout.fillWidth: true

        StyledText {
            text: swRow.label
            font: root.Tokens.font.label.builders.small.weight(Font.Medium).build()
            color: Colours.palette.onSurface
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            elide: Text.ElideRight
        }

        StyledSwitch {
            checked: swRow.checked
            cLayer: 2
            onToggled: swRow.toggled(checked)
        }
    }

    component ChipGroup: ColumnLayout {
        id: chipGroup

        required property string label
        required property string activeKey
        required property var items
        property bool useSecondaryAccent: true

        signal picked(string key)

        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall + 2

        StyledText {
            text: chipGroup.label
            font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall + 2

            Repeater {
                model: chipGroup.items

                delegate: StyledRect {
                    id: chip

                    required property var modelData
                    readonly property bool active: chipGroup.activeKey === modelData.key

                    width: Math.round(chipTxt.implicitWidth + root.Tokens.padding.medium * 2 - 4)
                    height: 28
                    radius: root.Tokens.rounding.full
                    color: active
                        ? (chipGroup.useSecondaryAccent ? Colours.palette.secondaryContainer : Colours.palette.primaryContainer)
                        : Colours.tPalette.surfaceContainerHigh

                    StyledText {
                        id: chipTxt

                        anchors.centerIn: parent
                        text: chip.modelData.label
                        font: root.Tokens.font.label.builders.small.weight(chip.active ? Font.DemiBold : Font.Medium).build()
                        color: chip.active
                            ? (chipGroup.useSecondaryAccent ? Colours.palette.onSecondaryContainer : Colours.palette.onPrimaryContainer)
                            : Colours.palette.onSurface
                    }

                    StateLayer {
                        radius: chip.radius
                        onClicked: chipGroup.picked(chip.modelData.key)
                    }
                }
            }
        }
    }

    component ColorSwatchGroup: ColumnLayout {
        id: swatchGroup

        required property string label
        required property string activeKey
        required property var roles

        signal picked(string key)

        Layout.fillWidth: true
        spacing: root.Tokens.spacing.extraSmall + 2

        RowLayout {
            Layout.fillWidth: true

            StyledText {
                Layout.fillWidth: true
                text: swatchGroup.label
                font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                color: Colours.palette.onSurfaceVariant
            }

            StyledText {
                text: root.roleLabel(swatchGroup.roles, swatchGroup.activeKey)
                font: root.Tokens.font.label.small
                color: Colours.palette.primary
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall + 2

            Repeater {
                model: swatchGroup.roles

                delegate: StyledRect {
                    id: swatchTile

                    required property var modelData
                    readonly property bool active: swatchGroup.activeKey === modelData.key

                    width: 28
                    height: 28
                    radius: root.Tokens.rounding.full
                    color: active ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHigh

                    Rectangle {
                        anchors.centerIn: parent
                        width: swatchTile.active ? 20 : 20
                        height: width
                        radius: width / 2
                        color: swatchTile.active ? Colours.palette.surface : "transparent"

                        Rectangle {
                            anchors.centerIn: parent
                            width: swatchTile.active ? 14 : 18
                            height: width
                            radius: width / 2
                            color: swatchTile.modelData.swatch
                        }
                    }

                    StateLayer {
                        radius: swatchTile.radius
                        onClicked: swatchGroup.picked(swatchTile.modelData.key)
                    }
                }
            }
        }
    }
}
