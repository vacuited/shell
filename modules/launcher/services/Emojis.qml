pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import qs.services
import qs.utils

Singleton {
    id: root

    // Public reactive state (backward-compatible with existing Emojis contracts)
    property var items: []
    property var frequencies: ({})
    property bool _loaded: false
    property bool loaded: false
    property int revision: 0
    property int listRevision: 0
    property int favRevision: 0

    // Preferences & live counters
    property int skinToneIndex: 0
    property int favouriteCount: 0
    property int recentCount: 0
    property int totalEmojiCount: 0
    property int totalGlyphCount: 0

    readonly property string freqPath: `${Paths.config}/emoji-frequencies.json`
    readonly property string prefsPath: `${Paths.config}/emoji-prefs.json`

    readonly property var categories: [
        { id: "recent", label: qsTr("Recent"), icon: "schedule" },
        { id: "favourites", label: qsTr("Favourites"), icon: "favorite" },
        { id: "all", label: qsTr("All"), icon: "apps" },
        { id: "smileys", label: qsTr("Smileys"), icon: "mood" },
        { id: "people", label: qsTr("People"), icon: "waving_hand" },
        { id: "nature", label: qsTr("Nature"), icon: "pets" },
        { id: "food", label: qsTr("Food"), icon: "restaurant" },
        { id: "travel", label: qsTr("Travel"), icon: "flight" },
        { id: "activities", label: qsTr("Activities"), icon: "sports_esports" },
        { id: "objects", label: qsTr("Objects"), icon: "lightbulb" },
        { id: "symbols", label: qsTr("Symbols"), icon: "interests" },
        { id: "flags", label: qsTr("Flags"), icon: "flag" },
        { id: "glyphs", label: qsTr("Nerd Font"), icon: "terminal" }
    ]

    readonly property var skinTones: [
        { id: 0, mod: "", label: qsTr("Default"), color: "#FFCC4D" },
        { id: 1, mod: "\uD83C\uDFFB", label: qsTr("Light"), color: "#FADCBC" },
        { id: 2, mod: "\uD83C\uDFFC", label: qsTr("Medium-Light"), color: "#E0BB95" },
        { id: 3, mod: "\uD83C\uDFFD", label: qsTr("Medium"), color: "#BF8F68" },
        { id: 4, mod: "\uD83C\uDFFE", label: qsTr("Medium-Dark"), color: "#9B643D" },
        { id: 5, mod: "\uD83C\uDFFF", label: qsTr("Dark"), color: "#594539" }
    ]

    // Internal caches (plain JS object for mutable cache slots so lazy fills inside QML bindings never trigger notify loops)
    property var _byCategory: ({})
    property var _browseOrder: []
    property var _favSet: ({})
    readonly property var _cache: ({
        sortedAll: [],
        sortedAllDirty: true,
        recent: [],
        recentDirty: true,
        recentOrder: [],
        details: ({})
    })
    property bool _prefsLoaded: false
    property bool _freqsLoaded: false

    // -------------------------------------------------------------------------
    // Unicode Fitzpatrick Emoji_Modifier_Base helpers
    // -------------------------------------------------------------------------

    readonly property var _modBaseRanges: [
        [0x261D, 0x261D], [0x26F9, 0x26F9], [0x270A, 0x270D],
        [0x1F385, 0x1F385], [0x1F3C2, 0x1F3C4], [0x1F3C7, 0x1F3C7], [0x1F3CA, 0x1F3CC],
        [0x1F442, 0x1F443], [0x1F446, 0x1F450], [0x1F466, 0x1F478], [0x1F47C, 0x1F47C],
        [0x1F481, 0x1F483], [0x1F485, 0x1F487], [0x1F4AA, 0x1F4AA],
        [0x1F574, 0x1F575], [0x1F57A, 0x1F57A], [0x1F590, 0x1F590],
        [0x1F595, 0x1F596], [0x1F645, 0x1F647], [0x1F64B, 0x1F64F], [0x1F6A3, 0x1F6A3],
        [0x1F6B4, 0x1F6B6], [0x1F6C0, 0x1F6C0], [0x1F6CC, 0x1F6CC],
        [0x1F90C, 0x1F90C], [0x1F90F, 0x1F90F], [0x1F918, 0x1F91F],
        [0x1F926, 0x1F926], [0x1F930, 0x1F939], [0x1F93D, 0x1F93E], [0x1F977, 0x1F977],
        [0x1F9B5, 0x1F9B6], [0x1F9B8, 0x1F9B9], [0x1F9BB, 0x1F9BB], [0x1F9CD, 0x1F9CF],
        [0x1F9D1, 0x1F9DD], [0x1FAC3, 0x1FAC5], [0x1FAF0, 0x1FAF8]
    ]

    readonly property var _nfPackLabels: ({
        md: "Material Design",
        fa: "Font Awesome",
        fae: "Font Awesome Ext",
        cod: "Codicons",
        dev: "Devicons",
        oct: "Octicons",
        weather: "Weather Icons",
        seti: "Seti UI",
        linux: "Font Logos",
        custom: "Custom",
        ple: "Powerline Extra",
        pl: "Powerline",
        pom: "Pomicons",
        iec: "IEC Power",
        extra: "Extra",
        indent: "Indent"
    })

    readonly property var _emoticonSet: ({
        "xD": true, "XD": true, "D:": true, "O:)": true, "0:)": true, "</3": true, "<3": true,
        "o_O": true, "O_o": true, "-_-": true, "^_^": true, "B)": true, "8)": true,
        ":/": true, ":\\": true, ":|": true, ":(": true, ":)": true, ":D": true,
        ":P": true, ":p": true, ";)": true, ";P": true, ";p": true, ":O": true, ":o": true,
        ":*": true, ":x": true, ":X": true, ":')": true, ":'D": true, ":>": true, ":<": true,
        ":#": true, ":&": true, ":B": true, ":L": true, ":l": true, ":Z": true, ":z": true,
        ":j": true, ":?": true, "%(": true
    })

    function _codePoints(str: string): var {
        const cps = [];
        for (let i = 0; i < str.length; ) {
            const cp = str.codePointAt(i);
            cps.push(cp);
            i += cp > 0xFFFF ? 2 : 1;
        }
        return cps;
    }

    function _isModBase(cp: int): bool {
        const ranges = root._modBaseRanges;
        for (let i = 0; i < ranges.length; i++) {
            const r = ranges[i];
            if (cp >= r[0] && cp <= r[1])
                return true;
        }
        return false;
    }

    function _supportsSingleSkinTone(ch: string): bool {
        const cps = _codePoints(ch);
        if (cps.length === 0 || !_isModBase(cps[0]))
            return false;
        // Exclude multi-person / paired base codepoints (bunny ears, kiss, couple, wrestling)
        if (cps[0] === 0x1F46F || cps[0] === 0x1F48F || cps[0] === 0x1F491 || cps[0] === 0x1F93C)
            return false;
        // Skip multi-person ZWJ sequences (families, handshakes, holding hands)
        for (let i = 1; i < cps.length; i++) {
            const c = cps[i];
            if (_isModBase(c) || c === 0x1F91D || c === 0x2764 || c === 0x1F48B)
                return false;
        }
        return true;
    }

    function _isPuaCodePoint(cp: int): bool {
        return (cp >= 0xE000 && cp <= 0xF8FF) || (cp >= 0xF0000 && cp <= 0xFFFFD) || (cp >= 0x100000 && cp <= 0x10FFFD);
    }

    function applySkinTone(ch: string, toneIdx: int): string {
        if (!ch || toneIdx <= 0 || toneIdx >= root.skinTones.length)
            return ch || "";
        const mod = root.skinTones[toneIdx].mod;
        if (!mod)
            return ch;
        const cps = _codePoints(ch);
        if (cps.length === 0)
            return ch;
        let out = String.fromCodePoint(cps[0]);
        let idx = 1;
        // Strip variation selector-16 right before Fitzpatrick modifier per Unicode spec
        if (idx < cps.length && cps[idx] === 0xFE0F)
            idx++;
        out += mod;
        for (let i = idx; i < cps.length; i++)
            out += String.fromCodePoint(cps[i]);
        return out;
    }

    function displayChar(item: var): string {
        if (!item || !item.char)
            return "";
        if (item.canSkinTone && root.skinToneIndex > 0)
            return applySkinTone(item.char, root.skinToneIndex);
        return item.char;
    }

    function displayCharForTone(item: var, toneIdx: int): string {
        if (!item || !item.char)
            return "";
        if (item.canSkinTone && toneIdx > 0)
            return applySkinTone(item.char, toneIdx);
        return item.char;
    }

    function formatCodePoints(str: string): string {
        if (!str)
            return "";
        const cps = _codePoints(str);
        const parts = [];
        for (let i = 0; i < cps.length && i < 4; i++)
            parts.push("U+" + cps[i].toString(16).toUpperCase().padStart(4, "0"));
        if (cps.length > 4)
            parts.push("…");
        return parts.join(" ");
    }

    // -------------------------------------------------------------------------
    // Title / Emoticon / Tag parser
    // -------------------------------------------------------------------------

    function _isEmoticonToken(tok: string): bool {
        if (!tok)
            return false;
        if (root._emoticonSet[tok])
            return true;
        const c = tok.charCodeAt(0);
        const isAlphaNum = (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
        return !isAlphaNum && c < 128;
    }

    function _cleanWord(w: string): string {
        return w.toLowerCase().replace(/[^a-z0-9]/g, "");
    }

    function _titleCase(str: string): string {
        if (!str)
            return "";
        const minor = { "of": true, "with": true, "in": true, "on": true, "the": true, "a": true, "an": true, "and": true, "to": true, "for": true, "at": true, "by": true, "or": true };
        const words = str.split(" ");
        for (let i = 0; i < words.length; i++) {
            const w = words[i];
            if (!w)
                continue;
            // Preserve all-caps acronyms (ATM, ID, SOS, TV, UK, US, ZZZ)
            if (w.length >= 2 && w === w.toUpperCase() && /[A-Z]/.test(w))
                continue;
            const lower = w.toLowerCase();
            if (i > 0 && minor[lower]) {
                words[i] = lower;
            } else {
                words[i] = w.charAt(0).toUpperCase() + w.slice(1);
            }
        }
        return words.join(" ");
    }

    function _parseEmojiMeta(rawRest: string): var {
        const tokens = rawRest.trim().split(/\s+/).filter(Boolean);
        const emoticons = [];
        let i = 0;
        while (i < tokens.length && _isEmoticonToken(tokens[i])) {
            emoticons.push(tokens[i]);
            i++;
        }
        const body = tokens.slice(i);
        if (body.length === 0) {
            return {
                title: rawRest.trim(),
                emoticons: emoticons,
                tags: []
            };
        }

        // Regional indicator A..Z
        if (body.length >= 3 && body[0] === "regional" && body[1] === "indicator") {
            return {
                title: _titleCase(body.slice(0, 3).join(" ")),
                emoticons: emoticons,
                tags: body.slice(3)
            };
        }

        // Country & subdivision flags: "flag: American Samoa AS flag" or "flag: Scotland flag gbsct"
        if (body[0] === "flag:") {
            let end = body.length;
            if (end >= 3 && /^[a-z]{5}$/.test(body[end - 1]) && body[end - 2].toLowerCase() === "flag") {
                end -= 2;
            } else if (end >= 2 && body[end - 1].toLowerCase() === "flag") {
                end -= 1;
                if (end >= 2 && (/^[A-Z]{2}$/.test(body[end - 1]) || /^[a-z]{5}$/.test(body[end - 1])))
                    end -= 1;
            }
            const flagTags = [];
            for (let k = end; k < body.length; k++) {
                if (flagTags.indexOf(body[k]) === -1)
                    flagTags.push(body[k]);
            }
            return {
                title: body.slice(0, end).join(" "),
                emoticons: emoticons,
                tags: flagTags
            };
        }

        if (body.length === 1) {
            return {
                title: _titleCase(body[0]),
                emoticons: emoticons,
                tags: []
            };
        }

        const danglingSet = {
            "with": true, "of": true, "in": true, "on": true, "the": true, "a": true, "an": true,
            "and": true, "to": true, "for": true, "at": true, "by": true, "or": true, "without": true, "facing": true
        };

        let bestS = body.length;
        let bestScore = -1e9;
        const maxTitle = Math.min(body.length, 8);

        for (let s = 1; s <= maxTitle; s++) {
            const gLen = body.length - s;
            if (gLen === 0) {
                const score = s <= 3 ? 0.5 : -2.0;
                if (score > bestScore) {
                    bestScore = score;
                    bestS = s;
                }
                continue;
            }

            let inversions = 0;
            let lastAnchor = body[s].toLowerCase();
            let prevWasDip = false;
            for (let k = s + 1; k < body.length; k++) {
                const w = body[k].toLowerCase();
                if (w < lastAnchor) {
                    if (!prevWasDip) {
                        prevWasDip = true;
                        inversions += 0.35;
                    } else {
                        inversions += 3.0;
                    }
                } else {
                    lastAnchor = w;
                    prevWasDip = false;
                }
            }

            const tMap = {};
            let dupInTitle = 0;
            for (let k = 0; k < s; k++) {
                const cw = _cleanWord(body[k]);
                if (cw.length >= 3) {
                    if (tMap[cw])
                        dupInTitle++;
                    tMap[cw] = true;
                }
            }

            const seenG = {};
            let overlap = 0;
            for (let k = s; k < body.length; k++) {
                const cw = _cleanWord(body[k]);
                if (cw.length >= 3 && tMap[cw] && !seenG[cw]) {
                    seenG[cw] = true;
                    overlap++;
                }
            }

            const lastT = body[s - 1].toLowerCase().replace(/[:,]+$/, "");
            const dangling = !!danglingSet[lastT];
            const boundaryDrop = body[s].toLowerCase() <= body[s - 1].toLowerCase() ? 1.5 : 0.0;
            const boundaryDup = _cleanWord(body[s]) === _cleanWord(body[s - 1]) ? 1.2 : 0.0;

            const score = overlap * 1.6
                + boundaryDrop
                + boundaryDup
                - inversions * 2.2
                - (dangling ? 4.0 : 0.0)
                - dupInTitle * 3.5
                - (0.15 * s);

            if (score > bestScore) {
                bestScore = score;
                bestS = s;
            }
        }

        const uniqTags = [];
        const tagSeen = {};
        for (let k = bestS; k < body.length; k++) {
            const tl = body[k].toLowerCase();
            if (!tagSeen[tl]) {
                tagSeen[tl] = true;
                uniqTags.push(body[k]);
            }
        }

        return {
            title: _titleCase(body.slice(0, bestS).join(" ")),
            emoticons: emoticons,
            tags: uniqTags
        };
    }

    function _parseNerdFontMeta(rawRest: string): var {
        const aliases = rawRest.trim().split(/\s+/).filter(Boolean);
        const primary = aliases[0] || "";
        const m = primary.match(/^nf-([a-z0-9]+)-(.+)$/i);
        const packKey = m ? m[1].toLowerCase() : "";
        const slug = m ? m[2] : primary;
        const title = _titleCase(slug.replace(/[_-]+/g, " "));
        const packLabel = root._nfPackLabels[packKey] || (packKey ? packKey.toUpperCase() : qsTr("Nerd Font"));
        const tags = [];
        const seen = {};
        const slugParts = slug.split(/[_-]+/);
        for (let i = 0; i < slugParts.length; i++) {
            const p = slugParts[i].toLowerCase();
            if (p && !seen[p]) {
                seen[p] = true;
                tags.push(p);
            }
        }
        return {
            title: title || primary,
            emoticons: [],
            aliases: aliases,
            primaryAlias: primary,
            glyphPack: packLabel,
            tags: tags
        };
    }

    function getCategoryInfo(categoryId: string): var {
        for (let i = 0; i < root.categories.length; i++) {
            if (root.categories[i].id === categoryId)
                return root.categories[i];
        }
        return root.categories[0];
    }

    function getDetails(item: var): var {
        if (!item)
            return null;
        const activeChar = displayChar(item);
        const cacheKey = `${item.char}|${root.skinToneIndex}`;
        let base = root._cache.details[item.char];
        if (!base) {
            if (item.isGlyph && item.rawRest.indexOf("nf-") !== -1) {
                base = _parseNerdFontMeta(item.rawRest);
            } else {
                const parsed = _parseEmojiMeta(item.rawRest);
                base = {
                    title: parsed.title,
                    emoticons: parsed.emoticons,
                    aliases: [],
                    primaryAlias: "",
                    glyphPack: "",
                    tags: parsed.tags
                };
            }
            root._cache.details[item.char] = base;
        }
        const catInfo = getCategoryInfo(item.category);
        return {
            char: item.char,
            displayChar: activeChar,
            title: base.title || item.name,
            emoticons: base.emoticons,
            aliases: base.aliases,
            primaryAlias: base.primaryAlias,
            glyphPack: base.glyphPack,
            tags: base.tags,
            codepoints: formatCodePoints(activeChar),
            category: item.category,
            categoryLabel: catInfo.label,
            categoryIcon: catInfo.icon,
            isGlyph: item.isGlyph,
            isKaomoji: item.isKaomoji,
            canSkinTone: item.canSkinTone,
            isFavourite: isFavourite(item.char),
            usageCount: root.frequencies[item.char] || 0,
            cacheKey: cacheKey
        };
    }

    // -------------------------------------------------------------------------
    // Favourites, Frequencies & Preferences persistence
    // -------------------------------------------------------------------------

    function _syncFavSet(): void {
        const list = GlobalConfig.launcher.favouriteEmojis || [];
        const map = {};
        let count = 0;
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            if (c && !map[c]) {
                map[c] = true;
                count++;
            }
        }
        root._favSet = map;
        root.favouriteCount = count;
    }

    function _syncRecentCount(): void {
        const freqs = root.frequencies || {};
        let c = 0;
        for (const k in freqs) {
            if (freqs[k] > 0)
                c++;
        }
        root.recentCount = c;
    }

    function isFavourite(charStr: string): bool {
        void root.favRevision;
        return !!(charStr && root._favSet[charStr]);
    }

    function toggleFavourite(item: var): bool {
        const ch = typeof item === "string" ? item : item?.char;
        if (!ch)
            return false;
        const favEmojis = GlobalConfig.launcher.favouriteEmojis ? [...GlobalConfig.launcher.favouriteEmojis] : [];
        const idx = favEmojis.indexOf(ch);
        let added = false;
        if (idx !== -1) {
            favEmojis.splice(idx, 1);
        } else {
            favEmojis.unshift(ch);
            added = true;
        }
        GlobalConfig.launcher.favouriteEmojis = favEmojis;
        GlobalConfig.save();
        _syncFavSet();
        root._cache.sortedAllDirty = true;
        root.favRevision++;
        root.listRevision++;
        root.revision++;

        const title = typeof item === "object" && item ? getDetails(item).title : ch;
        const shown = typeof item === "object" && item ? displayChar(item) : ch;
        Toaster.toast(
            added ? qsTr("Added to favourites") : qsTr("Removed from favourites"),
            `${shown} ${title}`,
            added ? "favorite" : "favorite_border"
        );
        return added;
    }

    function loadPrefs(): void {
        if (root._prefsLoaded)
            return;
        root._prefsLoaded = true;
        if (!CUtils.fileExists(root.prefsPath))
            return;
        try {
            const data = JSON.parse(CUtils.readFile(root.prefsPath));
            if (data && typeof data.skinToneIndex === "number") {
                const clamped = Math.max(0, Math.min(root.skinTones.length - 1, Math.round(data.skinToneIndex)));
                root.skinToneIndex = clamped;
            }
            if (data && Array.isArray(data.recentOrder))
                root._cache.recentOrder = data.recentOrder.filter(x => typeof x === "string");
        } catch (e) {
            root.skinToneIndex = 0;
        }
    }

    function _savePrefs(): void {
        CUtils.mkdirp(Paths.config);
        CUtils.writeFile(root.prefsPath, JSON.stringify({
            version: 1,
            skinToneIndex: root.skinToneIndex,
            recentOrder: root._cache.recentOrder.slice(0, 120)
        }));
    }

    function setSkinTone(idx: int): void {
        const clamped = Math.max(0, Math.min(root.skinTones.length - 1, idx));
        if (root.skinToneIndex === clamped)
            return;
        root.skinToneIndex = clamped;
        _savePrefs();
        root.revision++;
    }

    function cycleSkinTone(): void {
        setSkinTone((root.skinToneIndex + 1) % root.skinTones.length);
    }

    function loadFrequencies(): void {
        root._freqsLoaded = true;
        if (!CUtils.fileExists(root.freqPath)) {
            root.frequencies = {};
            _syncRecentCount();
            root._cache.sortedAllDirty = true;
            root._cache.recentDirty = true;
            return;
        }
        try {
            root.frequencies = JSON.parse(CUtils.readFile(root.freqPath)) || {};
        } catch (e) {
            root.frequencies = {};
        }
        _syncRecentCount();
        root._cache.sortedAllDirty = true;
        root._cache.recentDirty = true;
    }

    function saveFrequencies(): void {
        CUtils.mkdirp(Paths.config);
        CUtils.writeFile(root.freqPath, JSON.stringify(root.frequencies));
    }

    function recordUsage(ch: string): void {
        if (!ch)
            return;
        const next = Object.assign({}, root.frequencies);
        next[ch] = (next[ch] || 0) + 1;
        root.frequencies = next;
        saveFrequencies();

        const order = root._cache.recentOrder;
        const prevIdx = order.indexOf(ch);
        if (prevIdx !== -1)
            order.splice(prevIdx, 1);
        order.unshift(ch);
        if (order.length > 120)
            order.length = 120;
        _savePrefs();

        _syncRecentCount();
        root._cache.sortedAllDirty = true;
        root._cache.recentDirty = true;
        root.listRevision++;
        root.revision++;
    }

    function clearRecents(): void {
        root.frequencies = {};
        saveFrequencies();
        root._cache.recentOrder = [];
        _savePrefs();
        _syncRecentCount();
        root._cache.sortedAllDirty = true;
        root._cache.recentDirty = true;
        root.listRevision++;
        root.revision++;
        Toaster.toast(qsTr("Recents cleared"), qsTr("Emoji usage history reset"), "delete_sweep");
    }

    // -------------------------------------------------------------------------
    // Dataset loading & categorization
    // -------------------------------------------------------------------------

    function reload(): void {
        loadPrefs();
        if (!root._freqsLoaded)
            loadFrequencies();
        if (root._loaded)
            return;
        _syncFavSet();
        if (!reader.running)
            reader.running = true;
    }

    function _rebuildBuckets(parsed: var): void {
        const buckets = {
            smileys: [],
            people: [],
            nature: [],
            food: [],
            travel: [],
            activities: [],
            objects: [],
            symbols: [],
            flags: [],
            glyphs: []
        };
        for (let i = 0; i < parsed.length; i++) {
            const it = parsed[i];
            if (buckets[it.category])
                buckets[it.category].push(it);
        }
        root._byCategory = buckets;
        // Canonical browsing order for "All" tab: Smileys first, then People..Flags, Symbols last (so ¿? ← ↑ never bury 😀)
        root._browseOrder = [].concat(
            buckets.smileys,
            buckets.people,
            buckets.nature,
            buckets.food,
            buckets.travel,
            buckets.activities,
            buckets.objects,
            buckets.flags,
            buckets.symbols
        );
        for (let i = 0; i < root._browseOrder.length; i++)
            root._browseOrder[i].browseOrder = i;
        for (let i = 0; i < buckets.glyphs.length; i++)
            buckets.glyphs[i].browseOrder = root._browseOrder.length + i;
        root.totalEmojiCount = root._browseOrder.length;
        root.totalGlyphCount = buckets.glyphs.length;
    }

    Process {
        id: reader

        running: false
        command: ["caelestia", "emoji", "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const result = [];
                // Canonical first-emoji anchors of each CLDR / emojibase Unicode group
                const groupAnchors = {
                    "😀": "smileys",
                    "👋": "people",
                    "🐵": "nature",
                    "🍇": "food",
                    "🌍": "travel",
                    "🎃": "activities",
                    "👓": "objects",
                    "🏧": "symbols",
                    "🏁": "flags"
                };

                let currentGroup = "symbols";
                let seenSmileys = false;

                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (!line)
                        continue;

                    const spaceIdx = line.indexOf(" ");
                    if (spaceIdx <= 0)
                        continue;

                    const ch = line.substring(0, spaceIdx);
                    const rest = line.substring(spaceIdx + 1).trim();
                    if (!rest)
                        continue;

                    const isNfLine = rest.startsWith("nf-") || rest.indexOf(" nf-") !== -1;
                    let category = currentGroup;
                    let isGlyph = false;
                    let isKaomoji = false;
                    let canSkinTone = false;
                    let titleLower = "";
                    let emoticonsLower = [];

                    if (isNfLine) {
                        category = "glyphs";
                        isGlyph = true;
                        const sp = rest.indexOf(" ");
                        titleLower = (sp > 0 ? rest.substring(0, sp) : rest).toLowerCase();
                    } else {
                        if (groupAnchors[ch]) {
                            currentGroup = groupAnchors[ch];
                            if (currentGroup === "smileys")
                                seenSmileys = true;
                        }
                        category = seenSmileys ? currentGroup : "symbols";

                        const cps = root._codePoints(ch);
                        if (cps.length === 1 && root._isPuaCodePoint(cps[0])) {
                            isGlyph = true;
                            category = "glyphs";
                        } else {
                            // Wide multi-char kaomoji/symbol strings (no ZWJ, no regional-indicator pair, > 1 ASCII/text char)
                            const hasZwj = ch.indexOf("\u200D") !== -1;
                            const isRegPair = cps.length === 2 && cps[0] >= 0x1F1E6 && cps[0] <= 0x1F1FF && cps[1] >= 0x1F1E6 && cps[1] <= 0x1F1FF;
                            const isKeycap = cps.indexOf(0x20E3) !== -1;
                            const isSubdivFlag = cps[0] === 0x1F3F4 && cps.length > 2;
                            if (!hasZwj && !isRegPair && !isKeycap && !isSubdivFlag) {
                                // Count non-FE0F code points
                                let visibleCps = 0;
                                for (let k = 0; k < cps.length; k++) {
                                    if (cps[k] !== 0xFE0F && cps[k] !== 0xFE0E)
                                        visibleCps++;
                                }
                                if (visibleCps >= 2)
                                    isKaomoji = true;
                            }
                            if (category === "people" || category === "activities")
                                canSkinTone = root._supportsSingleSkinTone(ch);
                        }
                        const meta = root._parseEmojiMeta(rest);
                        titleLower = meta.title.toLowerCase();
                        for (let e = 0; e < meta.emoticons.length; e++)
                            emoticonsLower.push(meta.emoticons[e].toLowerCase());
                    }

                    result.push({
                        char: ch,
                        name: rest,
                        rawRest: rest,
                        searchText: rest.toLowerCase(),
                        titleLower: titleLower,
                        emoticonsLower: emoticonsLower,
                        category: category,
                        isGlyph: isGlyph,
                        isKaomoji: isKaomoji,
                        canSkinTone: canSkinTone
                    });
                }

                root._cache.details = ({});
                root.items = result;
                root._rebuildBuckets(result);
                root._cache.sortedAllDirty = true;
                root._cache.recentDirty = true;
                root._loaded = true;
                root.loaded = true;
                root.listRevision++;
                root.revision++;
            }
        }
    }

    // -------------------------------------------------------------------------
    // Query & Ranked Search API
    // -------------------------------------------------------------------------

    function getSortedItems(): var {
        if (!root._browseOrder.length)
            return [];
        if (!root._cache.sortedAllDirty && root._cache.sortedAll.length === root._browseOrder.length)
            return root._cache.sortedAll;
        const favSet = root._favSet;
        const freqs = root.frequencies || {};
        const sorted = [...root._browseOrder].sort((a, b) => {
            const aFav = !!favSet[a.char];
            const bFav = !!favSet[b.char];
            if (aFav !== bFav)
                return aFav ? -1 : 1;
            const fa = freqs[a.char] || 0;
            const fb = freqs[b.char] || 0;
            if (fa !== fb)
                return fb - fa;
            return a.browseOrder - b.browseOrder;
        });
        root._cache.sortedAll = sorted;
        root._cache.sortedAllDirty = false;
        return sorted;
    }

    function getRecentItems(): var {
        if (!root.items.length)
            return [];
        if (!root._cache.recentDirty)
            return root._cache.recent;
        const freqs = root.frequencies || {};
        const order = root._cache.recentOrder || [];
        const recencyRank = {};
        for (let i = 0; i < order.length; i++)
            recencyRank[order[i]] = i;

        const used = [];
        for (let i = 0; i < root.items.length; i++) {
            const it = root.items[i];
            if ((freqs[it.char] || 0) > 0)
                used.push(it);
        }
        used.sort((a, b) => {
            const fa = freqs[a.char] || 0;
            const fb = freqs[b.char] || 0;
            if (fa !== fb)
                return fb - fa;
            const ra = recencyRank[a.char] !== undefined ? recencyRank[a.char] : 999999;
            const rb = recencyRank[b.char] !== undefined ? recencyRank[b.char] : 999999;
            if (ra !== rb)
                return ra - rb;
            return a.browseOrder - b.browseOrder;
        });
        root._cache.recent = used;
        root._cache.recentDirty = false;
        return used;
    }

    function getItems(categoryId: string, searchQuery: string): var {
        void root.listRevision;
        if (!root.items.length)
            return [];

        const cat = categoryId || "all";
        const q = (searchQuery || "").trim().toLowerCase();
        const favSet = root._favSet;
        const freqs = root.frequencies || {};

        // 1. No search query: fast category browse
        if (!q) {
            if (cat === "recent")
                return getRecentItems();
            if (cat === "favourites") {
                const favList = GlobalConfig.launcher.favouriteEmojis || [];
                if (!favList.length)
                    return [];
                const byChar = {};
                for (let i = 0; i < root.items.length; i++) {
                    const it = root.items[i];
                    if (favSet[it.char] && !byChar[it.char])
                        byChar[it.char] = it;
                }
                const out = [];
                for (let i = 0; i < favList.length; i++) {
                    if (byChar[favList[i]])
                        out.push(byChar[favList[i]]);
                }
                return out;
            }
            if (cat === "all")
                return root._browseOrder;
            return root._byCategory[cat] || [];
        }

        // 2. Search query active: multi-token filter + relevance ranking
        // Both "recent" (Tab 1) and "all" search globally so typing immediately after Super+. always finds matches
        let pool;
        if (cat === "all" || cat === "recent") {
            pool = root.items;
        } else if (cat === "favourites") {
            pool = getItems("favourites", "");
        } else {
            pool = root._byCategory[cat] || [];
        }

        const tokens = q.split(/\s+/).filter(Boolean);
        const wantsGlyph = cat === "glyphs" || q.startsWith("nf-") || q.indexOf("nerd") !== -1;
        const scored = [];

        for (let i = 0; i < pool.length; i++) {
            const item = pool[i];
            const st = item.searchText;

            let matched = item.char === q;
            if (!matched) {
                matched = true;
                for (let t = 0; t < tokens.length; t++) {
                    if (st.indexOf(tokens[t]) === -1) {
                        matched = false;
                        break;
                    }
                }
            }
            if (!matched)
                continue;

            let score = 0;
            if (item.char === q) {
                score = 1300;
            } else if (item.emoticonsLower.length > 0 && item.emoticonsLower.indexOf(q) !== -1) {
                score = 1200;
            } else {
                const tl = item.titleLower;
                if (tl === q)
                    score = 1100;
                else if (tl.startsWith(q + " "))
                    score = 900;
                else if (tl.startsWith(q))
                    score = 780;
                else if (tl.indexOf(" " + q + " ") !== -1 || tl.endsWith(" " + q))
                    score = 660;
                else if (tl.indexOf(" " + q) !== -1 || tl.indexOf("-" + q) !== -1 || tl.indexOf("_" + q) !== -1)
                    score = 540;
                else if (tl.indexOf(q) !== -1)
                    score = 440;
                else if (st.indexOf(" " + q + " ") !== -1 || st.endsWith(" " + q) || st.startsWith(q + " "))
                    score = 320;
                else
                    score = 200;
                // Gentle conciseness tie-breaker so shorter titles beat verbose variants
                score -= Math.min(35, tl.length);
            }

            // In "All", prioritize emojis/symbols over the 10k Nerd Font glyphs unless searching nf-*
            if (!wantsGlyph && !item.isGlyph)
                score += 240;
            if (wantsGlyph && item.isGlyph)
                score += 120;

            if (favSet[item.char])
                score += 90;
            const freq = freqs[item.char] || 0;
            if (freq > 0)
                score += Math.min(70, freq * 10);

            scored.push({ item: item, score: score });
        }

        scored.sort((a, b) => b.score !== a.score ? b.score - a.score : a.item.browseOrder - b.item.browseOrder);
        const cap = Math.min(scored.length, 240);
        const out = new Array(cap);
        for (let i = 0; i < cap; i++)
            out[i] = scored[i].item;
        return out;
    }

    // -------------------------------------------------------------------------
    // Copy & Terminal-Aware Auto-Paste Actions
    // -------------------------------------------------------------------------

    function copyItem(item: var): void {
        if (!item)
            return;
        const ch = displayChar(item);
        const details = getDetails(item);
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", ch]);
        recordUsage(item.char);
        Toaster.toast(qsTr("Copied to clipboard"), `${ch} ${details.title}`, "emoji_emotions");
    }

    function copyTextDirect(text: string, label: string): void {
        if (!text)
            return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", text]);
        Toaster.toast(qsTr("Copied to clipboard"), label || text, "content_copy");
    }

    function pasteItem(item: var): void {
        if (!item)
            return;
        const ch = displayChar(item);
        recordUsage(item.char);

        // Terminal-aware paste after launcher closes and focus returns to active app.
        const pasteSnippet = [
            "printf '%s' \"$1\" | wl-copy",
            "sleep 0.16",
            "is_term=0",
            "if command -v hyprctl >/dev/null 2>&1 && [ -n \"$HYPRLAND_INSTANCE_SIGNATURE\" ]; then",
            "  cls=$(hyprctl activewindow -j 2>/dev/null | sed -n 's/.*\"class\"[[:space:]]*:[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p' | head -n 1 | tr '[:upper:]' '[:lower:]')",
            "  case \"$cls\" in *kitty*|*foot*|*alacritty*|*wezterm*|*ghostty*|*konsole*|*terminator*|*tilix*|*urxvt*|*xterm*|*rio*|*warp*) is_term=1 ;; esac",
            "fi",
            "if command -v wtype >/dev/null 2>&1; then",
            "  if [ \"$is_term\" -eq 1 ]; then wtype -M ctrl -M shift -k v -m shift -m ctrl; else wtype -M ctrl -k v -m ctrl; fi",
            "elif command -v hyprctl >/dev/null 2>&1 && [ -n \"$HYPRLAND_INSTANCE_SIGNATURE\" ]; then",
            "  if [ \"$is_term\" -eq 1 ]; then hyprctl dispatch sendshortcut 'CTRL SHIFT, v, activewindow'; else hyprctl dispatch sendshortcut 'CTRL, v, activewindow'; fi",
            "fi"
        ].join("\n");

        Quickshell.execDetached(["sh", "-c", pasteSnippet, "_", ch]);
    }

    Connections {
        target: GlobalConfig.launcher

        function onFavouriteEmojisChanged(): void {
            root._syncFavSet();
            root._cache.sortedAllDirty = true;
            root.favRevision++;
            root.listRevision++;
            root.revision++;
        }
    }

    Component.onCompleted: {
        loadPrefs();
        _syncFavSet();
    }
}
