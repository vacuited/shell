pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.services
import qs.modules.bar.components
import qs.modules.bar.popouts as BarPopouts
import qs.modules.bar.components.workspaces

Item {
    id: root

    required property ShellScreen screen
    Config.screen: screen.name
    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen
    readonly property bool isIslands: GlobalConfig.appearance.islands
    readonly property string islandMode: GlobalConfig.appearance.islandMode
    readonly property bool isSectionIslands: isIslands && islandMode === "sections"
    readonly property bool isWidgetIslands: isIslands && islandMode === "widgets"
    readonly property int islandPad: Math.max(0, GlobalConfig.appearance.islandBarPadding)
    readonly property int sectionCapPad: isIslands ? Math.max(islandPad, Tokens.padding.small) : Tokens.padding.large
    readonly property int vPadding: isWidgetIslands ? islandPad : (isIslands ? sectionCapPad : Tokens.padding.large)

    readonly property bool isHorizontal: Config.bar.position === "top" || Config.bar.position === "bottom"

    readonly property real spacing: isWidgetIslands ? (Math.max(2, GlobalConfig.appearance.islandWidgetGap) + islandPad * 2) : Tokens.spacing.medium

    property real dynamicNotchWidth: 0
    property bool autoInlineNotchActive: false
    property bool dashboardYielding: false
    property real dashboardYieldLeft: 0
    property real dashboardYieldRight: 0
    property real dashboardRetractDist: 0
    readonly property bool notchUsesDynamicAnchor: Config.bar.position === "top" && Config.notch.enabled && !fullscreen
    readonly property int notchSlotInset: isWidgetIslands ? (islandPad * 2) : 0
    readonly property real effectiveDynamicNotchSlotWidth: dynamicNotchWidth > 0 ? Math.max(24, Math.round(dynamicNotchWidth) - notchSlotInset) : 0

    readonly property list<EntrySection> sections: [startSection, centerSection, endSection]
    readonly property alias startSection: startSection
    readonly property alias centerSection: centerSection
    readonly property alias endSection: endSection
    property int _entriesVersion: 0

    // Live taskbar direct-manipulation drag preview & settle state
    property var editPreview: null
    property bool editAnimSiblings: false
    property string settleEntryId: ""
    property real settleAxis: 0
    property real settleCross: 0
    property real settleScale: 1.0

    function playDropSettle(compId: string, deltaAxis: real, deltaCross: real, fromScale: real): void {
        dropSettleAnim.stop();
        if (!compId) {
            root.settleEntryId = "";
            root.settleAxis = 0;
            root.settleCross = 0;
            root.settleScale = 1.0;
            return;
        }
        root.settleEntryId = compId;
        root.settleAxis = deltaAxis;
        root.settleCross = deltaCross;
        root.settleScale = fromScale;
        if (Math.abs(deltaAxis) < 0.5 && Math.abs(deltaCross) < 0.5 && Math.abs(fromScale - 1.0) < 0.01) {
            root.settleEntryId = "";
            root.settleAxis = 0;
            root.settleCross = 0;
            root.settleScale = 1.0;
            return;
        }
        dropSettleAnim.restart();
    }

    function clearEditPreview(): void {
        dropSettleAnim.stop();
        root.editAnimSiblings = false;
        root.editPreview = null;
        root.settleEntryId = "";
        root.settleAxis = 0;
        root.settleCross = 0;
        root.settleScale = 1.0;
    }

    readonly property var liftedVisualRect: {
        const p = root.editPreview;
        if (!p || !p.active || p.removing)
            return { valid: false, x: 0, y: 0, width: 0, height: 0 };
        if (p.sourceType === "bar") {
            const sec = p.sourceSection === "start" ? startSection
                : (p.sourceSection === "center" ? centerSection
                    : (p.sourceSection === "end" ? endSection : null));
            if (!sec)
                return { valid: false, x: 0, y: 0, width: 0, height: 0 };
            const w = sec.itemAt(p.sourceRepeaterIndex);
            if (!w || !w.visible || w.width <= 0 || w.height <= 0)
                return { valid: false, x: 0, y: 0, width: 0, height: 0 };
            return {
                valid: true,
                x: sec.x + w.x + (w.visualOffsetX ?? 0),
                y: sec.y + w.y + (w.visualOffsetY ?? 0),
                width: w.width,
                height: w.height
            };
        }
        return { valid: false, x: 0, y: 0, width: 0, height: 0 };
    }

    function computeEditShiftAxis(secKey: string, repIdx: int, isAutoNotch: bool): real {
        const p = root.editPreview;
        if (!p || !p.active)
            return 0;
        const isDragged = isAutoNotch
            ? (p.sourceType === "autoNotch")
            : (p.sourceType === "bar" && p.sourceSection === secKey && repIdx === p.sourceRepeaterIndex);
        if (isDragged)
            return p.removing ? 0 : (p.dragDeltaAxis ?? 0);

        const stride = (p.targetSlotSize ?? 0) + root.spacing;
        if (stride <= 0)
            return 0;

        const sameSrc = (p.sourceType === "bar" && p.sourceSection === secKey)
            || (p.sourceType === "autoNotch" && secKey === "center");
        const srcR = p.sourceType === "autoNotch" ? centerSection.count : p.sourceRepeaterIndex;
        const sameDst = !p.removing && p.targetSection === secKey;
        const dstR = p.targetRepeaterSlot;

        if (sameSrc && sameDst) {
            if (repIdx < srcR && repIdx >= dstR)
                return stride;
            if (repIdx > srcR && repIdx < dstR)
                return -stride;
            return 0;
        }
        if (sameSrc && !sameDst) {
            if (secKey === "start")
                return repIdx > srcR ? -stride : 0;
            if (secKey === "end")
                return repIdx < srcR ? stride : 0;
            if (secKey === "center")
                return repIdx < srcR ? (stride * 0.5) : (-stride * 0.5);
            return 0;
        }
        if (!sameSrc && sameDst) {
            if (secKey === "start")
                return repIdx >= dstR ? stride : 0;
            if (secKey === "end")
                return repIdx < dstR ? -stride : 0;
            if (secKey === "center")
                return repIdx < dstR ? (-stride * 0.5) : (stride * 0.5);
            return 0;
        }
        return 0;
    }

    readonly property var editSlotRect: ({
        visible: editSlotPill.visible,
        x: editSlotPill.x,
        y: editSlotPill.y,
        width: editSlotPill.width,
        height: editSlotPill.height
    })

    StyledRect {
        id: editSlotPill

        readonly property var ep: root.editPreview
        readonly property bool active: Boolean(ep && ep.active && !ep.canceling && !ep.removing && ep.targetSection !== "" && (ep.slotAxisSize ?? 0) > 0)
        readonly property real slotCrossSize: Math.max(24, (root.isHorizontal ? root.height : root.width) - (root.isWidgetIslands ? 0 : 8))
        readonly property real slotMainSize: ep ? Math.max(24, ep.slotAxisSize ?? 0) : 0
        readonly property real slotStart: ep ? Math.max(4, Math.min((root.isHorizontal ? root.width : root.height) - slotMainSize - 4, ep.slotAxisStart ?? 0)) : 0
        property bool positioned: false

        onActiveChanged: {
            if (active) {
                positioned = false;
                Qt.callLater(() => {
                    if (editSlotPill.active)
                        editSlotPill.positioned = true;
                });
            } else {
                positioned = false;
            }
        }

        z: -1
        visible: active
        opacity: visible ? 1.0 : 0.0
        x: Math.round(root.isHorizontal ? slotStart : ((root.width - slotCrossSize) * 0.5))
        y: Math.round(root.isHorizontal ? ((root.height - slotCrossSize) * 0.5) : slotStart)
        width: Math.round(root.isHorizontal ? slotMainSize : slotCrossSize)
        height: Math.round(root.isHorizontal ? slotCrossSize : slotMainSize)
        radius: root.Tokens.rounding.full
        color: Qt.alpha(Colours.palette.primaryContainer, 0.36)

        Behavior on x {
            enabled: editSlotPill.visible && editSlotPill.positioned
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on y {
            enabled: editSlotPill.visible && editSlotPill.positioned
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on width {
            enabled: editSlotPill.visible && editSlotPill.positioned
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on height {
            enabled: editSlotPill.visible && editSlotPill.positioned
            Anim {
                type: Anim.FastSpatial
            }
        }

        StyledRect {
            anchors.centerIn: parent
            width: root.isHorizontal ? Math.min(20, Math.max(8, parent.width - 20)) : 4
            height: root.isHorizontal ? 4 : Math.min(20, Math.max(8, parent.height - 20))
            radius: root.Tokens.rounding.full
            color: Colours.palette.primary
        }
    }

    ParallelAnimation {
        id: dropSettleAnim

        Anim {
            target: root
            property: "settleAxis"
            to: 0
            type: Anim.FastSpatial
        }

        Anim {
            target: root
            property: "settleCross"
            to: 0
            type: Anim.FastSpatial
        }

        Anim {
            target: root
            property: "settleScale"
            to: 1.0
            type: Anim.FastSpatial
        }

        onFinished: {
            root.settleEntryId = "";
            root.settleAxis = 0;
            root.settleCross = 0;
            root.settleScale = 1.0;
        }
    }

    readonly property bool hasNotchEntry: {
        void root._entriesVersion;
        if (!Config.notch.enabled)
            return false;
        const lists = [
            Config.bar.entries.start.values,
            Config.bar.entries.center.values,
            Config.bar.entries.end.values
        ];
        for (const list of lists) {
            if (!list)
                continue;
            for (let i = 0; i < list.length; i++) {
                const e = list[i];
                if (e && e.id === "notch" && e.enabled)
                    return true;
            }
        }
        return false;
    }

    readonly property string explicitNotchSection: {
        void root._entriesVersion;
        if (!Config.notch.enabled)
            return "";
        const pairs = [
            { name: "start", list: Config.bar.entries.start.values },
            { name: "center", list: Config.bar.entries.center.values },
            { name: "end", list: Config.bar.entries.end.values }
        ];
        for (let p = 0; p < pairs.length; p++) {
            const list = pairs[p].list;
            if (!list)
                continue;
            for (let i = 0; i < list.length; i++) {
                const e = list[i];
                if (e && e.id === "notch" && e.enabled)
                    return pairs[p].name;
            }
        }
        return "";
    }

    readonly property Item explicitNotchAnchorItem: {
        void root._entriesVersion;
        for (let s = 0; s < root.sections.length; s++) {
            const section = root.sections[s];
            if (!section)
                continue;
            for (let i = 0; i < section.count; i++) {
                const wrapper = section.itemAt(i) as EntryWrapper;
                if (wrapper && wrapper.entryId === "notch" && wrapper.visible)
                    return wrapper;
            }
        }
        return null;
    }

    readonly property Item autoNotchAnchorItem: centerSection.autoNotchItem

    readonly property Item activeNotchAnchorItem: hasNotchEntry
        ? (notchUsesDynamicAnchor ? explicitNotchAnchorItem : null)
        : (autoNotchAnchorItem && autoNotchAnchorItem.visible ? autoNotchAnchorItem : null)

    function nonNotchSectionSize(section: EntrySection): real {
        if (!section)
            return 0;
        let total = 0;
        let count = 0;
        for (let i = 0; i < section.count; i++) {
            const w = section.itemAt(i) as EntryWrapper;
            if (!w || !w.visible || w.entryId === "spacer" || w.entryId === "notch")
                continue;
            const sz = root.isHorizontal ? w.implicitWidth : w.implicitHeight;
            if (sz > 0) {
                total += sz;
                count++;
            }
        }
        return total + Math.max(0, count - 1) * root.spacing;
    }

    readonly property real startNonNotchWidth: {
        void root._entriesVersion;
        return root.nonNotchSectionSize(startSection);
    }

    readonly property real centerNonNotchWidth: {
        void root._entriesVersion;
        return root.nonNotchSectionSize(centerSection);
    }

    readonly property real endNonNotchWidth: {
        void root._entriesVersion;
        return root.nonNotchSectionSize(endSection);
    }

    readonly property bool hasNonNotchCenterEntries: {
        void root._entriesVersion;
        for (let i = 0; i < centerSection.count; i++) {
            const w = centerSection.itemAt(i) as EntryWrapper;
            if (!w || !w.visible || w.entryId === "spacer" || w.entryId === "notch")
                continue;
            const sz = root.isHorizontal ? w.implicitWidth : w.implicitHeight;
            if (sz > 0)
                return true;
        }
        return false;
    }

    function sectionContentBounds(section: EntrySection): var {
        if (!section)
            return { valid: false, start: 0, end: 0 };
        let minPos = 1e9;
        let maxPos = -1e9;
        let found = false;
        const secOff = root.isHorizontal ? section.x : section.y;
        for (let i = 0; i < section.count; i++) {
            const w = section.itemAt(i) as EntryWrapper;
            if (!w || !w.visible || w.entryId === "spacer")
                continue;
            const sz = root.isHorizontal ? w.width : w.height;
            if (sz <= 0)
                continue;
            const s = secOff + (root.isHorizontal ? w.x : w.y);
            minPos = Math.min(minPos, s);
            maxPos = Math.max(maxPos, s + sz);
            found = true;
        }
        if (section.autoNotchItem && section.autoNotchItem.visible) {
            const n = section.autoNotchItem;
            const sz = root.isHorizontal ? n.width : n.height;
            if (sz > 0) {
                const s = secOff + (root.isHorizontal ? n.x : n.y);
                minPos = Math.min(minPos, s);
                maxPos = Math.max(maxPos, s + sz);
                found = true;
            }
        }
        return found ? { valid: true, start: minPos, end: maxPos } : { valid: false, start: 0, end: 0 };
    }

    readonly property real startFlexSpan: {
        const totalSpan = root.isHorizontal ? root.width : root.height;
        const centerSpan = root.isHorizontal ? centerSection.implicitWidth : centerSection.implicitHeight;
        const endNat = root.isHorizontal ? endSection.implicitWidth : endSection.implicitHeight;
        const gap = root.spacing;
        const capClear = root.isIslands ? root.sectionCapPad : 0;
        let avail;
        if (centerSpan > 0)
            avail = Math.floor((totalSpan - centerSpan) * 0.5 - root.vPadding - gap - capClear);
        else if (startSection.hasSpacer && endSection.hasSpacer)
            avail = Math.floor(totalSpan * 0.5 - root.vPadding - gap * 0.5);
        else
            avail = Math.floor(totalSpan - root.vPadding * 2 - (endNat > 0 ? (endNat + gap) : 0));
        return Math.max(0, avail);
    }

    readonly property real endFlexSpan: {
        const totalSpan = root.isHorizontal ? root.width : root.height;
        const centerSpan = root.isHorizontal ? centerSection.implicitWidth : centerSection.implicitHeight;
        const startNat = root.isHorizontal ? startSection.implicitWidth : startSection.implicitHeight;
        const gap = root.spacing;
        const capClear = root.isIslands ? root.sectionCapPad : 0;
        let avail;
        if (centerSpan > 0)
            avail = Math.floor((totalSpan - centerSpan) * 0.5 - root.vPadding - gap - capClear);
        else if (startSection.hasSpacer && endSection.hasSpacer)
            avail = Math.floor(totalSpan * 0.5 - root.vPadding - gap * 0.5);
        else
            avail = Math.floor(totalSpan - root.vPadding * 2 - (startNat > 0 ? (startNat + gap) : 0));
        return Math.max(0, avail);
    }

    readonly property var widgetEntries: {
        void root._entriesVersion;
        const list = [];
        for (const section of root.sections) {
            if (!section)
                continue;
            for (let i = 0; i < section.count; i++) {
                const wrapper = section.itemAt(i) as EntryWrapper;
                if (wrapper && wrapper.entryId !== "spacer" && !(wrapper.entryId === "notch" && root.notchUsesDynamicAnchor))
                    list.push({ section: section, item: wrapper });
            }
        }
        return list;
    }

    readonly property var islandGroups: {
        void root._entriesVersion;
        const groups = [];
        for (let s = 0; s < root.sections.length; s++) {
            const section = root.sections[s];
            if (!section)
                continue;
            let run = [];
            for (let i = 0; i < section.count; i++) {
                const wrapper = section.itemAt(i) as EntryWrapper;
                if (!wrapper)
                    continue;
                const isBreak = wrapper.entryId === "spacer" || (wrapper.entryId === "notch" && root.notchUsesDynamicAnchor);
                if (isBreak) {
                    if (run.length > 0) {
                        groups.push({ section: section, items: run });
                        run = [];
                    }
                } else if (wrapper.visible) {
                    run.push(wrapper);
                }
            }
            if (run.length > 0)
                groups.push({ section: section, items: run });
        }
        return groups;
    }

    function entryAt(pos: real): EntryWrapper {
        const x = isHorizontal ? pos : width / 2;
        const y = isHorizontal ? height / 2 : pos;

        for (const section of root.sections) {
            const local = section.mapFromItem(root, x, y);
            const wrapper = section.childAt(local.x, local.y) as EntryWrapper;
            if (wrapper?.visible)
                return wrapper;
            if (root.isWidgetIslands) {
                const pad = root.islandPad;
                const axis = isHorizontal ? local.x : local.y;
                for (let i = 0; i < section.count; i++) {
                    const candidate = section.itemAt(i) as EntryWrapper;
                    if (!candidate || !candidate.visible || candidate.entryId === "spacer")
                        continue;
                    const start = isHorizontal ? candidate.x : candidate.y;
                    const size = isHorizontal ? candidate.width : candidate.height;
                    if (size > 0 && axis >= start - pad && axis <= start + size + pad)
                        return candidate;
                }
            }
        }
        return null;
    }

    function closeTray(): void {
        if (!Config.bar.tray.compact)
            return;

        for (const section of root.sections) {
            for (let i = 0; i < section.count; i++) {
                const wrapper = section.itemAt(i) as EntryWrapper;
                if (!wrapper)
                    continue;
                const tray = wrapper.item as Tray;
                if (tray)
                    tray.expanded = false;
            }
        }
    }

    function sectionIdFor(wrapper: EntryWrapper): string {
        if (wrapper.parent === startSection)
            return "start";
        if (wrapper.parent === centerSection)
            return "center";
        if (wrapper.parent === endSection)
            return "end";
        return "";
    }

    function checkPopout(pos: real): void {
        const ch = root.entryAt(pos);

        if (ch?.entryId !== "tray")
            closeTray();

        if (!ch) {
            if (popouts.hasCurrent && (popouts.currentName === "dockcontext" || popouts.currentName === "dockhover" || popouts.currentName === "activewindow" || (popouts.currentName === "notch" && Config.notch.expandMode === "click"))) return;
            popouts.hasCurrent = false;
            return;
        }

        const id = ch.entryId;
        const target = ch.item ?? ch;
        const top = isHorizontal ? target.mapToItem(root, 0, 0).x : target.mapToItem(root, 0, 0).y;
        const rimPad = isWidgetIslands ? islandPad : 0;
        popouts.currentSection = root.sectionIdFor(ch);

        if (id === "statusIcons" && Config.bar.popouts.statusIcons) {
            const items = (ch.item as StatusIcons).items;
            const icon = items.childAt(isHorizontal ? mapToItem(items, pos, 0).x : items.width / 2, isHorizontal ? items.height / 2 : mapToItem(items, 0, pos).y);
            if (icon) {
                popouts.currentName = icon.name;
                popouts.currentCenter = isHorizontal ? icon.mapToItem(null, icon.implicitWidth / 2, 0).x : icon.mapToItem(null, 0, icon.implicitHeight / 2).y;
                popouts.hasCurrent = true;
            } else {
                popouts.hasCurrent = false;
            }
        } else if (id === "tray" && Config.bar.popouts.tray && !screenState.sidebar) {
            const tray = ch.item as Tray;
            const mouseMap = mapToItem(tray.expandIcon, isHorizontal ? pos : root.width / 2, isHorizontal ? root.height / 2 : pos);
            if (!Config.bar.tray.compact || (tray.expanded && !tray.expandIcon.contains(mouseMap))) {
                const traySize = isHorizontal ? tray.layout.implicitWidth : tray.layout.implicitHeight;
                const index = (traySize > 0 && tray.items.count > 0)
                    ? Math.floor(((pos - top - tray.padding * 2 + tray.spacing) / traySize) * tray.items.count)
                    : -1;
                const trayItem = index >= 0 ? tray.items.itemAt(index) : null;
                if (trayItem) {
                    popouts.currentName = `traymenu${index}`;
                    popouts.currentCenter = isHorizontal ? trayItem.mapToItem(null, trayItem.implicitWidth / 2, 0).x : trayItem.mapToItem(null, 0, trayItem.implicitHeight / 2).y;
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
                tray.expanded = true;
            }
        } else if (id === "activeWindow" && Config.bar.popouts.activeWindow && Config.bar.activeWindow.showOnHover && Hypr.activeToplevel) {
            const item = ch.item as Item;
            if (item) {
                const relPos = pos - top;
                const inside = isHorizontal ? (relPos >= -rimPad && relPos <= item.implicitWidth + rimPad) : (relPos >= -rimPad && relPos <= item.implicitHeight + rimPad);
                if (inside) {
                    popouts.currentName = id.toLowerCase();
                    popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
            }
        } else if (id === "dock") {
            if (popouts.hasCurrent && (popouts.currentName === "dockcontext" || popouts.currentName === "activewindow")) return;
            
            const item = ch.item;
            if (item && typeof item.handleHover === "function") {
                const relPos = pos - top;
                item.handleHover(relPos, isHorizontal, popouts);
                return;
            }
            popouts.hasCurrent = false;
        } else if (id === "github") {
            const item = ch.item as Item;
            if (item) {
                const relPos = pos - top;
                const inside = isHorizontal ? (relPos >= -rimPad && relPos <= item.implicitWidth + rimPad) : (relPos >= -rimPad && relPos <= item.implicitHeight + rimPad);
                if (inside) {
                    popouts.currentName = "github";
                    popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
            }
        } else if (id === "spotify") {
            const item = ch.item as Item;
            if (item) {
                const relPos = pos - top;
                const inside = isHorizontal ? (relPos >= -rimPad && relPos <= item.implicitWidth + rimPad) : (relPos >= -rimPad && relPos <= item.implicitHeight + rimPad);
                if (inside) {
                    popouts.currentName = "spotify";
                    popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
            }
        } else if (id === "notch" && !root.notchUsesDynamicAnchor && Config.notch.expandMode !== "none") {
            if (Config.notch.expandMode === "click") {
                if (popouts.hasCurrent && popouts.currentName !== "notch")
                    popouts.hasCurrent = false;
            } else {
                const item = ch.item as Item;
                if (item) {
                    const relPos = pos - top;
                    const inside = isHorizontal ? (relPos >= -rimPad && relPos <= item.implicitWidth + rimPad) : (relPos >= -rimPad && relPos <= item.implicitHeight + rimPad);
                    if (inside) {
                        popouts.currentName = "notch";
                        popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                        popouts.hasCurrent = true;
                    } else {
                        popouts.hasCurrent = false;
                    }
                } else {
                    popouts.hasCurrent = false;
                }
            }
        } else if (id === "pomodoro" && (Config.bar.popouts.pomodoro ?? true)) {
            const item = ch.item as Item;
            if (item) {
                const relPos = pos - top;
                const inside = isHorizontal ? (relPos >= -rimPad && relPos <= item.implicitWidth + rimPad) : (relPos >= -rimPad && relPos <= item.implicitHeight + rimPad);
                if (inside) {
                    popouts.currentName = "pomodoro";
                    popouts.currentCenter = isHorizontal ? item.mapToItem(null, item.implicitWidth / 2, 0).x : (item.mapToItem(null, 0, item.implicitHeight / 2).y ?? 0);
                    popouts.hasCurrent = true;
                } else {
                    popouts.hasCurrent = false;
                }
            } else {
                popouts.hasCurrent = false;
            }
        } else {
            popouts.hasCurrent = false;
        }
    }

    function handleWheel(pos: real, angleDelta: point): void {
        const ch = root.entryAt(pos);
        if (ch?.entryId === "workspaces" && Config.bar.scrollActions.workspaces) {
            // Workspace scroll
            const mon = Hypr.monitorFor(screen);
            if (!mon || angleDelta.y === 0)
                return;

            const specialWs = Hypr.specialWorkspaceFor(mon)?.address;
            if (specialWs)
                Hypr.toggleSpecial(specialWs);
            else if (mon.activeWorkspace && (angleDelta.y < 0 || mon.activeWorkspace.address !== "1"))
                Hypr.focusWorkspace(`r${angleDelta.y > 0 ? "-" : "+"}1`);
        } else if ((isHorizontal ? pos < root.width / 2 : pos < root.height / 2) && Config.bar.scrollActions.volume) {
            // Volume scroll on top half
            if (angleDelta.y > 0)
                Audio.incrementVolume();
            else if (angleDelta.y < 0)
                Audio.decrementVolume();
        } else if (Config.bar.scrollActions.brightness) {
            // Brightness scroll on bottom half
            const monitor = Brightness.getMonitorForScreen(screen);
            if (angleDelta.y > 0)
                monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
            else if (angleDelta.y < 0)
                monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
        }
    }

    EntrySection {
        id: startSection

        sectionKey: "start"
        values: root.Config.bar.entries.start.values
        width: root.isHorizontal ? (startSection.hasSpacer ? Math.max(startSection.implicitWidth, root.startFlexSpan) : startSection.implicitWidth) : startSection.implicitWidth
        height: !root.isHorizontal ? (startSection.hasSpacer ? Math.max(startSection.implicitHeight, root.startFlexSpan) : startSection.implicitHeight) : startSection.implicitHeight
    }

    EntrySection {
        id: centerSection

        sectionKey: "center"
        includeAutoNotch: true
        values: root.Config.bar.entries.center.values
        width: centerSection.implicitWidth
        height: centerSection.implicitHeight
    }

    EntrySection {
        id: endSection

        sectionKey: "end"
        values: root.Config.bar.entries.end.values
        width: root.isHorizontal ? (endSection.hasSpacer ? Math.max(endSection.implicitWidth, root.endFlexSpan) : endSection.implicitWidth) : endSection.implicitWidth
        height: !root.isHorizontal ? (endSection.hasSpacer ? Math.max(endSection.implicitHeight, root.endFlexSpan) : endSection.implicitHeight) : endSection.implicitHeight
    }

    states: [
        State {
            name: "horizontal"
            when: root.isHorizontal

            AnchorChanges {
                target: startSection
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
            }
            AnchorChanges {
                target: centerSection
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
            }
            AnchorChanges {
                target: endSection
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
            }
            PropertyChanges {
                target: startSection
                anchors.leftMargin: root.vPadding
                anchors.topMargin: 0
            }
            PropertyChanges {
                target: endSection
                anchors.rightMargin: root.vPadding
                anchors.bottomMargin: 0
            }
        },
        State {
            name: "vertical"
            when: !root.isHorizontal

            AnchorChanges {
                target: startSection
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
            }
            AnchorChanges {
                target: centerSection
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
            }
            AnchorChanges {
                target: endSection
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
            }
            PropertyChanges {
                target: startSection
                anchors.topMargin: root.vPadding
                anchors.leftMargin: 0
            }
            PropertyChanges {
                target: endSection
                anchors.bottomMargin: root.vPadding
                anchors.rightMargin: 0
            }
        }
    ]

    component EntrySection: GridLayout {
        id: section

        required property string sectionKey
        required property var values
        property bool includeAutoNotch: false

        readonly property int count: repeater.count
        readonly property alias autoNotchItem: autoNotchAnchor
        readonly property bool holdsSettling: {
            void root._entriesVersion;
            if (root.settleEntryId === "")
                return false;
            const vals = section.values;
            if (!vals)
                return false;
            for (let i = 0; i < vals.length; i++) {
                if (vals[i] && vals[i].enabled && String(vals[i].id) === root.settleEntryId)
                    return true;
            }
            return section.includeAutoNotch && root.settleEntryId === "notch" && autoNotchAnchor.active;
        }
        readonly property bool hasSpacer: {
            void root._entriesVersion;
            const vals = section.values;
            if (!vals)
                return false;
            for (let i = 0; i < vals.length; i++) {
                if (vals[i] && vals[i].enabled && vals[i].id === "spacer")
                    return true;
            }
            return false;
        }

        z: {
            const p = root.editPreview;
            if (p && p.active && (p.sourceSection === section.sectionKey || (p.sourceType === "autoNotch" && section.sectionKey === "center")))
                return 20;
            if (section.holdsSettling)
                return 20;
            return 0;
        }

        function itemAt(index: int): Item {
            return repeater.itemAt(index);
        }

        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom

        columnSpacing: root.spacing
        rowSpacing: root.spacing

        Repeater {
            id: repeater

            model: ScriptModel {
                values: section.values.filter(e => e.enabled)
            }

            onCountChanged: root._entriesVersion++
            onItemAdded: root._entriesVersion++
            onItemRemoved: root._entriesVersion++

            delegate: EntryChooser {}
        }

        Item {
            id: autoNotchAnchor

            readonly property bool active: section.includeAutoNotch
                && root.isHorizontal
                && !root.hasNotchEntry
                && root.autoInlineNotchActive
                && root.effectiveDynamicNotchSlotWidth > 0

            readonly property bool isDraggedItem: Boolean(root.editPreview?.active && root.editPreview.sourceType === "autoNotch")
            readonly property bool isSettlingItem: root.settleEntryId === "notch" && !(root.editPreview?.active ?? false)
            readonly property bool editHidden: isDraggedItem && Boolean(root.editPreview?.removing)
            readonly property real targetEditShiftAxis: root.computeEditShiftAxis("center", section.count, true)
            readonly property real targetEditShiftCross: (isDraggedItem && !root.editPreview?.removing) ? (root.editPreview?.dragDeltaCross ?? 0) : 0
            property real animShiftAxis: targetEditShiftAxis
            property real animShiftCross: targetEditShiftCross
            readonly property real visualOffsetX: root.isHorizontal
                ? (isSettlingItem ? root.settleAxis : animShiftAxis)
                : (isSettlingItem ? root.settleCross : animShiftCross)
            readonly property real visualOffsetY: root.isHorizontal
                ? (isSettlingItem ? root.settleCross : animShiftCross)
                : (isSettlingItem ? root.settleAxis : animShiftAxis)
            readonly property real visualScale: isDraggedItem ? (editHidden ? 0.72 : 1.04) : (isSettlingItem ? root.settleScale : 1.0)

            Behavior on animShiftAxis {
                enabled: root.editAnimSiblings && (!autoNotchAnchor.isDraggedItem || Boolean(root.editPreview?.canceling))
                Anim {
                    type: Anim.FastSpatial
                }
            }

            Behavior on animShiftCross {
                enabled: root.editAnimSiblings && (!autoNotchAnchor.isDraggedItem || Boolean(root.editPreview?.canceling))
                Anim {
                    type: Anim.FastSpatial
                }
            }

            visible: active
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: active ? Math.round(root.effectiveDynamicNotchSlotWidth) : 0
            implicitHeight: active ? Math.round(root.Tokens.sizes.bar.innerWidth) : 0
            width: implicitWidth
            height: implicitHeight
        }
    }

    component EntryChooser: DelegateChooser {
        role: "id"

        DelegateChoice {
            roleValue: "spacer"
            delegate: EntryWrapper {
                Layout.fillHeight: !root.isHorizontal && enabled
                Layout.fillWidth: root.isHorizontal && enabled
                implicitWidth: root.isHorizontal ? 0 : Math.round(root.Tokens.sizes.bar.innerWidth)
                implicitHeight: root.isHorizontal ? Math.round(root.Tokens.sizes.bar.innerWidth) : 0
            }
        }
        DelegateChoice {
            roleValue: "logo"
            delegate: EntryWrapper {
                OsIcon {
                    objectName: "taskbarLogo"
                }
            }
        }
        DelegateChoice {
            roleValue: "workspaces"
            delegate: EntryWrapper {
                Workspaces {
                    objectName: "taskbarWorkspaces"
                    screen: root.screen
                    fullscreen: root.fullscreen
                }
            }
        }
        DelegateChoice {
            roleValue: "dock"
            delegate: EntryWrapper {
                Layout.fillWidth: true
                visible: !root.fullscreen
                Dock {
                    bar: root
                }
            }
        }
        DelegateChoice {
            roleValue: "activeWindow"
            delegate: EntryWrapper {
                ActiveWindow {
                    objectName: "taskbarActiveWindow"
                    bar: root
                    monitor: Brightness.getMonitorForScreen(root.screen)
                }
            }
        }
        DelegateChoice {
            roleValue: "tray"
            delegate: EntryWrapper {
                Tray {
                    objectName: "taskbarTray"
                }
            }
        }
        DelegateChoice {
            roleValue: "clock"
            delegate: EntryWrapper {
                Clock {
                    objectName: "taskbarClock"
                }
            }
        }
        DelegateChoice {
            roleValue: "statusIcons"
            delegate: EntryWrapper {
                StatusIcons {
                    objectName: "taskbarStatusIcons"
                }
            }
        }
        DelegateChoice {
            roleValue: "github"
            delegate: EntryWrapper {
                visible: enabled && !root.fullscreen && GithubStore.available
                GithubActivity {
                    popouts: root.popouts
                }
            }
        }
        DelegateChoice {
            roleValue: "spotify"
            delegate: EntryWrapper {
                visible: enabled && !root.fullscreen && (!Config.bar.spotify.autoHide || Players.list.length > 0)
                Spotify {
                    objectName: "taskbarSpotify"
                    popouts: root.popouts
                }
            }
        }
        DelegateChoice {
            roleValue: "notch"
            delegate: EntryWrapper {
                id: notchWrap

                readonly property bool useDynamic: root.notchUsesDynamicAnchor
                visible: enabled && Config.notch.enabled && !root.fullscreen
                    && (!useDynamic || root.effectiveDynamicNotchSlotWidth > 0)

                Item {
                    implicitWidth: notchWrap.useDynamic
                        ? Math.round(root.effectiveDynamicNotchSlotWidth)
                        : notchEntryLoader.implicitWidth
                    implicitHeight: notchWrap.useDynamic
                        ? Math.round(root.Tokens.sizes.bar.innerWidth)
                        : notchEntryLoader.implicitHeight

                    Loader {
                        id: notchEntryLoader

                        anchors.centerIn: parent
                        active: !notchWrap.useDynamic
                        sourceComponent: NotchEntry {
                            objectName: "taskbarNotch"
                            bar: root
                            popouts: root.popouts
                        }
                    }
                }
            }
        }
        DelegateChoice {
            roleValue: "pomodoro"
            delegate: EntryWrapper {
                visible: enabled && !root.fullscreen && !((Config.bar.pomodoro?.autoHide ?? false) && !FocusTimer.active)
                Pomodoro {
                    objectName: "taskbarPomodoro"
                    bar: root
                    popouts: root.popouts
                }
            }
        }
        DelegateChoice {
            roleValue: "power"
            delegate: EntryWrapper {
                Power {
                    objectName: "taskbarPowerButton"
                    screenState: root.screenState
                }
            }
        }
    }

    component EntryWrapper: Item {
        id: wrapper

        required property var modelData
        required property int index
        default property Item item
        readonly property string entryId: modelData.id
        readonly property string ownerSectionKey: root.sectionIdFor(wrapper)

        readonly property bool isDraggedItem: {
            const p = root.editPreview;
            return Boolean(p && p.active && p.sourceType === "bar"
                && p.sourceSection === wrapper.ownerSectionKey
                && wrapper.index === p.sourceRepeaterIndex
                && wrapper.entryId === p.compId);
        }
        readonly property bool isSettlingItem: root.settleEntryId !== ""
            && wrapper.entryId === root.settleEntryId
            && !(root.editPreview?.active ?? false)
        readonly property bool editHidden: isDraggedItem && Boolean(root.editPreview?.removing)
        readonly property real targetEditShiftAxis: wrapper.entryId === "spacer"
            ? 0
            : root.computeEditShiftAxis(wrapper.ownerSectionKey, wrapper.index, false)
        readonly property real targetEditShiftCross: (isDraggedItem && !root.editPreview?.removing)
            ? (root.editPreview?.dragDeltaCross ?? 0)
            : 0

        property real animShiftAxis: targetEditShiftAxis
        property real animShiftCross: targetEditShiftCross

        readonly property real visualOffsetX: root.isHorizontal
            ? (isSettlingItem ? root.settleAxis : animShiftAxis)
            : (isSettlingItem ? root.settleCross : animShiftCross)
        readonly property real visualOffsetY: root.isHorizontal
            ? ((isSettlingItem ? root.settleCross : animShiftCross) + wrapper.dashboardOffsetY)
            : (isSettlingItem ? root.settleAxis : animShiftAxis)
        readonly property real visualScale: isDraggedItem
            ? (editHidden ? 0.72 : 1.07)
            : (isSettlingItem ? root.settleScale : 1.0)

        readonly property bool inDashboardPath: {
            if (!root.isHorizontal || !root.dashboardYielding)
                return false;
            if (wrapper.entryId === "spacer" || (wrapper.entryId === "notch" && root.notchUsesDynamicAnchor))
                return false;
            const sec = wrapper.ownerSectionKey === "start" ? startSection
                : (wrapper.ownerSectionKey === "center" ? centerSection
                    : (wrapper.ownerSectionKey === "end" ? endSection : null));
            if (!sec || !wrapper.visible || wrapper.width <= 0)
                return false;
            const pad = root.isWidgetIslands ? root.islandPad : root.sectionCapPad;
            const itemLeft = sec.x + wrapper.x - pad;
            const itemRight = sec.x + wrapper.x + wrapper.width + pad;
            return itemRight > root.dashboardYieldLeft && itemLeft < root.dashboardYieldRight;
        }

        property real dashboardYieldProg: wrapper.inDashboardPath ? 1 : 0
        readonly property real dashboardOffsetY: -root.dashboardRetractDist * wrapper.dashboardYieldProg

        property real editOpacity: wrapper.editHidden ? 0.0 : 1.0
        property real editScale: wrapper.visualScale

        Behavior on dashboardYieldProg {
            Anim {
                type: Anim.DefaultSpatial
            }
        }

        Behavior on animShiftAxis {
            enabled: root.editAnimSiblings && (!wrapper.isDraggedItem || Boolean(root.editPreview?.canceling))
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on animShiftCross {
            enabled: root.editAnimSiblings && (!wrapper.isDraggedItem || Boolean(root.editPreview?.canceling))
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on editScale {
            Anim {
                type: Anim.FastSpatial
            }
        }

        Behavior on editOpacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        z: (wrapper.isDraggedItem || wrapper.isSettlingItem) ? 20 : 0
        scale: wrapper.editScale * (1 - 0.08 * wrapper.dashboardYieldProg)
        opacity: wrapper.editOpacity * (1 - Math.min(1, wrapper.dashboardYieldProg))
        transform: Translate {
            x: wrapper.visualOffsetX
            y: wrapper.visualOffsetY
        }

        Layout.alignment: root.isHorizontal ? Qt.AlignVCenter : Qt.AlignHCenter

        implicitWidth: (root.isWidgetIslands && wrapper.entryId !== "spacer" && !(wrapper.entryId === "notch" && root.notchUsesDynamicAnchor) && root.isHorizontal)
            ? Math.max(root.Tokens.sizes.bar.innerWidth, wrapper.item?.implicitWidth ?? 0)
            : (wrapper.item?.implicitWidth ?? 0)
        implicitHeight: (root.isWidgetIslands && wrapper.entryId !== "spacer" && !(wrapper.entryId === "notch" && root.notchUsesDynamicAnchor) && !root.isHorizontal)
            ? Math.max(root.Tokens.sizes.bar.innerWidth, wrapper.item?.implicitHeight ?? 0)
            : (wrapper.item?.implicitHeight ?? 0)

        children: item

        Binding {
            target: wrapper.item
            property: "x"
            value: Math.round((wrapper.width - (wrapper.item?.implicitWidth ?? 0)) / 2)
            when: root.isWidgetIslands && wrapper.entryId !== "spacer" && wrapper.entryId !== "dock" && wrapper.item !== null
        }

        Binding {
            target: wrapper.item
            property: "y"
            value: Math.round((wrapper.height - (wrapper.item?.implicitHeight ?? 0)) / 2)
            when: root.isWidgetIslands && wrapper.entryId !== "spacer" && wrapper.entryId !== "dock" && wrapper.item !== null
        }
    }
}
