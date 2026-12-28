pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    required property var bar
    required property Brightness.Monitor monitor
    property color colour: Colours.palette.primary
    property string titleOverride: ""
    property string iconOverride: ""

    readonly property string windowTitle: {
        if (root.titleOverride !== "")
            return root.titleOverride;
        const title = Hypr.activeToplevel?.title;
        if (!title)
            return Tr.trCtx("Desktop", "shown when no window is focused");
        if (Config.bar.activeWindow.compact) {
            // " - " (standard hyphen), " — " (em dash), " – " (en dash)
            const parts = title.split(/\s+[\-\u2013\u2014]\s+/);
            if (parts.length > 1)
                return parts[parts.length - 1].trim();
        }
        return title;
    }

    property bool animateTitleChange: true

    readonly property var ownerInfo: {
        let prev = root;
        let p = root.parent;
        while (p) {
            if (p === bar.sections[0] || p === bar.sections[1] || p === bar.sections[2])
                return { section: p, wrapper: prev };
            prev = p;
            p = p.parent;
        }
        return { section: bar.sections[1], wrapper: root.parent };
    }

    function sectionHasContent(section: var, horizontal: bool): bool {
        if (!section || section.count <= 0)
            return false;
        for (let i = 0; i < section.count; i++) {
            const child = section.itemAt(i);
            if (child && child.visible && (horizontal ? child.width > 0 : child.height > 0))
                return true;
        }
        return false;
    }

    function nonSelfSiblingsSize(section: var, selfWrapper: var, horizontal: bool): real {
        if (!section)
            return 0;
        let total = 0;
        let visibleCount = 0;
        for (let i = 0; i < section.count; i++) {
            const child = section.itemAt(i);
            if (!child || !child.visible)
                continue;
            visibleCount++;
            if (child === selfWrapper)
                continue;
            total += horizontal ? child.width : child.height;
        }
        return total + Math.max(0, visibleCount - 1) * bar.spacing;
    }

    readonly property int maxSize: {
        const horizontal = bar.isHorizontal;
        // Overlay clones (e.g. Power Hub header) are not mounted inside bar sections.
        if (root.titleOverride !== "")
            return Math.max(120, Math.floor((horizontal ? bar.width : bar.height) * 0.4));

        void bar._entriesVersion;
        const start = bar.sections[0];
        const center = bar.sections[1];
        const end = bar.sections[2];
        const owner = root.ownerInfo.section;
        const selfWrapper = root.ownerInfo.wrapper;
        const siblings = root.nonSelfSiblingsSize(owner, selfWrapper, horizontal);
        const edgePad = bar.vPadding ?? Tokens.padding.large;

        const startBounds = typeof bar.sectionContentBounds === "function" ? bar.sectionContentBounds(start) : { valid: root.sectionHasContent(start, horizontal), start: horizontal ? start.x : start.y, end: horizontal ? (start.x + start.width) : (start.y + start.height) };
        const centerBounds = typeof bar.sectionContentBounds === "function" ? bar.sectionContentBounds(center) : { valid: root.sectionHasContent(center, horizontal), start: horizontal ? center.x : center.y, end: horizontal ? (center.x + center.width) : (center.y + center.height) };
        const endBounds = typeof bar.sectionContentBounds === "function" ? bar.sectionContentBounds(end) : { valid: root.sectionHasContent(end, horizontal), start: horizontal ? end.x : end.y, end: horizontal ? (end.x + end.width) : (end.y + end.height) };

        if (horizontal) {
            if (owner === center) {
                const availLeft = bar.width / 2 - (startBounds.valid ? startBounds.end : edgePad);
                const availRight = (endBounds.valid ? endBounds.start : (bar.width - edgePad)) - bar.width / 2;
                const availCenter = 2 * Math.min(availLeft, availRight) - bar.spacing * 2 - siblings;
                return Math.max(40, Math.floor(availCenter));
            }

            const inlineNotchActive = Config.bar.position === "top"
                && Config.notch.enabled
                && !(bar.hasNotchEntry ?? false)
                && (Config.notch.placement ?? "auto") !== "below";
            const notchHalfCorridor = Math.min(220, Math.floor(bar.width * 0.18));

            const hasCenter = centerBounds.valid;
            const hasStart = startBounds.valid;
            const hasEnd = endBounds.valid;

            if (owner === start) {
                const startOrigin = edgePad;
                const endLimit = hasEnd ? (endBounds.start - bar.spacing) : (bar.width - edgePad);
                let centerLimit = bar.width - edgePad;
                if (hasCenter)
                    centerLimit = centerBounds.start - bar.spacing;
                else if (inlineNotchActive)
                    centerLimit = bar.width / 2 - notchHalfCorridor;
                const rightLimit = Math.min(endLimit, centerLimit, bar.width - edgePad);
                return Math.max(40, Math.floor(rightLimit - startOrigin - siblings));
            }

            if (owner === end) {
                const endRightEdge = bar.width - edgePad;
                const startLimit = hasStart ? (startBounds.end + bar.spacing) : edgePad;
                let centerLimit = edgePad;
                if (hasCenter)
                    centerLimit = centerBounds.end + bar.spacing;
                else if (inlineNotchActive)
                    centerLimit = bar.width / 2 + notchHalfCorridor;
                const leftLimit = Math.max(startLimit, centerLimit, edgePad);
                return Math.max(40, Math.floor(endRightEdge - leftLimit - siblings));
            }

            return 40;
        } else {
            if (owner === center) {
                const availTop = bar.height / 2 - (startBounds.valid ? startBounds.end : edgePad);
                const availBottom = (endBounds.valid ? endBounds.start : (bar.height - edgePad)) - bar.height / 2;
                const availCenter = 2 * Math.min(availTop, availBottom) - bar.spacing * 2 - siblings;
                return Math.max(40, Math.floor(availCenter));
            }

            const hasCenter = centerBounds.valid;
            const hasStart = startBounds.valid;
            const hasEnd = endBounds.valid;

            if (owner === start) {
                const startOrigin = edgePad;
                const endLimit = hasEnd ? (endBounds.start - bar.spacing) : (bar.height - edgePad);
                const centerLimit = hasCenter ? (centerBounds.start - bar.spacing) : (bar.height - edgePad);
                const bottomLimit = Math.min(endLimit, centerLimit, bar.height - edgePad);
                return Math.max(40, Math.floor(bottomLimit - startOrigin - siblings));
            }

            if (owner === end) {
                const endBottomEdge = bar.height - edgePad;
                const startLimit = hasStart ? (startBounds.end + bar.spacing) : edgePad;
                const centerLimit = hasCenter ? (centerBounds.end + bar.spacing) : edgePad;
                const topLimit = Math.max(startLimit, centerLimit, edgePad);
                return Math.max(40, Math.floor(endBottomEdge - topLimit - siblings));
            }

            return 40;
        }
    }
    property Title current: text1

    function levenshteinGreaterThan(first: string, second: string, threshold: int): bool {
        if (Math.abs(first.length - second.length) > threshold)
            return true;
        if (first === second)
            return false;

        const rows = first.length;
        const columns = second.length;
        const beyond = threshold + 1;

        let previous = new Array(columns + 1).fill(beyond);
        let current = new Array(columns + 1).fill(beyond);

        for (let j = 0; j <= Math.min(columns, threshold); j++)
            previous[j] = j;

        for (let i = 1; i <= rows; i++) {
            const start = Math.max(1, i - threshold);
            const end = Math.min(columns, i + threshold);

            current[0] = Math.min(i, beyond);
            if (start > 1)
                current[start - 1] = beyond;

            let minDistance = current[0];

            for (let j = start; j <= end; j++) {
                const substitutionCost = first[i - 1] === second[j - 1] ? 0 : 1;
                current[j] = Math.min(current[j - 1] + 1, previous[j] + 1, previous[j - 1] + substitutionCost);
                minDistance = Math.min(minDistance, current[j]);
            }

            if (minDistance > threshold)
                return true;

            if (end < columns)
                current[end + 1] = beyond;

            const swap = previous;
            previous = current;
            current = swap;
        }

        return previous[columns] > threshold;
    }

    clip: true
    implicitWidth: bar.isHorizontal ? (icon.implicitWidth + current.width + current.anchors.leftMargin) : Math.max(icon.implicitWidth, current.width)
    implicitHeight: bar.isHorizontal ? Math.max(icon.implicitHeight, current.height) : (icon.implicitHeight + current.height + current.anchors.topMargin)

    Loader {
        anchors.fill: parent
        active: root.titleOverride === "" && !Config.bar.activeWindow.showOnHover

        sourceComponent: MouseArea {
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onPositionChanged: {
                const popouts = root.bar.popouts;
                if (popouts.hasCurrent && popouts.currentName !== "activewindow")
                    popouts.hasCurrent = false;
            }
            onClicked: {
                const popouts = root.bar.popouts;
                if (popouts.hasCurrent) {
                    popouts.hasCurrent = false;
                } else if (Hypr.activeToplevel) {
                    if (typeof bar.sectionIdFor === "function" && root.ownerInfo.wrapper)
                        popouts.currentSection = bar.sectionIdFor(root.ownerInfo.wrapper);
                    popouts.currentName = "activewindow";
                    popouts.currentCenter = bar.isHorizontal ? root.mapToItem(null, root.implicitWidth / 2, 0).x : root.mapToItem(null, 0, root.implicitHeight / 2).y;
                    popouts.hasCurrent = true;
                }
            }
        }
    }

    MaterialIcon {
        id: icon

        renderType: root.iconOverride !== "" ? Text.CurveRendering : Text.NativeRendering

        anchors.horizontalCenter: bar.isHorizontal ? undefined : parent.horizontalCenter
        anchors.verticalCenter: bar.isHorizontal ? parent.verticalCenter : undefined

        animate: true
        text: root.iconOverride !== "" ? root.iconOverride : Icons.getAppCategoryIcon(Hypr.activeToplevel?.lastIpcObject.class, "desktop_windows")
        color: root.colour
    }

    Title {
        id: text1
    }

    Title {
        id: text2
    }

    TextMetrics {
        id: metrics

        text: root.windowTitle
        font: root.Tokens.font.body.builders.small.letterSpacing(1.4).build()
        elide: Qt.ElideRight
        elideWidth: Math.max(0, root.maxSize - (bar.isHorizontal ? icon.implicitWidth : icon.implicitHeight) - root.Tokens.spacing.small)

        onTextChanged: {
            root.animateTitleChange = root.levenshteinGreaterThan(root.current.text, elidedText, 2);
            const next = root.current === text1 ? text2 : text1;
            next.text = elidedText;
            root.current = next;
        }
        onElideWidthChanged: root.current.text = elidedText
    }

    Behavior on implicitHeight {
        enabled: !bar.isHorizontal

        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on implicitWidth {
        enabled: bar.isHorizontal

        Anim {
            type: Anim.DefaultSpatial
        }
    }

    component Title: Item {
        id: textContainer

        property alias text: styledText.text

        width: bar.isHorizontal ? styledText.implicitWidth : styledText.implicitHeight
        height: bar.isHorizontal ? styledText.implicitHeight : styledText.implicitWidth

        anchors.horizontalCenter: bar.isHorizontal ? undefined : icon.horizontalCenter
        anchors.verticalCenter: bar.isHorizontal ? icon.verticalCenter : undefined
        anchors.top: bar.isHorizontal ? undefined : icon.bottom
        anchors.topMargin: bar.isHorizontal ? 0 : Tokens.spacing.small
        anchors.left: bar.isHorizontal ? icon.right : undefined
        anchors.leftMargin: bar.isHorizontal ? Tokens.spacing.small : 0

        // Custom Title component does not have font/color directly, StyledText child does
        opacity: root.current === this ? 1 : 0

        StyledText {
            id: styledText

            anchors.centerIn: parent

            font.pointSize: metrics.font.pointSize
            font.family: metrics.font.family
            color: root.colour

            rotation: bar.isHorizontal ? 0 : (root.Config.bar.activeWindow.inverted ? 270 : 90)
        }

        Behavior on opacity {
            enabled: root.animateTitleChange

            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
