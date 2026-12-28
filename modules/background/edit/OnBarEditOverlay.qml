pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    property Item hudHost: null
    property string screenName: ""
    property var liveBar: null
    property var liveNotch: null
    property Item availableTrayItem: null

    readonly property string resolvedScreen: root.screenName !== "" ? root.screenName : (Config.screen || "")
    readonly property var scrCfg: resolvedScreen !== "" ? GlobalConfig.forScreen(resolvedScreen) : null
    readonly property var viewCfg: scrCfg ?? GlobalConfig
    readonly property string barPosition: String(root.liveBar?.position ?? root.viewCfg.bar.position ?? "top")
    readonly property bool isHorizontal: barPosition === "top" || barPosition === "bottom"
    readonly property var barContent: root.liveBar?.barContent ?? null
    readonly property bool isWidgetIslands: Boolean(GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === "widgets")
    readonly property bool isSectionIslands: Boolean(GlobalConfig.appearance.islands && GlobalConfig.appearance.islandMode === "sections")
    readonly property int islandPad: Math.max(0, GlobalConfig.appearance.islandBarPadding)
    readonly property bool effectiveTransparency: root.Tokens.transparency.enabled
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableShellTransparency)
    readonly property bool shadowEnabled: GlobalConfig.appearance.shadow !== false
        && !(GameMode.enabled && GlobalConfig.utilities.gameMode.disableHyprlandShadows)
    readonly property real safeShadowOpacity: root.effectiveTransparency
        ? Math.min(0.18, Math.max(0.08, root.Tokens.transparency.base - 0.12))
        : 0.34

    property int layoutRev: 0
    property var placedItems: []
    property var spacerItems: []
    property var barStripRect: ({ x: 0, y: 0, width: 0, height: 0 })
    property var barPillBand: ({ x: 0, y: 0, width: 0, height: 0 })
    property var sectionRects: ({})

    // Hover state driven exclusively by the single permanent barDragCatcher MouseArea
    property string hoveredItemKey: ""
    property string hoveredSpacerKey: ""

    // Shared drag state (on-bar drags + Available-tray drags forwarded from TaskbarEditTab)
    property bool isDragging: false
    property bool cancelingDrag: false
    property string dragSourceType: "" // "bar" | "available" | "autoNotch"
    property string dragSourceSection: ""
    property int dragSourceIndex: -1
    property int dragSourceRepeaterIndex: -1
    property string dragCompId: ""
    property bool dragEntryEnabled: true
    property real dragOriginX: 0
    property real dragOriginY: 0
    property real dragGrabOffX: 0
    property real dragGrabOffY: 0
    property real dragStartPointerX: 0
    property real dragStartPointerY: 0
    property real pointerX: 0
    property real pointerY: 0
    property real dragSlotSize: 64
    property real dragCrossCenter: 0
    property real ghostX: 0
    property real ghostY: 0
    property real ghostW: 84
    property real ghostH: 28

    // Frozen snapshot taken at drag start (prevents feedback jitter as live widgets glide)
    property var dragBaseItems: []
    property var dragBaseSections: ({})
    property var dragBaseBarRect: ({ x: 0, y: 0, width: 0, height: 0 })
    property var dragBasePillBand: ({ x: 0, y: 0, width: 0, height: 0 })
    property string lastTargetSection: ""
    property int lastTargetRepeaterSlot: -1
    property bool lastDetached: false
    property bool promoteNotchAfterDrop: false

    // Live drop zone & slot coordinates (slot rendered inside Bar.qml at z: -1)
    property string dropZone: "" // "" | "start" | "center" | "end" | "available" | "remove"
    property int dropIndex: -1
    property bool slotIndVisible: false
    property real lastSlotCenterScene: 0
    property real currentDragDeltaAxis: 0
    property real currentDragDeltaCross: 0

    // Inline module quick-tweak inspector state
    property string selectedSection: ""
    property int selectedIndex: -1
    property string selectedCompId: ""
    property real selectedAnchorX: 0
    property real selectedAnchorY: 0
    property real selectedAnchorW: 0
    property real selectedAnchorH: 0
    readonly property bool inspectorOpen: root.selectedCompId !== "" && !root.isDragging

    readonly property bool isRemovingOverTray: root.isDragging
        && (root.dragSourceType === "bar" || root.dragSourceType === "autoNotch")
        && (root.dropZone === "available" || root.dropZone === "remove")

    readonly property bool canMovePrev: {
        if (!root.inspectorOpen || root.selectedSection === "autoNotch" || root.selectedSection === "")
            return false;
        const list = root.viewCfg.bar.entries[root.selectedSection]?.values;
        if (!list)
            return false;
        for (let i = root.selectedIndex - 1; i >= 0; i--) {
            if (list[i] && list[i].enabled && String(list[i].id) !== "spacer")
                return true;
        }
        return false;
    }

    readonly property bool canMoveNext: {
        if (!root.inspectorOpen || root.selectedSection === "autoNotch" || root.selectedSection === "")
            return false;
        const list = root.viewCfg.bar.entries[root.selectedSection]?.values;
        if (!list)
            return false;
        for (let i = root.selectedIndex + 1; i < list.length; i++) {
            if (list[i] && list[i].enabled && String(list[i].id) !== "spacer")
                return true;
        }
        return false;
    }

    // Exposed mask bounds for DesktopEditOverlay.qml
    readonly property real barMaskX: root.barStripRect.x
    readonly property real barMaskY: root.barStripRect.y
    readonly property real barMaskW: root.barStripRect.width
    readonly property real barMaskH: root.barStripRect.height
    readonly property real inspectorMaskX: root.inspectorOpen ? inspectorCard.x : 0
    readonly property real inspectorMaskY: root.inspectorOpen ? inspectorCard.y : 0
    readonly property real inspectorMaskW: root.inspectorOpen ? inspectorCard.width : 0
    readonly property real inspectorMaskH: root.inspectorOpen ? inspectorCard.height : 0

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

    readonly property var statusIconLabels: ({
        lockStatus: qsTr("Locks"),
        audio: qsTr("Audio"),
        microphone: qsTr("Mic"),
        kbLayout: qsTr("Layout"),
        network: qsTr("Network"),
        bluetooth: qsTr("Bluetooth"),
        battery: qsTr("Battery"),
        peripheralBattery: qsTr("Peripherals"),
        notifications: qsTr("Alerts")
    })

    function itemKey(entry: var): string {
        if (!entry)
            return "";
        return `${entry.section}:${entry.configIndex}:${entry.id}`;
    }

    function spacerKey(sp: var): string {
        if (!sp)
            return "";
        return `${sp.section}:${sp.configIndex}`;
    }

    function dampOvershoot(overshoot: real, maxOvershoot: real): real {
        if (overshoot === 0 || maxOvershoot <= 0)
            return 0;
        const abs = Math.abs(overshoot);
        return Math.sign(overshoot) * ((abs * maxOvershoot) / (abs + maxOvershoot));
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

    function estimateSlotSize(compId: string, fallbackSize: real): real {
        const s = GlobalConfig.appearance.scale ?? 1.0;
        const barInner = Math.max(24, Math.round(root.Tokens.sizes.bar.innerWidth));
        if (!root.isHorizontal)
            return Math.max(barInner, Math.round(fallbackSize > 0 ? fallbackSize : barInner));
        const map = {
            logo: barInner,
            power: barInner,
            github: Math.round(32 * s),
            tray: Math.round(56 * s),
            clock: Math.round(86 * s),
            pomodoro: Math.round(78 * s),
            statusIcons: Math.round(98 * s),
            workspaces: Math.round(112 * s),
            spotify: Math.round(120 * s),
            activeWindow: Math.round(132 * s),
            dock: Math.round(128 * s),
            notch: Math.round(148 * s),
            spacer: Math.round(40 * s)
        };
        return map[compId] ?? Math.max(barInner, Math.round(fallbackSize));
    }

    // --- Hit-testing helpers for the single permanent MouseArea ---
    function hitTestPlacedItem(px: real, py: real): var {
        for (let i = root.placedItems.length - 1; i >= 0; i--) {
            const it = root.placedItems[i];
            if (px >= it.pillX && px <= it.pillX + it.pillW && py >= it.pillY && py <= it.pillY + it.pillH)
                return it;
        }
        return null;
    }

    function hitTestSpacer(px: real, py: real): var {
        for (let i = root.spacerItems.length - 1; i >= 0; i--) {
            const sp = root.spacerItems[i];
            if (px >= sp.x && px <= sp.x + sp.width && py >= sp.y && py <= sp.y + sp.height)
                return sp;
        }
        return null;
    }

    function hitTestSpacerClose(sp: var, px: real, py: real): bool {
        if (!sp)
            return false;
        const cx = sp.x + sp.width * 0.5;
        const cy = sp.y + sp.height * 0.5;
        return Math.abs(px - cx) <= 13 && Math.abs(py - cy) <= 13;
    }

    // --- Safe Config Targets (strict ListNode.isOverride("values") check!) ---
    function sectionTarget(sec: string): var {
        if (root.scrCfg && root.scrCfg.bar.entries[sec].isOverride("values"))
            return root.scrCfg;
        return GlobalConfig;
    }

    function statusIconsTarget(): var {
        if (root.scrCfg && root.scrCfg.bar.statusIcons.isOverride("values"))
            return root.scrCfg;
        return GlobalConfig;
    }

    function barSubTarget(subKey: string, propKey: string): var {
        if (root.scrCfg && root.scrCfg.bar[subKey]?.isOverride?.(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    function notchTarget(propKey: string): var {
        if (root.scrCfg && root.scrCfg.notch.isOverride(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    function sessionTarget(propKey: string): var {
        if (root.scrCfg && root.scrCfg.session.isOverride(propKey))
            return root.scrCfg;
        return GlobalConfig;
    }

    function isPlaced(compId: string): bool {
        const secs = ["start", "center", "end"];
        for (let s = 0; s < secs.length; s++) {
            const list = root.viewCfg.bar.entries[secs[s]].values;
            if (!list)
                continue;
            for (let i = 0; i < list.length; i++) {
                if (list[i] && String(list[i].id) === compId)
                    return true;
            }
        }
        return false;
    }

    function resolveConfigIndex(sec: string, wrapper: Item, enabledOrdinal: int): int {
        const list = root.viewCfg.bar.entries[sec]?.values;
        if (!list)
            return -1;
        const mData = wrapper?.modelData ?? null;
        if (mData) {
            for (let i = 0; i < list.length; i++) {
                if (list[i] === mData)
                    return i;
            }
        }
        let seen = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].enabled) {
                if (seen === enabledOrdinal)
                    return i;
                seen++;
            }
        }
        return -1;
    }

    function normalizeSectionSpacers(sec: string): void {
        if (sec !== "start" && sec !== "center" && sec !== "end")
            return;
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list)
            return;
        let changed = false;

        // 1. Collapse consecutive enabled spacers.
        let prevSpacer = false;
        for (let i = 0; i < list.count; ) {
            const e = list.at(i);
            const isSp = e && e.enabled && String(e.id) === "spacer";
            if (isSp && prevSpacer) {
                list.remove(i);
                changed = true;
                continue;
            }
            prevSpacer = isSp;
            i++;
        }

        // 2. If no non-spacer enabled entries remain, remove all enabled spacers.
        let nonSpacerCount = 0;
        for (let i = 0; i < list.count; i++) {
            const e = list.at(i);
            if (e && e.enabled && String(e.id) !== "spacer")
                nonSpacerCount++;
        }
        if (nonSpacerCount === 0) {
            for (let i = list.count - 1; i >= 0; i--) {
                const e = list.at(i);
                if (e && e.enabled && String(e.id) === "spacer") {
                    list.remove(i);
                    changed = true;
                }
            }
            if (changed)
                target.save();
            return;
        }

        // 3. Prune orphan leading and trailing spacers on ALL three sections (start, center, end).
        while (list.count > 0) {
            const first = list.at(0);
            if (first && first.enabled && String(first.id) === "spacer") {
                list.remove(0);
                changed = true;
            } else {
                break;
            }
        }
        while (list.count > 0) {
            const last = list.at(list.count - 1);
            if (last && last.enabled && String(last.id) === "spacer") {
                list.remove(list.count - 1);
                changed = true;
            } else {
                break;
            }
        }

        if (changed)
            target.save();
    }

    function insertEntryAt(sec: string, compId: string, cfgIdx: int): bool {
        if (!compId || (compId !== "spacer" && root.isPlaced(compId)))
            return false;
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list)
            return false;
        const payload = { id: compId, enabled: true };
        if (cfgIdx >= 0 && cfgIdx < list.count)
            list.insert(payload, cfgIdx);
        else
            list.insert(payload);
        target.save();
        if (compId === "notch") {
            const ntEn = notchTarget("enabled");
            ntEn.notch.enabled = true;
            ntEn.save();
            if (root.barPosition === "top" && String(root.viewCfg.notch.placement ?? "auto") === "below") {
                const ntPl = notchTarget("placement");
                ntPl.notch.placement = "auto";
                ntPl.save();
            }
        }
        scheduleRefresh();
        return true;
    }

    function removeEntry(sec: string, cfgIdx: int): bool {
        if (sec === "autoNotch") {
            const nt = notchTarget("placement");
            nt.notch.placement = "below";
            nt.save();
            closeInspector();
            scheduleRefresh();
            return true;
        }
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || cfgIdx < 0 || cfgIdx >= list.count)
            return false;
        const removedItem = list.at(cfgIdx);
        const wasNotch = removedItem && String(removedItem.id) === "notch";
        list.remove(cfgIdx);
        target.save();
        normalizeSectionSpacers(sec);
        if (wasNotch) {
            const nt = notchTarget("placement");
            nt.notch.placement = "below";
            nt.save();
        }
        if (root.selectedSection === sec && root.selectedIndex === cfgIdx)
            closeInspector();
        scheduleRefresh();
        return true;
    }

    function reorderEntry(sec: string, fromIdx: int, dropCfgIdx: int): bool {
        const target = sectionTarget(sec);
        const list = target.bar.entries[sec];
        if (!list || fromIdx < 0 || fromIdx >= list.count)
            return false;
        const clampedDrop = Math.max(0, Math.min(list.count, dropCfgIdx));
        if (clampedDrop === fromIdx || clampedDrop === fromIdx + 1)
            return false;
        const targetIdx = clampedDrop > fromIdx
            ? Math.min(list.count - 1, clampedDrop - 1)
            : Math.max(0, clampedDrop);
        if (targetIdx === fromIdx)
            return false;
        list.move(fromIdx, targetIdx);
        target.save();
        normalizeSectionSpacers(sec);
        scheduleRefresh();
        return true;
    }

    function moveEntryAcross(fromSec: string, fromIdx: int, toSec: string, toCfgIdx: int): bool {
        if (fromSec === toSec)
            return reorderEntry(fromSec, fromIdx, toCfgIdx);
        const srcTarget = sectionTarget(fromSec);
        const dstTarget = sectionTarget(toSec);
        const srcList = srcTarget.bar.entries[fromSec];
        const dstList = dstTarget.bar.entries[toSec];
        if (!srcList || !dstList || fromIdx < 0 || fromIdx >= srcList.count)
            return false;
        const item = srcList.at(fromIdx);
        if (!item)
            return false;
        const payload = { id: item.id, enabled: item.enabled };
        srcList.remove(fromIdx);
        if (toCfgIdx >= 0 && toCfgIdx < dstList.count)
            dstList.insert(payload, toCfgIdx);
        else
            dstList.insert(payload);
        srcTarget.save();
        if (dstTarget !== srcTarget)
            dstTarget.save();
        normalizeSectionSpacers(fromSec);
        normalizeSectionSpacers(toSec);
        scheduleRefresh();
        return true;
    }

    function promoteAutoNotchAndInsertAfter(srcType: string, srcSec: string, srcIdx: int, compId: string, enabledFlag: bool): bool {
        if (!compId)
            return false;
        let payload = { id: compId, enabled: enabledFlag };
        if (srcType === "bar") {
            const st = sectionTarget(srcSec);
            const sl = st.bar.entries[srcSec];
            if (!sl || srcIdx < 0 || srcIdx >= sl.count)
                return false;
            const cur = sl.at(srcIdx);
            payload = { id: cur ? String(cur.id) : compId, enabled: cur ? Boolean(cur.enabled) : enabledFlag };
            sl.remove(srcIdx);
            st.save();
            normalizeSectionSpacers(srcSec);
        } else if (srcType === "autoNotch") {
            payload = { id: "notch", enabled: true };
        }
        const t = sectionTarget("center");
        const l = t.bar.entries.center;
        if (!root.isPlaced("notch"))
            l.insert({ id: "notch", enabled: true });
        l.insert(payload);
        t.save();
        const ntEn = notchTarget("enabled");
        ntEn.notch.enabled = true;
        ntEn.save();
        if (root.barPosition === "top" && String(root.viewCfg.notch.placement ?? "auto") === "below") {
            const ntPl = notchTarget("placement");
            ntPl.notch.placement = "auto";
            ntPl.save();
        }
        scheduleRefresh();
        return true;
    }

    function moveSelectedToSection(destSec: string): bool {
        if (!root.inspectorOpen || (destSec !== "start" && destSec !== "center" && destSec !== "end"))
            return false;
        const curSec = root.selectedSection;
        const curIdx = root.selectedIndex;
        const compId = root.selectedCompId;
        if (curSec === "autoNotch") {
            if (destSec === "center")
                return false;
            const dstLen = root.viewCfg.bar.entries[destSec].values.length;
            const ok = insertEntryAt(destSec, "notch", destSec === "end" ? 0 : dstLen);
            if (ok) {
                root.selectedSection = destSec;
                root.selectedIndex = destSec === "end" ? 0 : dstLen;
                scheduleRefresh();
            }
            return ok;
        }
        if (curSec === destSec)
            return false;
        const dstList = root.viewCfg.bar.entries[destSec].values;
        const dstIdx = destSec === "end" ? 0 : (dstList ? dstList.length : 0);
        const ok = moveEntryAcross(curSec, curIdx, destSec, dstIdx);
        if (ok) {
            root.selectedSection = destSec;
            root.selectedIndex = dstIdx;
            root.selectedCompId = compId;
            scheduleRefresh();
        }
        return ok;
    }

    function nudgeSelected(delta: int): bool {
        if (!root.inspectorOpen || delta === 0 || root.selectedSection === "autoNotch")
            return false;
        const sec = root.selectedSection;
        const curIdx = root.selectedIndex;
        const list = root.viewCfg.bar.entries[sec]?.values;
        if (!list || curIdx < 0 || curIdx >= list.length)
            return false;
        const step = delta < 0 ? -1 : 1;
        let targetIdx = -1;
        for (let i = curIdx + step; i >= 0 && i < list.length; i += step) {
            if (list[i] && list[i].enabled && String(list[i].id) !== "spacer") {
                targetIdx = i;
                break;
            }
        }
        if (targetIdx < 0)
            return false;
        const t = sectionTarget(sec);
        const l = t.bar.entries[sec];
        l.move(curIdx, targetIdx);
        t.save();
        normalizeSectionSpacers(sec);
        root.selectedIndex = targetIdx;
        scheduleRefresh();
        return true;
    }

    function toggleStatusIcon(iconId: string): void {
        const target = statusIconsTarget();
        const list = target.bar.statusIcons;
        for (let i = 0; i < list.count; i++) {
            const e = list.at(i);
            if (e && String(e.id) === iconId) {
                e.enabled = !e.enabled;
                target.save();
                return;
            }
        }
    }

    function setBarSubBool(subKey: string, propKey: string, val: bool): void {
        const target = barSubTarget(subKey, propKey);
        target.bar[subKey][propKey] = val;
        target.save();
    }

    function setBarSubInt(subKey: string, propKey: string, val: int): void {
        const target = barSubTarget(subKey, propKey);
        target.bar[subKey][propKey] = Math.round(val);
        target.save();
    }

    function scheduleRefresh(): void {
        if (root.isDragging)
            return;
        refreshTimer.restart();
    }

    function refreshLayout(): void {
        // Freeze placedItems / barPillBand / barStripRect during active drags so nothing mutates under the pointer!
        if (root.isDragging)
            return;

        const bar = root.liveBar;
        const bc = root.barContent;
        if (!bar || !bc || !root.visible) {
            root.placedItems = [];
            root.spacerItems = [];
            root.barStripRect = { x: 0, y: 0, width: 0, height: 0 };
            root.barPillBand = { x: 0, y: 0, width: 0, height: 0 };
            root.sectionRects = ({});
            root.hoveredItemKey = "";
            root.hoveredSpacerKey = "";
            return;
        }

        const horiz = root.isHorizontal;
        const barTopLeft = bar.mapToItem(null, bar.contentX ?? 0, bar.contentY ?? 0);
        const bw = horiz ? Math.max(0, bar.width) : Math.max(0, bar.contentWidth ?? bar.width);
        const bh = horiz ? Math.max(0, bar.contentWidth ?? bar.height) : Math.max(0, bar.height);
        const maskPad = 8;

        // Unpadded exact pill band used for crisp detach/re-attach distance checks
        root.barPillBand = {
            x: Math.round(barTopLeft.x),
            y: Math.round(barTopLeft.y),
            width: Math.round(bw),
            height: Math.round(bh)
        };

        let mx = barTopLeft.x;
        let my = barTopLeft.y;
        let mw = bw;
        let mh = bh;
        if (root.barPosition === "top") {
            my = 0;
            mh = Math.min(root.height, Math.ceil(barTopLeft.y + bh + maskPad));
        } else if (root.barPosition === "bottom") {
            my = Math.max(0, Math.floor(barTopLeft.y - maskPad));
            mh = Math.ceil(root.height - my);
        } else if (root.barPosition === "left") {
            mx = 0;
            mw = Math.min(root.width, Math.ceil(barTopLeft.x + bw + maskPad));
        } else if (root.barPosition === "right") {
            mx = Math.max(0, Math.floor(barTopLeft.x - maskPad));
            mw = Math.ceil(root.width - mx);
        }
        root.barStripRect = { x: mx, y: my, width: mw, height: mh };

        const pillThickness = Math.max(24, Math.round(bar.contentWidth ?? (horiz ? bh : bw)));
        const pad = root.isWidgetIslands ? root.islandPad : 0;

        const items = [];
        const spacers = [];
        const sRects = ({});
        const secPairs = [
            { key: "start", node: bc.startSection },
            { key: "center", node: bc.centerSection },
            { key: "end", node: bc.endSection }
        ];

        for (let s = 0; s < secPairs.length; s++) {
            const pair = secPairs[s];
            const secNode = pair.node;
            if (!secNode)
                continue;

            let minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9, visCount = 0;
            for (let i = 0; i < secNode.count; i++) {
                const wrapper = secNode.itemAt(i);
                if (!wrapper)
                    continue;
                const compId = String(wrapper.entryId ?? wrapper.modelData?.id ?? "");
                const cfgIdx = resolveConfigIndex(pair.key, wrapper, i);
                if (cfgIdx < 0)
                    continue;
                const w = Math.max(0, wrapper.width);
                const h = Math.max(0, wrapper.height);
                const pt = wrapper.mapToItem(null, 0, 0);

                if (compId === "spacer") {
                    if (wrapper.visible && (horiz ? w : h) >= 14) {
                        spacers.push({
                            section: pair.key,
                            configIndex: cfgIdx,
                            x: Math.round(pt.x),
                            y: Math.round(pt.y),
                            width: Math.max(14, Math.round(w)),
                            height: Math.max(14, Math.round(h))
                        });
                    }
                    continue;
                }

                if (!wrapper.visible || (w <= 0 && h <= 0))
                    continue;

                // Exact wrapper geometry in Bar-local coordinates (for 0.0px slot math matching GridLayout)
                const wx = Math.round(secNode.x + wrapper.x);
                const wy = Math.round(secNode.y + wrapper.y);
                const ww = Math.max(20, Math.round(w));
                const wh = Math.max(20, Math.round(h));

                let rx = pt.x;
                let ry = pt.y;
                let rw = Math.max(20, w);
                let rh = Math.max(20, h);
                if (compId === "notch" && bar.notchUsesDynamicAnchor && root.liveNotch && root.liveNotch.visible && root.liveNotch.width > 4) {
                    const nPt = root.liveNotch.mapToItem(null, 0, 0);
                    rx = nPt.x;
                    ry = nPt.y;
                    rw = root.liveNotch.width;
                    rh = Math.max(20, Math.min(root.liveNotch.height, bh));
                }

                let px = rx;
                let py = ry;
                let pw = rw;
                let ph = rh;
                if (horiz) {
                    pw = (root.isWidgetIslands && !(compId === "notch" && bar.notchUsesDynamicAnchor))
                        ? Math.max(pillThickness, rw + pad * 2)
                        : rw;
                    px = rx + (rw - pw) * 0.5;
                    ph = Math.max(pillThickness, rh);
                    py = barTopLeft.y + (bh - ph) * 0.5;
                } else {
                    ph = root.isWidgetIslands ? Math.max(pillThickness, rh + pad * 2) : rh;
                    py = ry + (rh - ph) * 0.5;
                    pw = Math.max(pillThickness, rw);
                    px = barTopLeft.x + (bw - pw) * 0.5;
                }

                items.push({
                    section: pair.key,
                    repeaterIndex: i,
                    visibleIndex: i,
                    configIndex: cfgIdx,
                    id: compId,
                    x: Math.round(rx),
                    y: Math.round(ry),
                    width: Math.round(rw),
                    height: Math.round(rh),
                    wrapX: wx,
                    wrapY: wy,
                    wrapW: ww,
                    wrapH: wh,
                    pillX: Math.round(px),
                    pillY: Math.round(py),
                    pillW: Math.round(pw),
                    pillH: Math.round(ph)
                });
                minX = Math.min(minX, px);
                minY = Math.min(minY, py);
                maxX = Math.max(maxX, px + pw);
                maxY = Math.max(maxY, py + ph);
                visCount++;
            }

            if (visCount > 0) {
                sRects[pair.key] = {
                    x: minX,
                    y: minY,
                    width: maxX - minX,
                    height: maxY - minY,
                    empty: false
                };
            }
        }

        // Expose live Auto-Inline Notch so it can be hovered, inspected, dragged, or detached like any bar component.
        if (!bar.hasNotchEntry && root.liveNotch && root.liveNotch.visible && root.liveNotch.inlineInTopBar && root.liveNotch.width > 4) {
            const nPt = root.liveNotch.mapToItem(null, 0, 0);
            const nw = Math.round(root.liveNotch.width);
            const nh = Math.max(20, Math.min(Math.round(root.liveNotch.height), Math.round(bh)));
            const centerRepCount = bc.centerSection ? bc.centerSection.count : 0;
            const autoAnchor = bc.centerSection ? bc.centerSection.autoNotchItem : null;
            const awx = autoAnchor ? Math.round(bc.centerSection.x + autoAnchor.x) : Math.round(nPt.x - barTopLeft.x);
            const awy = autoAnchor ? Math.round(bc.centerSection.y + autoAnchor.y) : Math.round(nPt.y - barTopLeft.y);
            const aww = autoAnchor && autoAnchor.width > 0 ? Math.round(autoAnchor.width) : nw;
            const awh = autoAnchor && autoAnchor.height > 0 ? Math.round(autoAnchor.height) : nh;
            items.push({
                section: "autoNotch",
                repeaterIndex: centerRepCount,
                visibleIndex: -1,
                configIndex: -1,
                id: "notch",
                x: Math.round(nPt.x),
                y: Math.round(nPt.y),
                width: nw,
                height: nh,
                wrapX: awx,
                wrapY: awy,
                wrapW: aww,
                wrapH: awh,
                pillX: Math.round(nPt.x),
                pillY: Math.round(nPt.y),
                pillW: nw,
                pillH: nh
            });
            const existingCenter = sRects.center;
            if (existingCenter) {
                const mnX = Math.min(existingCenter.x, nPt.x);
                const mnY = Math.min(existingCenter.y, nPt.y);
                const mxX = Math.max(existingCenter.x + existingCenter.width, nPt.x + nw);
                const mxY = Math.max(existingCenter.y + existingCenter.height, nPt.y + nh);
                sRects.center = { x: mnX, y: mnY, width: mxX - mnX, height: mxY - mnY, empty: false };
            } else {
                sRects.center = { x: nPt.x, y: nPt.y, width: nw, height: nh, empty: false };
            }
        }

        items.sort((a, b) => horiz ? (a.x - b.x) : (a.y - b.y));
        root.placedItems = items;
        root.spacerItems = spacers;
        root.sectionRects = sRects;

        // Keep inspector anchor dynamically synced to the live widget position & size.
        if (root.selectedCompId !== "") {
            let match = null;
            for (let i = 0; i < items.length; i++) {
                const it = items[i];
                if (it.section === root.selectedSection && (it.configIndex === root.selectedIndex || (it.id === root.selectedCompId && root.selectedSection === "autoNotch"))) {
                    match = it;
                    break;
                }
            }
            if (!match) {
                for (let i = 0; i < items.length; i++) {
                    if (items[i].section === root.selectedSection && items[i].id === root.selectedCompId) {
                        match = items[i];
                        root.selectedIndex = items[i].configIndex;
                        break;
                    }
                }
            }
            if (match) {
                root.selectedAnchorX = match.pillX;
                root.selectedAnchorY = match.pillY;
                root.selectedAnchorW = match.pillW;
                root.selectedAnchorH = match.pillH;
            }
        }

        root.layoutRev++;
    }

    function openInspectorFor(entry: var): void {
        if (!entry)
            return;
        if (root.inspectorOpen && root.selectedSection === entry.section && root.selectedIndex === entry.configIndex && root.selectedCompId === entry.id) {
            closeInspector();
            return;
        }
        root.selectedSection = entry.section;
        root.selectedIndex = entry.configIndex;
        root.selectedCompId = entry.id;
        root.selectedAnchorX = entry.pillX ?? entry.x;
        root.selectedAnchorY = entry.pillY ?? entry.y;
        root.selectedAnchorW = entry.pillW ?? entry.width;
        root.selectedAnchorH = entry.pillH ?? entry.height;
    }

    function closeInspector(): void {
        root.selectedSection = "";
        root.selectedIndex = -1;
        root.selectedCompId = "";
    }

    function resetDragImmediate(clearBarPreview = true): void {
        cancelAnim.stop();
        cancelSpringTimer.stop();
        root.isDragging = false;
        root.cancelingDrag = false;
        root.dragSourceType = "";
        root.dragSourceSection = "";
        root.dragSourceIndex = -1;
        root.dragSourceRepeaterIndex = -1;
        root.dragCompId = "";
        root.dragEntryEnabled = true;
        root.dragBaseItems = [];
        root.dragBaseSections = ({});
        root.dragBaseBarRect = ({ x: 0, y: 0, width: 0, height: 0 });
        root.dragBasePillBand = ({ x: 0, y: 0, width: 0, height: 0 });
        root.lastTargetSection = "";
        root.lastTargetRepeaterSlot = -1;
        root.lastDetached = false;
        root.promoteNotchAfterDrop = false;
        root.dropZone = "";
        root.dropIndex = -1;
        root.slotIndVisible = false;
        root.currentDragDeltaAxis = 0;
        root.currentDragDeltaCross = 0;
        root.hoveredItemKey = "";
        root.hoveredSpacerKey = "";
        if (clearBarPreview && root.barContent && typeof root.barContent.clearEditPreview === "function")
            root.barContent.clearEditPreview();
        root.hudHost?.setDragArmed?.(false);
        scheduleRefresh();
    }

    function beginDrag(
        sourceType: string,
        sourceSection: string,
        sourceIndex: int,
        compId: string,
        entryEnabled: bool,
        originX: real,
        originY: real,
        pillW: real,
        pillH: real,
        pointerX: real,
        pointerY: real,
        grabOffX: real,
        grabOffY: real
    ): void {
        cancelAnim.stop();
        cancelSpringTimer.stop();
        closeInspector();
        root.hoveredItemKey = "";
        root.hoveredSpacerKey = "";

        // Snapshot live geometry cleanly BEFORE setting isDragging = true or editPreview
        if (root.isDragging)
            root.isDragging = false;
        refreshLayout();
        const baseItems = root.placedItems.map(it => Object.assign({}, it));
        const baseSecs = ({});
        const secKeys = ["start", "center", "end"];
        for (let i = 0; i < secKeys.length; i++) {
            const k = secKeys[i];
            if (root.sectionRects[k])
                baseSecs[k] = Object.assign({}, root.sectionRects[k]);
        }
        const baseBar = Object.assign({}, root.barStripRect);
        const baseBand = Object.assign({}, root.barPillBand);
        const horiz = root.isHorizontal;

        let srcRepIdx = -1;
        let slotSz = estimateSlotSize(compId, horiz ? pillW : pillH);
        if (sourceType === "bar") {
            for (let i = 0; i < baseItems.length; i++) {
                const it = baseItems[i];
                if (it.section === sourceSection && (it.configIndex === sourceIndex || (sourceIndex < 0 && it.id === compId))) {
                    srcRepIdx = it.repeaterIndex;
                    slotSz = Math.max(20, horiz ? (it.wrapW ?? it.width) : (it.wrapH ?? it.height));
                    break;
                }
            }
        } else if (sourceType === "autoNotch") {
            const bc = root.barContent;
            srcRepIdx = bc && bc.centerSection ? bc.centerSection.count : 0;
            for (let i = 0; i < baseItems.length; i++) {
                if (baseItems[i].section === "autoNotch") {
                    slotSz = Math.max(40, horiz ? (baseItems[i].wrapW ?? baseItems[i].width) : (baseItems[i].wrapH ?? baseItems[i].height));
                    break;
                }
            }
        }

        root.cancelingDrag = false;
        root.dragSourceType = sourceType;
        root.dragSourceSection = sourceSection;
        root.dragSourceIndex = sourceIndex;
        root.dragSourceRepeaterIndex = srcRepIdx;
        root.dragCompId = compId;
        root.dragEntryEnabled = entryEnabled;
        root.dragOriginX = originX;
        root.dragOriginY = originY;
        root.dragStartPointerX = pointerX;
        root.dragStartPointerY = pointerY;
        root.pointerX = pointerX;
        root.pointerY = pointerY;
        root.dragSlotSize = slotSz;
        root.dragCrossCenter = horiz ? (baseBand.y + baseBand.height * 0.5) : (baseBand.x + baseBand.width * 0.5);
        root.dragBaseItems = baseItems;
        root.dragBaseSections = baseSecs;
        root.dragBaseBarRect = baseBar;
        root.dragBasePillBand = baseBand;
        root.lastTargetSection = sourceType === "bar" ? sourceSection : (sourceType === "autoNotch" ? "center" : "");
        root.lastTargetRepeaterSlot = srcRepIdx;
        root.lastDetached = false;
        root.promoteNotchAfterDrop = false;
        root.ghostW = Math.max(76, Math.round(pillW));
        root.ghostH = Math.max(28, Math.round(pillH));
        root.dragGrabOffX = Math.max(8, Math.min(root.ghostW - 8, grabOffX));
        root.dragGrabOffY = Math.max(6, Math.min(root.ghostH - 6, grabOffY));
        root.ghostX = pointerX - root.dragGrabOffX;
        root.ghostY = pointerY - root.dragGrabOffY;
        root.slotIndVisible = false;
        root.currentDragDeltaAxis = 0;
        root.currentDragDeltaCross = 0;
        root.isDragging = true;

        if (root.barContent)
            root.barContent.editAnimSiblings = true;

        updateDrag(pointerX, pointerY);
    }

    // Exact deterministic slot simulator in Bar-local coordinates matching EntrySection GridLayout
    function computeBarLocalSlot(targetSec: string, remainingInSec: var, insertBeforeIdx: int): var {
        const horiz = root.isHorizontal;
        const bc = root.barContent;
        const sp = bc ? (bc.spacing ?? 8) : 8;
        const vPad = bc ? (bc.vPadding ?? 0) : 0;
        const barMainLen = horiz ? (root.liveBar?.width ?? root.dragBasePillBand.width) : (root.liveBar?.height ?? root.dragBasePillBand.height);
        const barThick = Math.max(24, Math.round(root.liveBar?.contentWidth ?? (horiz ? root.dragBasePillBand.height : root.dragBasePillBand.width)));
        const pad = root.isWidgetIslands ? root.islandPad : 0;
        const slotSz = root.dragSlotSize;

        let remSum = 0;
        for (let i = 0; i < remainingInSec.length; i++) {
            const it = remainingInSec[i];
            remSum += horiz ? (it.wrapW ?? it.width) : (it.wrapH ?? it.height);
        }
        const totalNewSpan = remSum + slotSz + sp * remainingInSec.length;

        let secStart = vPad;
        if (targetSec === "end")
            secStart = barMainLen - vPad - totalNewSpan;
        else if (targetSec === "center")
            secStart = (barMainLen - totalNewSpan) * 0.5;

        let beforeSum = 0;
        const clampedIns = Math.max(0, Math.min(remainingInSec.length, insertBeforeIdx));
        for (let i = 0; i < clampedIns; i++) {
            const it = remainingInSec[i];
            beforeSum += (horiz ? (it.wrapW ?? it.width) : (it.wrapH ?? it.height)) + sp;
        }
        const slotWrapStart = secStart + beforeSum;
        const slotPillSize = root.isWidgetIslands ? Math.max(barThick, slotSz + pad * 2) : slotSz;
        const slotAxisStart = slotWrapStart + (slotSz - slotPillSize) * 0.5;
        return {
            axisStart: Math.round(slotAxisStart),
            axisSize: Math.round(slotPillSize),
            wrapCenter: slotWrapStart + slotSz * 0.5
        };
    }

    function updateDrag(pointerX: real, pointerY: real): void {
        if (!root.isDragging)
            return;

        root.pointerX = pointerX;
        root.pointerY = pointerY;
        root.ghostX = pointerX - root.dragGrabOffX;
        root.ghostY = pointerY - root.dragGrabOffY;

        const band = root.dragBasePillBand.width > 0 ? root.dragBasePillBand : root.barPillBand;
        const bc = root.barContent;
        const isExisting = root.dragSourceType === "bar" || root.dragSourceType === "autoNotch";

        // 1. Check Available Tray drop-to-remove zone first for existing bar items
        if (isExisting && root.availableTrayItem) {
            const tr = root.availableTrayItem.mapToItem(root, 0, 0);
            const trayPad = 16;
            if (pointerX >= tr.x - trayPad && pointerX <= tr.x + root.availableTrayItem.width + trayPad
                && pointerY >= tr.y - trayPad && pointerY <= tr.y + root.availableTrayItem.height + trayPad) {
                root.dropZone = "available";
                root.dropIndex = -1;
                root.slotIndVisible = false;
                root.lastDetached = true;
                root.promoteNotchAfterDrop = false;
                if (bc) {
                    bc.editPreview = {
                        active: true,
                        canceling: false,
                        sourceType: root.dragSourceType,
                        sourceSection: root.dragSourceSection,
                        sourceRepeaterIndex: root.dragSourceRepeaterIndex,
                        sourceConfigIndex: root.dragSourceIndex,
                        compId: root.dragCompId,
                        targetSection: "",
                        targetRepeaterSlot: -1,
                        targetSlotSize: root.dragSlotSize,
                        slotAxisStart: 0,
                        slotAxisSize: 0,
                        dragDeltaAxis: 0,
                        dragDeltaCross: 0,
                        removing: true
                    };
                }
                return;
            }
        }

        const horiz = root.isHorizontal;
        const axis = horiz ? pointerX : pointerY;
        const barStart = horiz ? band.x : band.y;
        const barLen = Math.max(1, horiz ? band.width : band.height);
        const crossDist = horiz
            ? (pointerY < band.y ? (band.y - pointerY) : (pointerY > band.y + band.height ? (pointerY - (band.y + band.height)) : 0))
            : (pointerX < band.x ? (band.x - pointerX) : (pointerX > band.x + band.width ? (pointerX - (band.x + band.width)) : 0));
        const mainDist = horiz
            ? (pointerX < band.x ? (band.x - pointerX) : (pointerX > band.x + band.width ? (pointerX - (band.x + band.width)) : 0))
            : (pointerY < band.y ? (band.y - pointerY) : (pointerY > band.y + band.height ? (pointerY - (band.y + band.height)) : 0));

        // 2. Easy peel-off hysteresis measured against unpadded barPillBand
        let attached = false;
        if (isExisting) {
            if (root.lastDetached)
                attached = crossDist < 16 && mainDist <= 36;
            else
                attached = crossDist <= 26 && mainDist <= 48;
        } else {
            attached = band.width > 0 && band.height > 0 && crossDist <= 44 && mainDist <= 24;
        }

        if (!attached) {
            root.dropZone = isExisting ? "remove" : "";
            root.dropIndex = -1;
            root.slotIndVisible = false;
            root.lastDetached = true;
            root.promoteNotchAfterDrop = false;
            if (bc) {
                if (isExisting) {
                    bc.editPreview = {
                        active: true,
                        canceling: false,
                        sourceType: root.dragSourceType,
                        sourceSection: root.dragSourceSection,
                        sourceRepeaterIndex: root.dragSourceRepeaterIndex,
                        sourceConfigIndex: root.dragSourceIndex,
                        compId: root.dragCompId,
                        targetSection: "",
                        targetRepeaterSlot: -1,
                        targetSlotSize: root.dragSlotSize,
                        slotAxisStart: 0,
                        slotAxisSize: 0,
                        dragDeltaAxis: 0,
                        dragDeltaCross: 0,
                        removing: true
                    };
                } else {
                    bc.editPreview = null;
                }
            }
            return;
        }

        root.lastDetached = false;

        // 3. Magnetic 3-Zone resolution (start / center / end) with ±8px hysteresis
        const candidatesAll = root.dragBaseItems.filter(it =>
            !(root.dragSourceType === "bar" && it.section === root.dragSourceSection && it.configIndex === root.dragSourceIndex)
            && !(root.dragSourceType === "autoNotch" && it.section === "autoNotch")
        );

        function secBounds(secKey) {
            let minA = 1e9, maxA = -1e9, found = false;
            for (let i = 0; i < candidatesAll.length; i++) {
                const it = candidatesAll[i];
                const match = secKey === "center" ? (it.section === "center" || it.section === "autoNotch") : (it.section === secKey);
                if (!match)
                    continue;
                const s = horiz ? it.pillX : it.pillY;
                const e = s + (horiz ? it.pillW : it.pillH);
                minA = Math.min(minA, s);
                maxA = Math.max(maxA, e);
                found = true;
            }
            return { valid: found, start: minA, end: maxA };
        }

        const bStart = secBounds("start");
        const bCenter = secBounds("center");
        const bEnd = secBounds("end");

        let divLeft = barStart + barLen * 0.34;
        let divRight = barStart + barLen * 0.66;
        if (bCenter.valid) {
            divLeft = bStart.valid ? ((bStart.end + bCenter.start) * 0.5) : Math.max(barStart + 40, bCenter.start - 48);
            divRight = bEnd.valid ? ((bCenter.end + bEnd.start) * 0.5) : Math.min(barStart + barLen - 40, bCenter.end + 48);
        } else {
            if (bStart.valid && bEnd.valid) {
                const mid = (bStart.end + bEnd.start) * 0.5;
                const span = Math.max(64, bEnd.start - bStart.end);
                divLeft = mid - Math.min(120, span * 0.28);
                divRight = mid + Math.min(120, span * 0.28);
            } else if (bStart.valid) {
                divLeft = Math.min(barStart + barLen * 0.42, bStart.end + 48);
                divRight = barStart + barLen * 0.72;
            } else if (bEnd.valid) {
                divLeft = barStart + barLen * 0.28;
                divRight = Math.max(barStart + barLen * 0.58, bEnd.start - 48);
            }
        }
        if (divRight < divLeft + 44) {
            const m = (divLeft + divRight) * 0.5;
            divLeft = m - 22;
            divRight = m + 22;
        }

        const zHyst = 8;
        let targetSec = "center";
        if (root.lastTargetSection === "start")
            targetSec = axis <= divLeft + zHyst ? "start" : (axis >= divRight ? "end" : "center");
        else if (root.lastTargetSection === "end")
            targetSec = axis >= divRight - zHyst ? "end" : (axis <= divLeft ? "start" : "center");
        else if (root.lastTargetSection === "center")
            targetSec = axis < divLeft - zHyst ? "start" : (axis > divRight + zHyst ? "end" : "center");
        else
            targetSec = axis < divLeft ? "start" : (axis > divRight ? "end" : "center");

        // 4. Slot resolution within targetSec with ±6px midpoint hysteresis
        const inSec = candidatesAll.filter(it =>
            targetSec === "center" ? (it.section === "center" || it.section === "autoNotch") : (it.section === targetSec)
        );
        inSec.sort((a, b) => horiz ? (a.x - b.x) : (a.y - b.y));

        const sHyst = root.lastTargetSection === targetSec ? 6 : 0;
        let insertBefore = inSec.length;
        for (let i = 0; i < inSec.length; i++) {
            const it = inSec[i];
            const mid = horiz ? (it.x + it.width * 0.5) : (it.y + it.height * 0.5);
            const bias = (i < root.lastTargetRepeaterSlot) ? -sHyst : sHyst;
            if (axis < mid + bias) {
                insertBefore = i;
                break;
            }
        }

        // Map to config index & exact repeater slot
        let targetRepSlot = insertBefore;
        let targetCfgIdx = 0;
        let promoteAfter = false;

        if (targetSec === "center") {
            const autoIdx = inSec.findIndex(it => it.section === "autoNotch");
            if (autoIdx >= 0 && insertBefore > autoIdx) {
                promoteAfter = true;
                targetCfgIdx = root.viewCfg.bar.entries.center.values.length;
                targetRepSlot = (bc && bc.centerSection ? bc.centerSection.count : 0) + 1;
            } else {
                const cfgList = root.viewCfg.bar.entries.center.values;
                const realInSec = inSec.filter(it => it.section !== "autoNotch");
                if (insertBefore <= 0) {
                    targetCfgIdx = realInSec.length > 0 ? realInSec[0].configIndex : 0;
                    targetRepSlot = realInSec.length > 0 ? realInSec[0].repeaterIndex : 0;
                } else if (insertBefore >= realInSec.length) {
                    const lastR = realInSec[realInSec.length - 1];
                    targetCfgIdx = lastR ? (lastR.configIndex + 1) : (cfgList ? cfgList.length : 0);
                    targetRepSlot = lastR ? (lastR.repeaterIndex + 1) : 0;
                } else {
                    targetCfgIdx = realInSec[insertBefore].configIndex;
                    targetRepSlot = realInSec[insertBefore].repeaterIndex;
                }
            }
        } else {
            const cfgList = root.viewCfg.bar.entries[targetSec].values;
            if (inSec.length === 0) {
                targetCfgIdx = 0;
                targetRepSlot = 0;
            } else if (insertBefore <= 0) {
                targetCfgIdx = inSec[0].configIndex;
                targetRepSlot = inSec[0].repeaterIndex;
            } else if (insertBefore >= inSec.length) {
                const lastIt = inSec[inSec.length - 1];
                targetCfgIdx = lastIt.configIndex + 1;
                targetRepSlot = lastIt.repeaterIndex + 1;
            } else {
                targetCfgIdx = inSec[insertBefore].configIndex;
                targetRepSlot = inSec[insertBefore].repeaterIndex;
            }
            if (targetCfgIdx < 0)
                targetCfgIdx = 0;
            if (cfgList && targetCfgIdx > cfgList.length)
                targetCfgIdx = cfgList.length;
        }

        root.lastTargetSection = targetSec;
        root.lastTargetRepeaterSlot = insertBefore;
        root.promoteNotchAfterDrop = promoteAfter;
        root.dropZone = targetSec;
        root.dropIndex = targetCfgIdx;

        // 5. Compute pointer deltas (1:1 main-axis follow, INWARD rubber-band at edges, smooth 22px cross peel)
        const rawDeltaAxis = horiz ? (pointerX - root.dragStartPointerX) : (pointerY - root.dragStartPointerY);
        const rawDeltaCross = horiz ? (pointerY - root.dragCrossCenter) : (pointerX - root.dragCrossCenter);
        let dAxis = rawDeltaAxis;
        if (axis < barStart + 12)
            dAxis += (barStart + 12 - axis) * 0.72;
        else if (axis > barStart + barLen - 12)
            dAxis -= (axis - (barStart + barLen - 12)) * 0.72;
        const dCross = dampOvershoot(rawDeltaCross, 22);
        root.currentDragDeltaAxis = dAxis;
        root.currentDragDeltaCross = dCross;

        // 6. Compute exact deterministic Bar-local landing slot coordinates (zero overlap with Notch/Clock!)
        const slotLocal = computeBarLocalSlot(targetSec, inSec, insertBefore);
        root.lastSlotCenterScene = barStart + slotLocal.wrapCenter;
        root.slotIndVisible = true;

        // 7. Push atomic live edit preview to Bar.qml so widgets, islands, and editSlotPill glide in lockstep
        if (bc) {
            bc.editPreview = {
                active: true,
                canceling: false,
                sourceType: root.dragSourceType,
                sourceSection: root.dragSourceSection,
                sourceRepeaterIndex: root.dragSourceRepeaterIndex,
                sourceConfigIndex: root.dragSourceIndex,
                compId: root.dragCompId,
                targetSection: targetSec,
                targetRepeaterSlot: targetRepSlot,
                targetSlotSize: root.dragSlotSize,
                slotAxisStart: slotLocal.axisStart,
                slotAxisSize: slotLocal.axisSize,
                dragDeltaAxis: dAxis,
                dragDeltaCross: dCross,
                removing: false
            };
        }
    }

    function commitDrag(): void {
        if (!root.isDragging)
            return;
        const srcType = root.dragSourceType;
        const srcSec = root.dragSourceSection;
        const srcIdx = root.dragSourceIndex;
        const compId = root.dragCompId;
        const enabledFlag = root.dragEntryEnabled;
        const zone = root.dropZone;
        const idx = root.dropIndex;
        const promoteAfter = root.promoteNotchAfterDrop;
        const bc = root.barContent;
        const horiz = root.isHorizontal;

        if ((zone === "available" || zone === "remove") && (srcType === "bar" || srcType === "autoNotch")) {
            resetDragImmediate(true);
            removeEntry(srcType === "autoNotch" ? "autoNotch" : srcSec, srcIdx);
            return;
        }

        if (promoteAfter && (zone === "center" || zone === "")) {
            if (bc) {
                bc.editAnimSiblings = false;
                bc.editPreview = null;
            }
            promoteAutoNotchAndInsertAfter(srcType, srcSec, srcIdx, compId, enabledFlag);
            resetDragImmediate(false);
            return;
        }

        if (zone === "start" || zone === "center" || zone === "end") {
            if (srcType === "bar" && srcSec === zone && (idx === srcIdx || idx === srcIdx + 1)) {
                cancelDrag();
                return;
            }

            const curVisCenter = horiz
                ? (root.ghostX + root.dragGrabOffX)
                : (root.ghostY + root.dragGrabOffY);
            const settleAxis = (srcType === "available")
                ? Math.max(-180, Math.min(180, curVisCenter - root.lastSlotCenterScene))
                : 0;
            const settleCross = root.currentDragDeltaCross;
            const fromScale = srcType === "available" ? 0.94 : 1.07;

            if (bc) {
                bc.editAnimSiblings = false;
                bc.editPreview = null;
            }

            if (srcType === "available" || srcType === "autoNotch")
                insertEntryAt(zone, srcType === "autoNotch" ? "notch" : compId, idx);
            else if (srcType === "bar")
                moveEntryAcross(srcSec, srcIdx, zone, idx);

            if (bc && typeof bc.playDropSettle === "function")
                bc.playDropSettle(srcType === "autoNotch" ? "notch" : compId, settleAxis, settleCross, fromScale);

            resetDragImmediate(false);
            return;
        }

        cancelDrag();
    }

    function cancelDrag(): void {
        const bc = root.barContent;
        const wasExisting = root.dragSourceType === "bar" || root.dragSourceType === "autoNotch";
        const wasAttached = !root.lastDetached;

        root.isDragging = false;
        root.dropZone = "";
        root.dropIndex = -1;
        root.slotIndVisible = false;
        root.promoteNotchAfterDrop = false;
        root.hudHost?.setDragArmed?.(false);

        if (wasExisting && wasAttached && bc && bc.editPreview) {
            bc.editAnimSiblings = true;
            bc.editPreview = {
                active: true,
                canceling: true,
                sourceType: root.dragSourceType,
                sourceSection: root.dragSourceSection,
                sourceRepeaterIndex: root.dragSourceRepeaterIndex,
                sourceConfigIndex: root.dragSourceIndex,
                compId: root.dragCompId,
                targetSection: root.dragSourceSection,
                targetRepeaterSlot: root.dragSourceRepeaterIndex,
                targetSlotSize: root.dragSlotSize,
                slotAxisStart: 0,
                slotAxisSize: 0,
                dragDeltaAxis: 0,
                dragDeltaCross: 0,
                removing: false
            };
            root.cancelingDrag = true;
            cancelSpringTimer.restart();
            return;
        }

        if (bc && typeof bc.clearEditPreview === "function")
            bc.clearEditPreview();
        root.cancelingDrag = true;
        cancelAnim.restart();
    }

    Component.onCompleted: scheduleRefresh()
    Component.onDestruction: {
        if (root.barContent && typeof root.barContent.clearEditPreview === "function")
            root.barContent.clearEditPreview();
        root.hudHost?.setDragArmed?.(false);
    }
    onLiveBarChanged: scheduleRefresh()
    onVisibleChanged: {
        if (visible)
            scheduleRefresh();
        else {
            closeInspector();
            resetDragImmediate(true);
        }
    }

    Timer {
        id: refreshTimer

        interval: 20
        repeat: false
        onTriggered: root.refreshLayout()
    }

    Timer {
        id: cancelSpringTimer

        interval: 240
        repeat: false
        onTriggered: {
            if (!root.isDragging)
                root.resetDragImmediate(true);
        }
    }

    Connections {
        target: root.liveBar
        ignoreUnknownSignals: true

        function onXChanged(): void { root.scheduleRefresh(); }
        function onYChanged(): void { root.scheduleRefresh(); }
        function onWidthChanged(): void { root.scheduleRefresh(); }
        function onHeightChanged(): void { root.scheduleRefresh(); }
        function onPositionChanged(): void {
            root.closeInspector();
            root.scheduleRefresh();
        }
        function onContentWidthChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: root.liveNotch
        ignoreUnknownSignals: true

        function onXChanged(): void { root.scheduleRefresh(); }
        function onYChanged(): void { root.scheduleRefresh(); }
        function onWidthChanged(): void { root.scheduleRefresh(); }
        function onHeightChanged(): void { root.scheduleRefresh(); }
        function onVisibleChanged(): void { root.scheduleRefresh(); }
        function onInlineInTopBarChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: root.barContent
        ignoreUnknownSignals: true

        function on_EntriesVersionChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: root.barContent?.startSection ?? null
        ignoreUnknownSignals: true

        function onXChanged(): void { root.scheduleRefresh(); }
        function onYChanged(): void { root.scheduleRefresh(); }
        function onWidthChanged(): void { root.scheduleRefresh(); }
        function onHeightChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: root.barContent?.centerSection ?? null
        ignoreUnknownSignals: true

        function onXChanged(): void { root.scheduleRefresh(); }
        function onYChanged(): void { root.scheduleRefresh(); }
        function onWidthChanged(): void { root.scheduleRefresh(); }
        function onHeightChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: root.barContent?.endSection ?? null
        ignoreUnknownSignals: true

        function onXChanged(): void { root.scheduleRefresh(); }
        function onYChanged(): void { root.scheduleRefresh(); }
        function onWidthChanged(): void { root.scheduleRefresh(); }
        function onHeightChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: GlobalConfig.appearance
        ignoreUnknownSignals: true

        function onScaleChanged(): void { root.scheduleRefresh(); }
        function onIslandsChanged(): void { root.scheduleRefresh(); }
        function onIslandModeChanged(): void { root.scheduleRefresh(); }
        function onIslandBarPaddingChanged(): void { root.scheduleRefresh(); }
        function onIslandWidgetGapChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: root.viewCfg.bar.entries.start
        function onValuesChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: root.viewCfg.bar.entries.center
        function onValuesChanged(): void { root.scheduleRefresh(); }
    }

    Connections {
        target: root.viewCfg.bar.entries.end
        function onValuesChanged(): void { root.scheduleRefresh(); }
    }

    // Pure visual remove pills ONLY for explicitly placed flex spacers (no MouseAreas inside Repeater!)
    Repeater {
        model: root.spacerItems

        delegate: Item {
            id: spacerGap

            required property var modelData
            readonly property bool hovered: !root.isDragging && root.hoveredSpacerKey === root.spacerKey(modelData)

            x: modelData.x
            y: modelData.y
            width: modelData.width
            height: modelData.height
            visible: !root.isDragging && spacerGap.hovered
            z: 5

            StyledRect {
                anchors.centerIn: parent
                width: 22
                height: 22
                radius: 11
                color: barDragCatcher.hoveringSpacerClose ? Colours.palette.error : Colours.palette.surfaceContainerHighest

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "close"
                    fontStyle: root.Tokens.font.icon.size(12).build()
                    color: barDragCatcher.hoveringSpacerClose ? Colours.palette.onError : Colours.palette.onSurfaceVariant
                }
            }
        }
    }

    // Pure visual per-module overlays matched to outer visual pill bounds (ZERO MouseAreas inside Repeater!)
    Repeater {
        model: root.placedItems

        delegate: Item {
            id: modOverlay

            required property var modelData
            readonly property bool isSelected: root.inspectorOpen
                && root.selectedSection === modelData.section
                && root.selectedIndex === modelData.configIndex
            readonly property bool hovered: !root.isDragging && root.hoveredItemKey === root.itemKey(modelData)

            x: modelData.pillX
            y: modelData.pillY
            width: modelData.pillW
            height: modelData.pillH
            z: modOverlay.hovered || modOverlay.isSelected ? 6 : 2

            // Soft borderless tonal pill highlight (hidden during active drag)
            StyledRect {
                anchors.fill: parent
                radius: root.Tokens.rounding.full
                opacity: root.isDragging ? 0.0 : (modOverlay.isSelected ? 0.42 : (modOverlay.hovered ? 0.24 : 0.0))
                color: Colours.palette.primaryContainer

                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
            }

            // Clamped hover label pill floating cleanly off bar edge
            StyledRect {
                id: tipChip

                readonly property real rawX: root.isHorizontal
                    ? ((modOverlay.width - width) * 0.5)
                    : (root.barPosition === "left" ? (modOverlay.width + 8) : (-width - 8))
                readonly property real rawY: root.isHorizontal
                    ? (root.barPosition === "top" ? (modOverlay.height + 8) : (-height - 8))
                    : ((modOverlay.height - height) * 0.5)
                readonly property real clampedAbsX: Math.max(8, Math.min(root.width - width - 8, modOverlay.x + rawX))
                readonly property real clampedAbsY: Math.max(8, Math.min(root.height - height - 8, modOverlay.y + rawY))

                visible: modOverlay.hovered && !root.isDragging && !modOverlay.isSelected
                z: 10
                implicitWidth: Math.round(tipLbl.implicitWidth + 16)
                implicitHeight: 22
                radius: root.Tokens.rounding.full
                color: Qt.alpha(Colours.palette.surfaceContainerHighest, 0.96)
                x: Math.round(clampedAbsX - modOverlay.x)
                y: Math.round(clampedAbsY - modOverlay.y)

                StyledText {
                    id: tipLbl

                    anchors.centerIn: parent
                    text: root.labelFor(modOverlay.modelData.id)
                    color: Colours.palette.onSurface
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                }
            }
        }
    }

    // Single permanent input & drag controller (NEVER destroyed by Repeater rebuilds mid-drag!)
    MouseArea {
        id: barDragCatcher

        property bool pressActive: false
        property bool hoveringSpacerClose: false
        property var pressedItem: null
        property var pressedSpacer: null
        property real pressX: 0
        property real pressY: 0
        property real grabX: 0
        property real grabY: 0

        z: 20
        x: (pressActive || root.isDragging) ? 0 : root.barStripRect.x
        y: (pressActive || root.isDragging) ? 0 : root.barStripRect.y
        width: (pressActive || root.isDragging) ? root.width : root.barStripRect.width
        height: (pressActive || root.isDragging) ? root.height : root.barStripRect.height
        visible: (pressActive || root.isDragging) || (root.barStripRect.width > 0 && root.barStripRect.height > 0)
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: root.isDragging
            ? Qt.ClosedHandCursor
            : (hoveringSpacerClose ? Qt.PointingHandCursor
                : (root.hoveredItemKey !== "" ? Qt.OpenHandCursor : Qt.ArrowCursor))

        function updateHover(px: real, py: real): void {
            if (root.isDragging || pressActive) {
                root.hoveredItemKey = "";
                root.hoveredSpacerKey = "";
                hoveringSpacerClose = false;
                return;
            }
            const sp = root.hitTestSpacer(px, py);
            if (sp) {
                root.hoveredSpacerKey = root.spacerKey(sp);
                hoveringSpacerClose = root.hitTestSpacerClose(sp, px, py);
                root.hoveredItemKey = "";
                return;
            }
            root.hoveredSpacerKey = "";
            hoveringSpacerClose = false;
            const it = root.hitTestPlacedItem(px, py);
            root.hoveredItemKey = it ? root.itemKey(it) : "";
        }

        onExited: {
            if (!pressActive && !root.isDragging) {
                root.hoveredItemKey = "";
                root.hoveredSpacerKey = "";
                hoveringSpacerClose = false;
            }
        }

        onPressed: mouse => {
            const pt = barDragCatcher.mapToItem(root, mouse.x, mouse.y);
            const hitSp = root.hitTestSpacer(pt.x, pt.y);
            if (hitSp && root.hitTestSpacerClose(hitSp, pt.x, pt.y) && mouse.button === Qt.LeftButton) {
                mouse.accepted = true;
                pressedSpacer = hitSp;
                pressedItem = null;
                pressActive = false;
                root.removeEntry(hitSp.section, hitSp.configIndex);
                return;
            }
            pressedSpacer = null;

            const hit = root.hitTestPlacedItem(pt.x, pt.y);
            if (!hit) {
                pressedItem = null;
                pressActive = false;
                root.closeInspector();
                return;
            }

            if (mouse.button === Qt.MiddleButton) {
                mouse.accepted = true;
                root.removeEntry(hit.section, hit.configIndex);
                return;
            }
            if (mouse.button === Qt.RightButton) {
                mouse.accepted = true;
                root.openInspectorFor(hit);
                return;
            }

            pressedItem = hit;
            pressActive = true;
            pressX = pt.x;
            pressY = pt.y;
            grabX = pt.x - hit.pillX;
            grabY = pt.y - hit.pillY;
            root.hudHost?.setDragArmed?.(true);
        }

        onPositionChanged: mouse => {
            const pt = barDragCatcher.mapToItem(root, mouse.x, mouse.y);
            if (!pressActive) {
                updateHover(pt.x, pt.y);
                return;
            }
            if (!root.isDragging) {
                if (pressedItem && Math.hypot(pt.x - pressX, pt.y - pressY) > 4) {
                    const it = pressedItem;
                    root.beginDrag(
                        it.section === "autoNotch" ? "autoNotch" : "bar",
                        it.section,
                        it.configIndex,
                        it.id,
                        true,
                        it.pillX,
                        it.pillY,
                        it.pillW,
                        it.pillH,
                        pt.x,
                        pt.y,
                        grabX,
                        grabY
                    );
                }
            } else {
                root.updateDrag(pt.x, pt.y);
            }
        }

        onReleased: mouse => {
            if (mouse.button !== Qt.LeftButton)
                return;
            if (!pressActive)
                return;
            const pt = barDragCatcher.mapToItem(root, mouse.x, mouse.y);
            const it = pressedItem;
            pressActive = false;
            pressedItem = null;
            root.hudHost?.setDragArmed?.(false);
            if (root.isDragging) {
                root.updateDrag(pt.x, pt.y);
                root.commitDrag();
            } else if (it) {
                root.openInspectorFor(it);
            }
        }

        onCanceled: {
            pressActive = false;
            pressedItem = null;
            pressedSpacer = null;
            hoveringSpacerClose = false;
            root.hudHost?.setDragArmed?.(false);
            if (root.isDragging)
                root.resetDragImmediate(true);
        }
    }

    // Floating Pill — visible ONLY when adding from Available tray OR pulling off-bar to Remove!
    Item {
        id: dragGhost

        readonly property bool shouldShow: (root.isDragging || root.cancelingDrag)
            && (root.dragSourceType === "available" || root.isRemovingOverTray)

        z: 40
        x: Math.round(root.isRemovingOverTray ? (root.pointerX - width * 0.5) : root.ghostX)
        y: Math.round(root.isRemovingOverTray ? (root.pointerY - height * 0.5) : root.ghostY)
        width: Math.max(76, Math.round(Math.max(root.ghostW, ghostRow.implicitWidth + 24)))
        height: Math.round(root.ghostH)
        visible: shouldShow
        opacity: shouldShow ? (root.isDragging ? 0.96 : 0.0) : 0.0
        scale: root.isRemovingOverTray ? 1.04 : (root.slotIndVisible && root.dragSourceType === "available" ? 0.90 : (root.isDragging ? 1.02 : 0.94))

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }

        Behavior on scale {
            Anim {
                type: Anim.FastSpatial
            }
        }

        // Hyprland-safe soft shadow (below ignore_alpha so no dark blur smudge appears)
        Item {
            anchors.fill: parent
            anchors.margins: -12
            layer.enabled: root.shadowEnabled && dragGhost.visible && root.safeShadowOpacity > 0.01
            layer.effect: MultiEffect {
                shadowEnabled: true
                autoPaddingEnabled: false
                blurMax: 12
                shadowBlur: 0.65
                shadowVerticalOffset: 4
                shadowOpacity: root.safeShadowOpacity
                shadowColor: "black"
            }

            StyledRect {
                anchors.fill: parent
                anchors.margins: 12
                radius: root.Tokens.rounding.full
                color: root.isRemovingOverTray
                    ? Colours.palette.errorContainer
                    : Colours.palette.primaryContainer
            }
        }

        StyledRect {
            anchors.fill: parent
            radius: root.Tokens.rounding.full
            color: root.isRemovingOverTray
                ? Colours.palette.errorContainer
                : Colours.palette.primaryContainer

            RowLayout {
                id: ghostRow

                anchors.centerIn: parent
                spacing: 5

                MaterialIcon {
                    Layout.alignment: Qt.AlignVCenter
                    text: root.isRemovingOverTray ? "delete" : root.iconFor(root.dragCompId)
                    fill: 1
                    fontStyle: root.Tokens.font.icon.small
                    color: root.isRemovingOverTray
                        ? Colours.palette.onErrorContainer
                        : Colours.palette.onPrimaryContainer
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    text: root.isRemovingOverTray
                        ? qsTr("Remove %1").arg(root.labelFor(root.dragCompId))
                        : root.labelFor(root.dragCompId)
                    color: root.isRemovingOverTray
                        ? Colours.palette.onErrorContainer
                        : Colours.palette.onPrimaryContainer
                    font: root.Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                }
            }
        }
    }

    ParallelAnimation {
        id: cancelAnim

        NumberAnimation {
            target: root
            property: "ghostX"
            to: root.dragOriginX
            duration: root.Tokens.anim.durations.expressiveFastSpatial
            easing: root.Tokens.anim.expressiveFastSpatial
        }

        NumberAnimation {
            target: root
            property: "ghostY"
            to: root.dragOriginY
            duration: root.Tokens.anim.durations.expressiveFastSpatial
            easing: root.Tokens.anim.expressiveFastSpatial
        }

        onFinished: {
            if (!root.isDragging)
                root.resetDragImmediate(true);
        }
    }

    // Upgraded borderless module inspector with live anchor tracking + quick zone/nudge controls
    BarModuleInspector {
        id: inspectorCard

        z: 35
        hostOverlay: root
        viewCfg: root.viewCfg
        barPosition: root.barPosition
        isHorizontal: root.isHorizontal
        barStripRect: root.barStripRect
        effectiveTransparency: root.effectiveTransparency
        shadowEnabled: root.shadowEnabled
        open: root.inspectorOpen
        selectedSection: root.selectedSection
        selectedIndex: root.selectedIndex
        selectedCompId: root.selectedCompId
        anchorX: root.selectedAnchorX
        anchorY: root.selectedAnchorY
        anchorW: root.selectedAnchorW
        anchorH: root.selectedAnchorH
        canMovePrev: root.canMovePrev
        canMoveNext: root.canMoveNext
        statusIconLabels: root.statusIconLabels
    }
}
