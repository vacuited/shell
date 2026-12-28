pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services
import "../edit"

StudioPopoverShell {
    id: root

    property string lyricsStyle: "apple"
    property string surfaceStyle: "glass"
    property real lyricsScale: 1.0
    property int lyricsWidth: 480
    property int alignment: 1
    property bool cardBackground: false
    property bool bgBlur: true
    property real bgOpacity: 0.7
    property bool shadowEnabled: true
    property bool invertColors: false
    property bool hasCustomPos: false
    property string positionPreset: "bottom-center"
    property bool sourceExpanded: false
    property var lyricsOptions: ({})

    readonly property int effectiveLineCount: {
        const raw = Number(lyricsOptions?.lineCount);
        if (raw === 1 || raw === 3 || raw === 5)
            return raw;
        return lyricsStyle === "minimal" ? 1 : 3;
    }

    readonly property list<string> positionPresets: [
        "top-left", "top-center", "top-right",
        "middle-left", "middle-center", "middle-right",
        "bottom-left", "bottom-center", "bottom-right"
    ]

    readonly property var colorPaletteRoles: [
        { key: "auto", label: qsTr("Auto"), swatch: Colours.palette.primary },
        { key: "primary", label: qsTr("Primary"), swatch: Colours.palette.primary },
        { key: "secondary", label: qsTr("Secondary"), swatch: Colours.palette.secondary },
        { key: "tertiary", label: qsTr("Tertiary"), swatch: Colours.palette.tertiary },
        { key: "onSurface", label: qsTr("On Surface"), swatch: Colours.palette.onSurface },
        { key: "inverseSurface", label: qsTr("Inverse"), swatch: Colours.palette.inverseSurface },
        { key: "primaryContainer", label: qsTr("Primary C"), swatch: Colours.palette.primaryContainer },
        { key: "secondaryContainer", label: qsTr("Secondary C"), swatch: Colours.palette.secondaryContainer },
        { key: "tertiaryContainer", label: qsTr("Tertiary C"), swatch: Colours.palette.tertiaryContainer }
    ]

    signal styleSelected(string style)
    signal surfaceStyleSelected(string style)
    signal alignmentSelected(int alignment)
    signal positionPresetSelected(string pos)
    signal cardBackgroundToggled(bool enabled)
    signal toggleGlassBlur()
    signal opacityChangedLive(real opacity, bool save)
    signal scaleChangedLive(real scale, bool save)
    signal widthChangedLive(int width, bool save)
    signal shadowToggled(bool enabled)
    signal invertColorsToggled(bool enabled)
    signal optionPatched(var patch)
    signal centerRequested()
    signal resetPositionRequested()
    signal hideLyricsRequested()
    signal openNexusRequested()

    function backendDisplayName(b: int): string {
        switch (b) {
        case LyricsBackend.Local:
            return qsTr("Local");
        case LyricsBackend.Boidu:
            return "Boidu";
        case LyricsBackend.LyricsPlus:
            return "LyricsPlus";
        case LyricsBackend.NetEase:
            return "NetEase";
        case LyricsBackend.LRCLIB:
            return "LRCLIB";
        default:
            return qsTr("Automatic");
        }
    }

    function roleLabel(roles: var, key: string): string {
        for (let i = 0; i < roles.length; i++) {
            if (roles[i].key === key)
                return roles[i].label;
        }
        return roles.length > 0 ? roles[0].label : "";
    }

    function defaultGlowForStyle(style: string): real {
        switch (style) {
        case "neon":
            return 0.85;
        case "minimal":
            return 0.15;
        case "editorial":
            return 0.0;
        default:
            return 0.40;
        }
    }

    function positionLabel(pos: string): string {
        switch (pos) {
        case "top-left":
            return qsTr("Top Left");
        case "top-center":
            return qsTr("Top Center");
        case "top-right":
            return qsTr("Top Right");
        case "middle-left":
            return qsTr("Mid Left");
        case "middle-center":
            return qsTr("Center");
        case "middle-right":
            return qsTr("Mid Right");
        case "bottom-left":
            return qsTr("Bottom Left");
        case "bottom-right":
            return qsTr("Bottom Right");
        default:
            return qsTr("Bottom Center");
        }
    }

    title: qsTr("Desktop Lyrics")
    icon: "lyrics"
    cardWidth: 352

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
                root.hideLyricsRequested();
                root.closed();
            }
        }
    ]

    // 1. Style Preset
    SectionBox {
        ChipGroup {
            label: qsTr("Style")
            activeKey: root.lyricsStyle
            useSecondaryAccent: false
            items: [
                { key: "apple", label: qsTr("Apple Flow") },
                { key: "minimal", label: qsTr("Minimal") },
                { key: "editorial", label: qsTr("Editorial") },
                { key: "neon", label: qsTr("Neon Glow") }
            ]
            onPicked: key => root.styleSelected(key)
        }
    }

    // 2. Alignment, Position & Sizing
    SectionBox {
        StudioSegmentedRow {
            compact: true
            currentKey: String(root.alignment)
            options: [
                { key: "0", icon: "format_align_left", label: qsTr("Left") },
                { key: "1", icon: "format_align_center", label: qsTr("Center") },
                { key: "2", icon: "format_align_right", label: qsTr("Right") }
            ]
            onSelected: key => root.alignmentSelected(parseInt(key, 10))
        }

        StudioSegmentedRow {
            compact: true
            disabled: root.effectiveLineCount <= 1
            currentKey: String(root.lyricsOptions?.verticalAnchor ?? "center")
            options: [
                { key: "top", icon: "vertical_align_top", label: qsTr("Top") },
                { key: "center", icon: "vertical_align_center", label: qsTr("Center") },
                { key: "bottom", icon: "vertical_align_bottom", label: qsTr("Bottom") }
            ]
            onSelected: key => root.optionPatched({ verticalAnchor: key })
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.small

            StyledRect {
                Layout.preferredWidth: 92
                Layout.preferredHeight: 62
                radius: root.Tokens.rounding.medium
                color: Colours.tPalette.surfaceContainerLow

                Grid {
                    anchors.fill: parent
                    anchors.margins: 5
                    columns: 3
                    columnSpacing: 4
                    rowSpacing: 4

                    Repeater {
                        model: root.positionPresets

                        delegate: StyledRect {
                            id: posCell

                            required property string modelData
                            readonly property bool active: !root.hasCustomPos && root.positionPreset === modelData

                            width: 24
                            height: 15
                            radius: 5
                            color: active ? Colours.palette.primaryContainer : Colours.tPalette.surfaceContainerHigh

                            Rectangle {
                                anchors.centerIn: parent
                                width: posCell.active ? 7 : 4
                                height: width
                                radius: width / 2
                                color: posCell.active ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                                opacity: posCell.active ? 1.0 : 0.45
                            }

                            StateLayer {
                                radius: posCell.radius
                                onClicked: root.positionPresetSelected(posCell.modelData)
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: root.Tokens.spacing.extraSmall + 2

                StyledText {
                    Layout.fillWidth: true
                    text: root.hasCustomPos ? qsTr("Custom") : root.positionLabel(root.positionPreset)
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                    color: Colours.palette.primary
                    elide: Text.ElideRight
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
                        verticalPadding: root.Tokens.padding.extraSmall + 2
                        inactiveColour: Colours.tPalette.surfaceContainerHigh
                        inactiveOnColour: Colours.palette.onSurface
                        onClicked: root.centerRequested()
                    }

                    IconTextButton {
                        Layout.fillWidth: true
                        icon: "restart_alt"
                        text: qsTr("Reset")
                        isRound: true
                        shapeMorph: true
                        type: IconTextButton.Tonal
                        disabled: !root.hasCustomPos
                        font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                        horizontalPadding: root.Tokens.padding.small
                        verticalPadding: root.Tokens.padding.extraSmall + 2
                        inactiveColour: Colours.tPalette.surfaceContainerHigh
                        inactiveOnColour: Colours.palette.onSurface
                        onClicked: root.resetPositionRequested()
                    }
                }
            }
        }

        StudioSegmentedRow {
            compact: true
            currentKey: String(root.effectiveLineCount)
            options: [
                { key: "1", label: qsTr("1 line") },
                { key: "3", label: qsTr("3 lines") },
                { key: "5", label: qsTr("5 lines") }
            ]
            onSelected: key => root.optionPatched({ lineCount: parseInt(key, 10) })
        }

        StudioSliderRow {
            label: qsTr("Width")
            value: root.lyricsWidth
            minVal: 260
            maxVal: 1100
            step: 20
            defaultVal: 480
            hasDefault: true
            valueText: root.lyricsWidth + "px"
            onValueEdited: (v, save) => root.widthChangedLive(Math.round(v), save)
        }

        StudioSliderRow {
            label: qsTr("Scale")
            value: root.lyricsScale
            minVal: 0.6
            maxVal: 2.4
            step: 0.05
            defaultVal: 1.0
            hasDefault: true
            valueText: root.lyricsScale.toFixed(2) + "×"
            onValueEdited: (v, save) => root.scaleChangedLive(v, save)
        }
    }

    // 3. Surface & Backdrop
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
                visible: root.cardBackground && (root.surfaceStyle === "glass" || !root.bgBlur)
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
            disabled: !root.cardBackground
            valueText: Math.round(root.bgOpacity * 100) + "%"
            onValueEdited: (v, save) => root.opacityChangedLive(v, save)
        }
    }

    // 4. Typography & Colors
    SectionBox {
        ChipGroup {
            label: qsTr("Font")
            activeKey: String(root.lyricsOptions?.fontFamily ?? "body")
            items: [
                { key: "body", label: qsTr("Body") },
                { key: "display", label: qsTr("Display") },
                { key: "clock", label: qsTr("Clock") },
                { key: "mono", label: qsTr("Mono") }
            ]
            onPicked: key => root.optionPatched({ fontFamily: key })
        }

        ChipGroup {
            label: qsTr("Weight")
            activeKey: String(root.lyricsOptions?.fontWeight ?? "bold")
            items: [
                { key: "regular", label: qsTr("Regular") },
                { key: "medium", label: qsTr("Medium") },
                { key: "demibold", label: qsTr("SemiBold") },
                { key: "bold", label: qsTr("Bold") },
                { key: "black", label: qsTr("Black") }
            ]
            onPicked: key => root.optionPatched({ fontWeight: key })
        }

        ColorSwatchGroup {
            label: qsTr("Active Word")
            activeKey: {
                const raw = String(root.lyricsOptions?.activeColor ?? "");
                return raw === "" ? "auto" : raw;
            }
            roles: root.colorPaletteRoles
            onPicked: key => root.optionPatched({ activeColor: key === "auto" ? "" : key })
        }

        ColorSwatchGroup {
            label: qsTr("Unsung Word")
            activeKey: {
                const raw = String(root.lyricsOptions?.unsungColor ?? "");
                return raw === "" ? "auto" : raw;
            }
            roles: root.colorPaletteRoles
            onPicked: key => root.optionPatched({ unsungColor: key === "auto" ? "" : key })
        }

        ColorSwatchGroup {
            label: qsTr("Inactive Line")
            activeKey: {
                const raw = String(root.lyricsOptions?.inactiveColor ?? "");
                return raw === "" ? "auto" : raw;
            }
            roles: root.colorPaletteRoles
            onPicked: key => root.optionPatched({ inactiveColor: key === "auto" ? "" : key })
        }
    }

    // 5. Karaoke & Effects
    SectionBox {
        StyledText {
            text: qsTr("Effects")
            font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
            color: Colours.palette.onSurfaceVariant
        }

        SwitchRow {
            label: qsTr("Word lift")
            checked: Boolean(root.lyricsOptions?.wordLift ?? true)
            onToggled: state => root.optionPatched({ wordLift: state })
        }

        SwitchRow {
            label: qsTr("Depth blur")
            checked: Boolean(root.lyricsOptions?.depthBlur ?? true)
            onToggled: state => root.optionPatched({ depthBlur: state })
        }

        SwitchRow {
            label: qsTr("Fade edges")
            checked: Boolean(root.lyricsOptions?.fadeEdges ?? true)
            onToggled: state => root.optionPatched({ fadeEdges: state })
        }

        SwitchRow {
            label: qsTr("Instrumental dots")
            checked: Boolean(root.lyricsOptions?.showInstrumentalDots ?? true)
            onToggled: state => root.optionPatched({ showInstrumentalDots: state })
        }

        SwitchRow {
            label: qsTr("Backing vocals")
            checked: Boolean(root.lyricsOptions?.showBackingVocals ?? true)
            onToggled: state => root.optionPatched({ showBackingVocals: state })
        }

        SwitchRow {
            label: qsTr("Duet alignment")
            checked: Boolean(root.lyricsOptions?.duetOppositeAlign ?? true)
            onToggled: state => root.optionPatched({ duetOppositeAlign: state })
        }

        SwitchRow {
            label: qsTr("Drop shadow")
            checked: root.shadowEnabled
            onToggled: state => root.shadowToggled(state)
        }

        SwitchRow {
            label: qsTr("Invert colors")
            checked: root.invertColors
            onToggled: state => root.invertColorsToggled(state)
        }

        ChipGroup {
            label: qsTr("Secondary Text")
            activeKey: String(root.lyricsOptions?.secondaryTextMode ?? "auto")
            items: [
                { key: "off", label: qsTr("Off") },
                { key: "auto", label: qsTr("Auto") },
                { key: "translation", label: qsTr("Translation") },
                { key: "romanization", label: qsTr("Romanized") }
            ]
            onPicked: key => root.optionPatched({ secondaryTextMode: key })
        }

        StudioSliderRow {
            readonly property real curGlow: (root.lyricsOptions?.glowStrength !== undefined)
                ? Number(root.lyricsOptions.glowStrength)
                : root.defaultGlowForStyle(root.lyricsStyle)

            label: qsTr("Glow")
            value: curGlow
            minVal: 0
            maxVal: 1
            step: 0.05
            defaultVal: root.defaultGlowForStyle(root.lyricsStyle)
            hasDefault: true
            valueText: Math.round(curGlow * 100) + "%"
            onValueEdited: v => root.optionPatched({ glowStrength: Math.round(v * 20) / 20 })
        }
    }

    // 6. Lyrics Source & Sync (Collapsible)
    SectionBox {
        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            StyledRect {
                Layout.fillWidth: true
                implicitHeight: 32
                radius: root.Tokens.rounding.medium
                color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: root.Tokens.padding.extraSmall
                    anchors.rightMargin: root.Tokens.padding.extraSmall
                    spacing: root.Tokens.spacing.small

                    MaterialIcon {
                        text: "lyrics"
                        fontStyle: root.Tokens.font.icon.small
                        color: Colours.palette.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: {
                            const src = Lyrics.hasLyrics
                                ? root.backendDisplayName(Lyrics.backend)
                                : (Lyrics.loading ? qsTr("Searching...") : qsTr("No lyrics"));
                            return Lyrics.trackTitle !== "" ? `${src} · ${Lyrics.trackTitle}` : src;
                        }
                        font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                        color: Colours.palette.onSurface
                        elide: Text.ElideRight
                    }

                    StyledRect {
                        visible: Lyrics.hasLyrics
                        implicitWidth: Math.round(headerSyncTxt.implicitWidth + 10)
                        implicitHeight: 18
                        radius: root.Tokens.rounding.full
                        color: Lyrics.isWordSynced ? Colours.palette.primaryContainer : Colours.palette.secondaryContainer

                        StyledText {
                            id: headerSyncTxt

                            anchors.centerIn: parent
                            text: Lyrics.isWordSynced ? qsTr("WORD") : qsTr("SYNCED")
                            font.family: root.Tokens.font.label.small.family
                            font.pointSize: Math.max(7, root.Tokens.font.label.small.pointSize - 2)
                            font.weight: Font.Bold
                            color: Lyrics.isWordSynced ? Colours.palette.onPrimaryContainer : Colours.palette.onSecondaryContainer
                        }
                    }

                    MaterialIcon {
                        text: root.sourceExpanded ? "expand_less" : "expand_more"
                        fontStyle: root.Tokens.font.icon.small
                        color: Colours.palette.onSurfaceVariant
                    }
                }

                StateLayer {
                    radius: root.Tokens.rounding.medium
                    onClicked: root.sourceExpanded = !root.sourceExpanded
                }
            }

            IconButton {
                icon: "refresh"
                type: IconButton.Text
                isRound: true
                padding: root.Tokens.padding.extraSmall + 2
                font: root.Tokens.font.icon.small
                disabled: Lyrics.trackTitle === "" && Lyrics.trackArtist === ""
                onClicked: Lyrics.refresh()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Offset: %1 ms").arg(Math.round(Lyrics.offset * 1000))
                font: root.Tokens.font.mono.builders.small.weight(Font.Medium).build()
                color: Colours.palette.onSurfaceVariant
            }

            IconButton {
                icon: "restart_alt"
                type: IconButton.Text
                isRound: true
                padding: root.Tokens.padding.extraSmall + 2
                font: root.Tokens.font.icon.small
                visible: Math.abs(Lyrics.offset) > 0.001
                onClicked: Lyrics.offset = 0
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
                onClicked: Lyrics.offset = Math.round((Lyrics.offset - 0.1) * 100) / 100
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
                onClicked: Lyrics.offset = Math.round((Lyrics.offset + 0.1) * 100) / 100
            }
        }

        ColumnLayout {
            visible: root.sourceExpanded
            Layout.fillWidth: true
            spacing: root.Tokens.spacing.extraSmall

            StyledRect {
                Layout.fillWidth: true
                implicitHeight: 32
                radius: root.Tokens.rounding.medium
                color: !Lyrics.manualSource ? Colours.palette.secondaryContainer : Colours.tPalette.surfaceContainerHigh

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: root.Tokens.padding.small
                    anchors.rightMargin: root.Tokens.padding.small
                    spacing: root.Tokens.spacing.small

                    MaterialIcon {
                        text: "auto_awesome"
                        fontStyle: root.Tokens.font.icon.small
                        color: !Lyrics.manualSource ? Colours.palette.onSecondaryContainer : Colours.palette.onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Automatic")
                        font: root.Tokens.font.label.builders.small.weight(!Lyrics.manualSource ? Font.DemiBold : Font.Medium).build()
                        color: !Lyrics.manualSource ? Colours.palette.onSecondaryContainer : Colours.palette.onSurface
                    }

                    MaterialIcon {
                        visible: !Lyrics.manualSource
                        text: "check"
                        fontStyle: root.Tokens.font.icon.small
                        color: Colours.palette.onSecondaryContainer
                    }
                }

                StateLayer {
                    radius: root.Tokens.rounding.medium
                    onClicked: Lyrics.selectProvider(LyricsBackend.Auto)
                }
            }

            Repeater {
                model: Lyrics.providerStates

                delegate: StyledRect {
                    id: provRow

                    required property var modelData
                    readonly property bool isSelected: Lyrics.manualSource && Lyrics.backend === modelData.backend
                    readonly property bool isCurrentActive: modelData.active
                    readonly property bool isReady: modelData.status === "ready"
                    readonly property bool isLoading: modelData.status === "loading"

                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: root.Tokens.rounding.medium
                    color: isSelected ? Colours.palette.primaryContainer : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.Tokens.padding.small
                        anchors.rightMargin: root.Tokens.padding.small
                        spacing: root.Tokens.spacing.small

                        Rectangle {
                            width: 10
                            height: 10
                            radius: 5
                            color: provRow.isCurrentActive ? Colours.palette.primary : Colours.tPalette.surfaceContainerHighest
                        }

                        StyledText {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: provRow.modelData.label
                            font: root.Tokens.font.label.builders.small.weight(provRow.isCurrentActive ? Font.DemiBold : Font.Medium).build()
                            color: (provRow.isReady || provRow.isLoading) ? Colours.palette.onSurface : Colours.palette.onSurfaceVariant
                            opacity: (provRow.isReady || provRow.isLoading) ? 1.0 : 0.6
                            elide: Text.ElideRight
                        }

                        MaterialIcon {
                            visible: Boolean(provRow.modelData.hasTranslation || provRow.modelData.hasRomanization)
                            text: "translate"
                            fontStyle: root.Tokens.font.icon.small
                            color: Colours.palette.onSurfaceVariant
                        }

                        StyledRect {
                            visible: provRow.isReady || provRow.isLoading || provRow.modelData.status === "not_found" || provRow.modelData.status === "error"
                            implicitWidth: Math.round(badgeTxt.implicitWidth + 10)
                            implicitHeight: 18
                            radius: root.Tokens.rounding.full
                            color: {
                                if (!provRow.isReady)
                                    return "transparent";
                                return provRow.modelData.syncType === "word"
                                    ? Colours.palette.primaryContainer
                                    : Colours.palette.secondaryContainer;
                            }

                            StyledText {
                                id: badgeTxt

                                anchors.centerIn: parent
                                text: {
                                    if (provRow.isLoading)
                                        return qsTr("Loading");
                                    if (provRow.modelData.status === "error")
                                        return qsTr("Error");
                                    if (!provRow.isReady)
                                        return qsTr("None");
                                    return provRow.modelData.syncType === "word"
                                        ? qsTr("WORD")
                                        : qsTr("SYNCED");
                                }
                                font.family: root.Tokens.font.label.small.family
                                font.pointSize: Math.max(7, root.Tokens.font.label.small.pointSize - 2)
                                font.weight: provRow.isReady ? Font.Bold : Font.Normal
                                color: {
                                    if (!provRow.isReady)
                                        return Colours.palette.onSurfaceVariant;
                                    return provRow.modelData.syncType === "word"
                                        ? Colours.palette.onPrimaryContainer
                                        : Colours.palette.onSecondaryContainer;
                                }
                            }
                        }
                    }

                    StateLayer {
                        radius: provRow.radius
                        onClicked: Lyrics.selectProvider(provRow.modelData.backend)
                    }
                }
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
                        width: 20
                        height: 20
                        radius: 10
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
