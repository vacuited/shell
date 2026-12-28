pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services
import qs.modules.launcher.items
import qs.modules.launcher.services

Item {
    id: root

    required property SearchBar search
    required property ScreenState screenState
    required property real maxHeight

    readonly property string searchQuery: {
        const prefix = `${GlobalConfig.launcher.actionPrefix}emoji`;
        if (search.text.startsWith(`${prefix} `))
            return search.text.slice(prefix.length + 1);
        return "";
    }

    property string activeCategory: Emojis.recentCount > 0 ? "recent" : "all"
    property string displayedCategory: activeCategory
    property bool _tabsReady: false
    property bool previewLocked: false
    property int hoveredIndex: -1
    property int pressedIndex: -1
    property int currentIndex: gridView.currentIndex

    // Direct cached JS array (zero ScriptModel O(N) diff overhead on 1,980–10,617 items)
    readonly property var currentItems: {
        void Emojis.listRevision;
        return Emojis.getItems(root.displayedCategory, root.searchQuery);
    }

    readonly property int count: currentItems.length
    readonly property var currentItem: gridView.currentItem
    readonly property var selectedData: {
        const vals = root.currentItems;
        if (!vals || vals.length === 0)
            return null;
        const idx = Math.max(0, Math.min(gridView.currentIndex, vals.length - 1));
        return vals[idx] ?? null;
    }
    readonly property var hoveredData: (root.hoveredIndex >= 0 && root.hoveredIndex < root.currentItems.length)
        ? root.currentItems[root.hoveredIndex]
        : null
    readonly property var previewItem: (!root.previewLocked && root.hoveredData) ? root.hoveredData : root.selectedData
    readonly property var activeCategoryInfo: Emojis.getCategoryInfo(root.activeCategory)

    // Compact focused width matching regular launcher (~600px) — zero jarring horizontal resize
    readonly property int preferredTotalWidth: {
        const scr = (QsWindow.window as QsWindow)?.screen;
        const scrMax = scr ? Math.round(scr.width - Config.border.thickness * 2 - Tokens.padding.extraLarge * 4) : 600;
        const baseW = Math.max(580, Math.round(Tokens.sizes.launcher.itemWidth));
        return Math.round(Math.min(baseW, Math.max(460, scrMax)));
    }
    readonly property int preferredTotalHeight: Math.round(Math.min(root.maxHeight, 430))

    implicitWidth: preferredTotalWidth
    implicitHeight: preferredTotalHeight

    onCurrentItemsChanged: {
        root.hoveredIndex = -1;
        root.pressedIndex = -1;
        if (root.currentItems.length === 0)
            gridView.currentIndex = -1;
        else if (gridView.currentIndex < 0)
            gridView.currentIndex = 0;
        else if (gridView.currentIndex >= root.currentItems.length)
            gridView.currentIndex = root.currentItems.length - 1;
    }

    // Smooth fade + scale category switch transition (matches ClipboardList)
    Behavior on displayedCategory {
        enabled: root._tabsReady

        SequentialAnimation {
            ParallelAnimation {
                Anim {
                    target: gridContainer
                    property: "opacity"
                    to: 0
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardAccel
                }
                Anim {
                    target: gridContainer
                    property: "scale"
                    to: 0.96
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardAccel
                }
            }
            PropertyAction {}
            ScriptAction {
                script: {
                    root.hoveredIndex = -1;
                    root.pressedIndex = -1;
                    root.previewLocked = false;
                    gridView.currentIndex = root.currentItems.length > 0 ? 0 : -1;
                    gridView.positionViewAtBeginning();
                }
            }
            ParallelAnimation {
                Anim {
                    target: gridContainer
                    property: "opacity"
                    to: 1
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardDecel
                }
                Anim {
                    target: gridContainer
                    property: "scale"
                    to: 1
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardDecel
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // 2D Grid Navigation & Action API (consumed by Content.qml & inspector)
    // -------------------------------------------------------------------------

    function _clearHoverForNav(): void {
        root.hoveredIndex = -1;
        root.pressedIndex = -1;
        root.previewLocked = false;
    }

    function moveRight(): void {
        if (root.count === 0)
            return;
        _clearHoverForNav();
        if (gridView.currentIndex < root.count - 1)
            gridView.currentIndex++;
        else
            gridView.currentIndex = 0;
    }

    function moveLeft(): void {
        if (root.count === 0)
            return;
        _clearHoverForNav();
        if (gridView.currentIndex > 0)
            gridView.currentIndex--;
        else
            gridView.currentIndex = root.count - 1;
    }

    function moveDown(): void {
        if (root.count === 0)
            return;
        _clearHoverForNav();
        const cols = gridView.columns;
        const next = gridView.currentIndex + cols;
        if (next < root.count)
            gridView.currentIndex = next;
        else
            gridView.currentIndex = root.count - 1;
    }

    function moveUp(): void {
        if (root.count === 0)
            return;
        _clearHoverForNav();
        const cols = gridView.columns;
        const prev = gridView.currentIndex - cols;
        if (prev >= 0)
            gridView.currentIndex = prev;
        else
            gridView.currentIndex = 0;
    }

    function incrementCurrentIndex(): void {
        moveDown();
    }

    function decrementCurrentIndex(): void {
        moveUp();
    }

    function selectIndex(idx: int): void {
        if (idx >= 0 && idx < root.count) {
            root.hoveredIndex = -1;
            gridView.currentIndex = idx;
        }
    }

    function lockSelectIndex(idx: int): void {
        if (idx >= 0 && idx < root.count) {
            root.hoveredIndex = -1;
            root.previewLocked = true;
            gridView.currentIndex = idx;
        }
    }

    function setCategory(catId: string): void {
        if (root.activeCategory === catId)
            return;
        root.activeCategory = catId;
        root.previewLocked = false;
        root.hoveredIndex = -1;
        root.pressedIndex = -1;
    }

    function setCategoryByIndex(idx: int): void {
        const cats = Emojis.categories;
        if (idx >= 0 && idx < cats.length)
            setCategory(cats[idx].id);
    }

    function cycleCategory(delta: int): void {
        const cats = Emojis.categories;
        const cur = Math.max(0, cats.findIndex(c => c.id === root.activeCategory));
        const next = (cur + delta + cats.length) % cats.length;
        setCategory(cats[next].id);
    }

    function searchTag(tag: string): void {
        if (!tag)
            return;
        root.activeCategory = "all";
        root.search.text = `${GlobalConfig.launcher.actionPrefix}emoji ${tag}`;
        root.search.forceActiveFocus();
    }

    function copyItem(item: var): void {
        if (!item)
            return;
        root.screenState.launcher = false;
        Emojis.copyItem(item);
    }

    function pasteItem(item: var): void {
        if (!item)
            return;
        root.screenState.launcher = false;
        Emojis.pasteItem(item);
    }

    function copySelected(): void {
        copyItem(root.selectedData);
    }

    function pasteSelected(): void {
        pasteItem(root.selectedData);
    }

    function toggleFavouriteItem(item: var): void {
        if (!item)
            return;
        Emojis.toggleFavourite(item);
    }

    function toggleFavouriteSelected(): void {
        toggleFavouriteItem(root.previewItem);
    }

    function cycleSkinTone(): void {
        Emojis.cycleSkinTone();
    }

    Component.onCompleted: {
        Emojis.reload();
        root.activeCategory = Emojis.recentCount > 0 ? "recent" : "all";
        Qt.callLater(() => root._tabsReady = true);
    }

    onVisibleChanged: {
        if (visible) {
            root.previewLocked = false;
            root.hoveredIndex = -1;
            root.pressedIndex = -1;
            if (!Emojis.loaded)
                Emojis.reload();
            if (!root.searchQuery && Emojis.recentCount > 0)
                root.activeCategory = "recent";
        }
    }

    onSearchQueryChanged: {
        root.hoveredIndex = -1;
        root.pressedIndex = -1;
        root.previewLocked = false;
        gridView.currentIndex = root.count > 0 ? 0 : -1;
        gridView.positionViewAtBeginning();
    }

    // Compact vertical flow: Emoji Grid -> Slim Inspector Bar -> Centered Bottom Category Tabs
    ColumnLayout {
        anchors.fill: parent
        spacing: Tokens.spacing.small

        // 1. High-density virtualized emoji grid
        Item {
            id: gridContainer

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            GridView {
                id: gridView

                readonly property int columns: Math.max(6, Math.floor((width - 10) / 56))
                property bool doneFakeFlick

                anchors.fill: parent
                cellWidth: Math.max(48, Math.floor((width - 10) / columns))
                cellHeight: cellWidth
                cacheBuffer: 64
                maximumFlickVelocity: 3000
                flickableDirection: Flickable.VerticalFlick
                clip: true

                model: root.currentItems

                rebound: Transition {
                    onRunningChanged: {
                        if (!running && !gridView.doneFakeFlick) {
                            gridView.doneFakeFlick = true;
                            gridView.flick(1, 1);
                            gridView.flick(-1, -1);
                            Qt.callLater(() => gridView.cancelFlick());
                        }
                    }

                    Anim {
                        properties: "x,y"
                    }
                }

                Timer {
                    running: gridView.doneFakeFlick
                    interval: 10
                    onTriggered: gridView.doneFakeFlick = false
                }

                preferredHighlightBegin: 0
                preferredHighlightEnd: height
                highlightRangeMode: GridView.ApplyRange
                highlightFollowsCurrentItem: false

                highlight: Item {
                    visible: gridView.currentItem !== null
                    x: gridView.currentItem?.x ?? 0
                    y: gridView.currentItem?.y ?? 0
                    width: gridView.cellWidth
                    height: gridView.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: root.Tokens.rounding.large
                        color: Colours.palette.primary
                        opacity: 0.16
                    }

                    Behavior on x {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on y {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }
                }

                // Single lightweight animated hover pill (smooth 144 FPS glide, zero per-tile GPU Shapes)
                Rectangle {
                    id: hoverRect

                    readonly property int cols: gridView.columns
                    readonly property int row: root.hoveredIndex >= 0 ? Math.floor(root.hoveredIndex / cols) : 0
                    readonly property int col: root.hoveredIndex >= 0 ? (root.hoveredIndex % cols) : 0
                    readonly property bool active: root.hoveredIndex >= 0 && root.hoveredIndex !== gridView.currentIndex

                    z: -1
                    x: col * gridView.cellWidth + 3
                    y: row * gridView.cellHeight + 3 - (gridView.contentY - gridView.originY)
                    width: gridView.cellWidth - 6
                    height: gridView.cellHeight - 6
                    radius: root.Tokens.rounding.large
                    color: Colours.palette.onSurface
                    opacity: active ? (root.pressedIndex === root.hoveredIndex ? 0.14 : 0.08) : 0

                    Behavior on x {
                        enabled: hoverRect.opacity > 0.01

                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on y {
                        enabled: hoverRect.opacity > 0.01 && !gridView.moving

                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on opacity {
                        Anim {
                            type: Anim.FastEffects
                        }
                    }
                }

                onContentYChanged: {
                    if (gridMouse.containsMouse)
                        gridMouse.updateHover(gridMouse.mouseX, gridMouse.mouseY);
                }

                StyledScrollBar.vertical: StyledScrollBar {
                    flickable: gridView
                }

                delegate: EmojiItem {
                    controller: root
                }
            }

            // Single shared MouseArea for all grid tiles (leaves right 12px gutter for scrollbar)
            MouseArea {
                id: gridMouse

                anchors.fill: parent
                anchors.rightMargin: 12
                enabled: root.count > 0
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: root.hoveredIndex >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

                function indexAtPoint(mx: real, my: real): int {
                    const idx = gridView.indexAt(mx + gridView.contentX, my + gridView.contentY);
                    return (idx >= 0 && idx < root.currentItems.length) ? idx : -1;
                }

                function updateHover(mx: real, my: real): void {
                    const idx = indexAtPoint(mx, my);
                    if (root.hoveredIndex !== idx)
                        root.hoveredIndex = idx;
                }

                onPositionChanged: mouse => updateHover(mouse.x, mouse.y)
                onPressed: mouse => root.pressedIndex = indexAtPoint(mouse.x, mouse.y)
                onReleased: root.pressedIndex = -1
                onCanceled: root.pressedIndex = -1
                onExited: {
                    root.hoveredIndex = -1;
                    root.pressedIndex = -1;
                }
                onWheel: wheel => wheel.accepted = false

                onClicked: mouse => {
                    const idx = indexAtPoint(mouse.x, mouse.y);
                    if (idx < 0)
                        return;
                    const item = root.currentItems[idx];
                    if (!item)
                        return;
                    if (mouse.button === Qt.RightButton) {
                        root.lockSelectIndex(idx);
                    } else if (mouse.button === Qt.MiddleButton) {
                        root.toggleFavouriteItem(item);
                    } else if (mouse.modifiers & Qt.ShiftModifier) {
                        root.pasteItem(item);
                    } else {
                        root.copyItem(item);
                    }
                }
            }

            // Loading indicator on first cold fetch
            LoadingIndicator {
                anchors.centerIn: parent
                implicitSize: 32
                visible: !Emojis.loaded
                animated: visible
            }

            // Inline empty state
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - Tokens.padding.large * 2, 300)
                visible: Emojis.loaded && root.count === 0
                spacing: Tokens.spacing.small

                MaterialIcon {
                    Layout.alignment: Qt.AlignHCenter
                    text: {
                        if (root.displayedCategory === "recent")
                            return "schedule";
                        if (root.displayedCategory === "favourites")
                            return "favorite_border";
                        if (root.searchQuery)
                            return "manage_search";
                        return "emoji_emotions";
                    }
                    color: Colours.palette.onSurfaceVariant
                    fontStyle: Tokens.font.icon.extraLarge
                }

                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: {
                        if (root.displayedCategory === "recent")
                            return qsTr("No recent emojis yet");
                        if (root.displayedCategory === "favourites")
                            return qsTr("No favourite emojis yet");
                        if (root.searchQuery)
                            return qsTr("No matching emojis");
                        return qsTr("No emojis in this category");
                    }
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                    wrapMode: Text.WordWrap
                }

                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: {
                        if (root.displayedCategory === "recent")
                            return qsTr("Emojis and glyphs you copy will show up here");
                        if (root.displayedCategory === "favourites")
                            return qsTr("Press Ctrl+F, middle-click a tile, or click the heart icon");
                        if (root.searchQuery && root.activeCategory !== "all" && root.activeCategory !== "recent")
                            return qsTr("No matches in %1 — try searching all categories").arg(root.activeCategoryInfo.label);
                        if (root.searchQuery)
                            return qsTr("Try another keyword, emoticon, or nf- glyph name");
                        return qsTr("Switch to another category below");
                    }
                    color: Colours.palette.outline
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap
                }

                StyledRect {
                    id: searchAllPill

                    visible: root.searchQuery !== "" && root.activeCategory !== "all" && root.activeCategory !== "recent"
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Tokens.spacing.extraSmall
                    implicitWidth: Math.ceil(searchAllText.implicitWidth) + Tokens.padding.large * 2
                    implicitHeight: 32
                    radius: Tokens.rounding.full
                    color: Colours.palette.primaryContainer

                    StateLayer {
                        radius: searchAllPill.radius
                        color: Colours.palette.onPrimaryContainer
                        onClicked: root.setCategory("all")
                    }

                    StyledText {
                        id: searchAllText

                        anchors.centerIn: parent
                        text: qsTr("Search all categories")
                        font: Tokens.font.label.medium
                        color: Colours.palette.onPrimaryContainer
                    }
                }
            }
        }

        // 2. Compact single-row M3 tonal inspector bar
        EmojiPreview {
            Layout.fillWidth: true
            Layout.fillHeight: false
            item: root.previewItem
            controller: root
        }

        // 3. Bottom category bar: centered M3 sliding-underline icon tabs (matches WallpaperList)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 37

            Flickable {
                id: tabsFlickable

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.min(parent.width, tabsRow.implicitWidth)
                contentWidth: tabsRow.implicitWidth
                contentHeight: height
                flickableDirection: Flickable.HorizontalFlick
                clip: true

                Row {
                    id: tabsRow

                    spacing: 4

                    Repeater {
                        id: tabsRepeater

                        model: Emojis.categories

                        delegate: Item {
                            id: tab

                            required property var modelData
                            required property int index

                            readonly property bool current: root.activeCategory === tab.modelData.id
                            readonly property int badgeCount: tab.modelData.id === "favourites" ? Emojis.favouriteCount : 0

                            implicitWidth: badgeCount > 0 ? Math.max(44, Math.ceil(tabIconRow.implicitWidth) + 12) : 34
                            implicitHeight: 30

                            CustomMouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                function onWheel(event: WheelEvent): void {
                                    if (event.angleDelta.y < 0 || event.angleDelta.x < 0)
                                        root.cycleCategory(1);
                                    else if (event.angleDelta.y > 0 || event.angleDelta.x > 0)
                                        root.cycleCategory(-1);
                                }

                                StateLayer {
                                    anchors.fill: parent
                                    radius: root.Tokens.rounding.medium
                                    color: tab.current ? Colours.palette.primary : Colours.palette.onSurface
                                    onClicked: root.setCategory(tab.modelData.id)
                                }
                            }

                            Row {
                                id: tabIconRow

                                anchors.centerIn: parent
                                spacing: 3

                                MaterialIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tab.modelData.icon
                                    fill: tab.current ? 1 : 0
                                    color: tab.current ? Colours.palette.primary : Colours.palette.onSurfaceVariant
                                    fontStyle: root.Tokens.font.icon.small

                                    Behavior on fill {
                                        Anim {
                                            type: Anim.FastEffects
                                        }
                                    }
                                }

                                StyledText {
                                    visible: tab.badgeCount > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(tab.badgeCount)
                                    color: tab.current ? Qt.alpha(Colours.palette.primary, 0.85) : Colours.palette.outline
                                    font: root.Tokens.font.label.small
                                }
                            }
                        }
                    }
                }

                Item {
                    id: indicator

                    objectName: "emojiTabIndicator"

                    readonly property int currentIndex: Math.max(0, Emojis.categories.findIndex(c => c.id === root.activeCategory))
                    readonly property Item currentTab: {
                        void tabsRepeater.count;
                        return tabsRepeater.itemAt(currentIndex);
                    }

                    anchors.top: tabsRow.bottom
                    anchors.topMargin: 4
                    implicitWidth: currentTab ? currentTab.implicitWidth : 0
                    implicitHeight: 3
                    x: currentTab ? tabsRow.x + currentTab.x : 0
                    clip: true

                    onCurrentIndexChanged: {
                        if (currentTab) {
                            const targetX = currentTab.x;
                            const targetWidth = currentTab.implicitWidth;
                            if (targetX < tabsFlickable.contentX)
                                tabsFlickable.contentX = targetX;
                            else if (targetX + targetWidth > tabsFlickable.contentX + tabsFlickable.width)
                                tabsFlickable.contentX = targetX + targetWidth - tabsFlickable.width;
                        }
                    }

                    StyledRect {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        implicitHeight: parent.implicitHeight * 2
                        color: Colours.palette.primary
                        radius: Tokens.rounding.full
                    }

                    Behavior on x {
                        enabled: root._tabsReady

                        Anim {}
                    }

                    Behavior on implicitWidth {
                        enabled: root._tabsReady

                        Anim {}
                    }
                }
            }
        }
    }
}
