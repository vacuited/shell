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

    property string widgetId: ""
    property string widgetType: ""
    property string sizeMode: "1x1"
    property real itemScale: 1.0
    property var supportedSizes: []
    property string surfaceStyle: ""
    property bool glassBlurEnabled: true
    property var widgetOptions: ({})

    readonly property var meta: WidgetMetrics.metaFor(widgetType)
    readonly property string canonicalType: WidgetMetrics.normalizeType(widgetType)
    readonly property string globalSurfaceStyle: Config.background.desktopWidgets.surfaceStyle || "glass"
    readonly property string effectiveSurfaceStyle: (surfaceStyle && surfaceStyle !== "") ? surfaceStyle : globalSurfaceStyle
    readonly property string activeOuterShape: WidgetMetrics.effectiveShapeKey(
        canonicalType,
        sizeMode,
        widgetOptions?.outerShape ?? ""
    )
    readonly property bool showShapeGrid: WidgetMetrics.supportsOuterShape(canonicalType)
        && (sizeMode === "1x1" || WidgetMetrics.isAspectResizable(canonicalType))

    signal sizeModeSelected(string mode)
    signal itemScaleSelected(real nextScale)
    signal surfaceStyleSelected(string style)
    signal toggleGlassBlur()
    signal optionPatched(var patch)
    signal actionTriggered(string actionName)
    signal duplicateRequested()
    signal hideWidgetRequested()
    signal openNexusRequested()

    function syncTextFields(): void {
        const txt = String(widgetOptions?.content ?? widgetOptions?.text ?? "");
        if (customTextField.text !== txt && !customTextField.activeFocus)
            customTextField.text = txt;
        const cTitle = String(widgetOptions?.customTitle ?? "");
        if (customTitleField.text !== cTitle && !customTitleField.activeFocus)
            customTitleField.text = cTitle;
        const cDate = String(widgetOptions?.customDate ?? "");
        if (customDateField.text !== cDate && !customDateField.activeFocus) {
            customDateField.text = cDate;
            customDateField.isError = false;
        }
    }

    onOpenChanged: syncTextFields()
    onWidgetIdChanged: syncTextFields()
    onWidgetOptionsChanged: syncTextFields()
    Component.onCompleted: syncTextFields()

    title: root.meta.label
    icon: root.meta.icon
    cardWidth: 328
    preferLeft: true
    headerShapeEnum: WidgetMetrics.resolveShapeEnum(root.activeOuterShape, "Rounded")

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
        IconButton {
            visible: WidgetMetrics.isMultiInstance(root.canonicalType)
            icon: "content_copy"
            type: IconButton.Tonal
            isRound: true
            shapeMorph: true
            padding: root.Tokens.padding.extraSmall + 4
            font: root.Tokens.font.icon.small
            inactiveColour: Colours.palette.secondaryContainer
            inactiveOnColour: Colours.palette.onSecondaryContainer
            onClicked: {
                // Emit mutating signal BEFORE root.closed() clears editingCard.
                root.duplicateRequested();
                root.closed();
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
                // Emit mutating signal BEFORE root.closed() clears editingCard.
                root.hideWidgetRequested();
                root.closed();
            }
        }
    ]

    // 1. Size & Scale
    SectionBox {
        visible: (root.supportedSizes?.length ?? 0) > 0

        StyledText {
            text: qsTr("Size")
            font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
            color: Colours.palette.onSurfaceVariant
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall + 2

            Repeater {
                model: root.supportedSizes ?? []

                delegate: StyledRect {
                    id: sizeChip

                    required property string modelData
                    readonly property bool active: root.sizeMode === modelData

                    width: Math.round(sizeChipText.implicitWidth + root.Tokens.padding.medium * 2 - 4)
                    height: 28
                    radius: root.Tokens.rounding.full
                    color: active ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHigh

                    StyledText {
                        id: sizeChipText

                        anchors.centerIn: parent
                        text: WidgetMetrics.formatSizeLabel(sizeChip.modelData)
                        font: root.Tokens.font.label.builders.small.weight(sizeChip.active ? Font.DemiBold : Font.Medium).build()
                        color: sizeChip.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                    }

                    StateLayer {
                        radius: sizeChip.radius
                        onClicked: root.sizeModeSelected(sizeChip.modelData)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Scale")
                font: root.Tokens.font.label.small
                color: Colours.palette.onSurfaceVariant
            }

            IconButton {
                icon: "remove"
                type: IconButton.Tonal
                isRound: true
                shapeMorph: true
                padding: root.Tokens.padding.extraSmall + 2
                font: root.Tokens.font.icon.small
                disabled: root.itemScale <= WidgetMetrics.minWidgetScale + 0.005
                inactiveColour: Colours.tPalette.surfaceContainerHigh
                inactiveOnColour: Colours.palette.onSurface
                onClicked: root.itemScaleSelected(WidgetMetrics.clampItemScale(root.itemScale - 0.05))
            }

            StyledRect {
                id: scaleResetPill

                readonly property bool isCustomScale: Math.abs(root.itemScale - 1.0) >= 0.005

                Layout.preferredWidth: Math.max(54, Math.round(scaleResetText.implicitWidth + root.Tokens.padding.medium * 2 - 6))
                implicitHeight: 28
                radius: root.Tokens.rounding.full
                color: isCustomScale ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHigh

                StyledText {
                    id: scaleResetText

                    anchors.centerIn: parent
                    text: WidgetMetrics.formatScaleLabel(root.itemScale)
                    font: root.Tokens.font.mono.builders.small.weight(Font.DemiBold).build()
                    color: scaleResetPill.isCustomScale ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                }

                StateLayer {
                    radius: scaleResetPill.radius
                    enabled: scaleResetPill.isCustomScale
                    onClicked: root.itemScaleSelected(1.0)
                }
            }

            IconButton {
                icon: "add"
                type: IconButton.Tonal
                isRound: true
                shapeMorph: true
                padding: root.Tokens.padding.extraSmall + 2
                font: root.Tokens.font.icon.small
                disabled: root.itemScale >= WidgetMetrics.maxWidgetScale - 0.005
                inactiveColour: Colours.tPalette.surfaceContainerHigh
                inactiveOnColour: Colours.palette.onSurface
                onClicked: root.itemScaleSelected(WidgetMetrics.clampItemScale(root.itemScale + 0.05))
            }
        }
    }

    // 2. Surface style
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
                visible: root.effectiveSurfaceStyle === "glass" || !root.glassBlurEnabled
                implicitWidth: Math.round(glassBlurBadge.implicitWidth + root.Tokens.padding.small * 2)
                implicitHeight: 22
                radius: root.Tokens.rounding.full
                color: root.glassBlurEnabled ? Colours.tPalette.surfaceContainerHigh : Colours.palette.tertiaryContainer

                StyledText {
                    id: glassBlurBadge

                    anchors.centerIn: parent
                    text: root.glassBlurEnabled ? qsTr("Blur On") : qsTr("Blur Off")
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                    color: root.glassBlurEnabled ? Colours.palette.onSurface : Colours.palette.onTertiaryContainer
                }

                StateLayer {
                    radius: root.Tokens.rounding.full
                    onClicked: root.toggleGlassBlur()
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall + 2

            Repeater {
                model: [
                    { key: "", label: qsTr("Default") },
                    { key: "glass", label: qsTr("Glass") },
                    { key: "blur", label: qsTr("Blur") },
                    { key: "frosted", label: qsTr("Frosted") },
                    { key: "material", label: qsTr("Material") }
                ]

                delegate: StyledRect {
                    id: surfChip

                    required property var modelData
                    readonly property bool active: (root.surfaceStyle ?? "") === modelData.key

                    width: Math.round(surfText.implicitWidth + root.Tokens.padding.medium * 2 - 4)
                    height: 28
                    radius: root.Tokens.rounding.full
                    color: active ? Colours.palette.secondaryContainer : Colours.tPalette.surfaceContainerHigh

                    StyledText {
                        id: surfText

                        anchors.centerIn: parent
                        text: surfChip.modelData.label
                        font: root.Tokens.font.label.builders.small.weight(surfChip.active ? Font.DemiBold : Font.Medium).build()
                        color: surfChip.active ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface
                    }

                    StateLayer {
                        radius: surfChip.radius
                        onClicked: root.surfaceStyleSelected(surfChip.modelData.key)
                    }
                }
            }
        }
    }

    // 3. Outer MaterialShape picker
    SectionBox {
        visible: root.showShapeGrid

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
                model: WidgetMetrics.shapeCatalog

                delegate: StyledRect {
                    id: shapeTile

                    required property var modelData
                    readonly property bool active: root.activeOuterShape === modelData.key

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 38
                    radius: root.Tokens.rounding.medium
                    color: active ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHigh

                    MaterialShape {
                        visible: shapeTile.modelData.shape >= 0
                        anchors.centerIn: parent
                        width: 22
                        height: 22
                        shape: shapeTile.modelData.shape >= 0 ? shapeTile.modelData.shape : MaterialShape.Circle
                        color: shapeTile.active ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                    }

                    StyledRect {
                        visible: shapeTile.modelData.shape < 0
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        radius: 6
                        color: shapeTile.active ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                    }

                    StateLayer {
                        radius: shapeTile.radius
                        onClicked: {
                            if (root.canonicalType === "customText" && shapeTile.modelData.shape >= 0) {
                                root.optionPatched({
                                    outerShape: shapeTile.modelData.key,
                                    backdropMode: "shape"
                                });
                            } else {
                                root.optionPatched({ outerShape: shapeTile.modelData.key });
                            }
                        }
                    }
                }
            }
        }
    }

    // 4. Custom Image / Sticker
    SectionBox {
        visible: root.canonicalType === "customImage" || root.canonicalType === "sticker"

        IconTextButton {
            Layout.fillWidth: true
            icon: "add_photo_alternate"
            text: root.canonicalType === "sticker" ? qsTr("Choose Sticker") : qsTr("Choose Image")
            isRound: true
            shapeMorph: true
            type: IconTextButton.Tonal
            font: root.Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
            horizontalPadding: root.Tokens.padding.medium
            verticalPadding: root.Tokens.padding.small
            inactiveColour: Colours.palette.primaryContainer
            inactiveOnColour: Colours.palette.onPrimaryContainer
            onClicked: root.actionTriggered("pickFile")
        }

        StudioSegmentedRow {
            visible: root.canonicalType === "customImage"
            compact: true
            currentKey: String(root.widgetOptions?.fitMode ?? "shape")
            options: [
                { key: "shape", label: qsTr("1:1 Crop") },
                { key: "auto", label: qsTr("Original") }
            ]
            onSelected: key => root.optionPatched({ fitMode: key })
        }
    }

    // 5. Custom Text
    SectionBox {
        visible: root.canonicalType === "customText"

        StyledTextField {
            id: customTextField

            Layout.fillWidth: true
            placeholderText: qsTr("Text content...")
            onTextEdited: root.optionPatched({ content: text })
        }

        StudioSegmentedRow {
            compact: true
            currentKey: String(root.widgetOptions?.backdropMode ?? "none")
            options: [
                { key: "none", label: qsTr("None") },
                { key: "pill", label: qsTr("Pill") },
                { key: "card", label: qsTr("Card") },
                { key: "shape", label: qsTr("Shape") }
            ]
            onSelected: key => root.optionPatched({ backdropMode: key })
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Font Size")
                font: root.Tokens.font.label.small
                color: Colours.palette.onSurfaceVariant
            }

            StyledText {
                text: Math.round(root.widgetOptions?.fontSize ?? 28) + "pt"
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
                onClicked: root.optionPatched({ fontSize: Math.max(12, Math.round((root.widgetOptions?.fontSize ?? 28) - 4)) })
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
                onClicked: root.optionPatched({ fontSize: Math.min(140, Math.round((root.widgetOptions?.fontSize ?? 28) + 4)) })
            }
        }
    }

    // 6. Countdown
    SectionBox {
        visible: root.canonicalType === "countdown"

        Flow {
            Layout.fillWidth: true
            visible: (FocusLedger.countdowns || []).length > 0
            spacing: root.Tokens.spacing.extraSmall + 2

            Repeater {
                model: {
                    void FocusLedger.revision;
                    return FocusLedger.countdowns || [];
                }

                delegate: StyledRect {
                    id: cdPickChip

                    required property var modelData
                    readonly property bool hasCustomDate: FocusLedger.parseLocalDate(String(root.widgetOptions?.customDate ?? "").trim()) !== null
                    readonly property bool active: !hasCustomDate && String(root.widgetOptions?.countdownId ?? "") === String(modelData?.id ?? "")

                    width: Math.min(256, Math.round(cdChipTxt.implicitWidth + root.Tokens.padding.medium * 2 - 4))
                    height: 28
                    radius: root.Tokens.rounding.full
                    color: active ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHigh

                    StyledText {
                        id: cdChipTxt

                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, Math.max(20, parent.width - root.Tokens.padding.medium * 2 + 4))
                        text: cdPickChip.modelData?.title ?? ""
                        font: root.Tokens.font.label.builders.small.weight(cdPickChip.active ? Font.DemiBold : Font.Medium).build()
                        color: cdPickChip.active ? Colours.palette.onPrimaryContainer : Colours.palette.onSurface
                        elide: Text.ElideRight
                    }

                    StateLayer {
                        radius: cdPickChip.radius
                        onClicked: {
                            customTitleField.text = "";
                            customDateField.text = "";
                            customDateField.isError = false;
                            root.optionPatched({
                                countdownId: String(cdPickChip.modelData?.id ?? ""),
                                customTitle: "",
                                customDate: ""
                            });
                        }
                    }
                }
            }
        }

        StyledTextField {
            id: customTitleField

            Layout.fillWidth: true
            placeholderText: qsTr("Title")
            onTextEdited: root.optionPatched({ customTitle: text })
        }

        StyledTextField {
            id: customDateField

            Layout.fillWidth: true
            placeholderText: "YYYY-MM-DD"
            maximumLength: 10
            emptyIsValid: true
            validate: val => FocusLedger.parseLocalDate(val) !== null
            errorText: qsTr("Use YYYY-MM-DD")
            onTextEdited: {
                const trimmed = text.trim();
                if (trimmed === "" || FocusLedger.parseLocalDate(trimmed) !== null) {
                    isError = false;
                    root.optionPatched({ customDate: trimmed });
                }
            }
            onEditingFinished: {
                const trimmed = text.trim();
                if (trimmed === "" || FocusLedger.parseLocalDate(trimmed) !== null) {
                    isError = false;
                    root.optionPatched({ customDate: trimmed });
                } else {
                    isError = true;
                }
            }
        }
    }

    // 7. Resources
    SectionBox {
        visible: root.canonicalType === "resources"

        StudioSegmentedRow {
            compact: true
            currentKey: String(root.widgetOptions?.fillStyle ?? "shape")
            options: [
                { key: "ring", label: qsTr("Ring") },
                { key: "shape", label: qsTr("Shape Fill") }
            ]
            onSelected: key => root.optionPatched({ fillStyle: key })
        }

        StudioSegmentedRow {
            visible: root.sizeMode === "1x1"
            compact: true
            currentKey: String(root.widgetOptions?.focusMetric ?? "cpu")
            options: [
                { key: "cpu", label: "CPU" },
                { key: "ram", label: "RAM" },
                { key: "gpu", label: "GPU" },
                { key: "disk", label: "Disk" }
            ]
            onSelected: key => root.optionPatched({ focusMetric: key })
        }
    }

    // 8. UserCard
    SectionBox {
        visible: root.canonicalType === "usercard"

        RowLayout {
            Layout.fillWidth: true

            StyledText {
                text: qsTr("Lock & Power Actions")
                font: root.Tokens.font.label.builders.small.weight(Font.Medium).build()
                color: Colours.palette.onSurface
                Layout.fillWidth: true
            }

            StyledSwitch {
                checked: (root.widgetOptions?.showActions ?? true) !== false
                cLayer: 2
                onToggled: root.optionPatched({ showActions: checked })
            }
        }
    }

    // 9. Media
    SectionBox {
        visible: root.canonicalType === "media"

        RowLayout {
            Layout.fillWidth: true

            StyledText {
                text: qsTr("Audio Visualizer")
                font: root.Tokens.font.label.builders.small.weight(Font.Medium).build()
                color: Colours.palette.onSurface
                Layout.fillWidth: true
            }

            StyledSwitch {
                checked: (root.widgetOptions?.showVisualizer ?? true) !== false
                cLayer: 2
                onToggled: root.optionPatched({ showVisualizer: checked })
            }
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
}
