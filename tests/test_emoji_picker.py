"""TDD suite for redesigned Emoji Picker split-pane UI and Emojis service."""
from __future__ import annotations

import json
import sys
import tempfile
from pathlib import Path

from qs_harness import run_qml

BAD_LOG_PATTERNS = [
    "ReferenceError",
    "TypeError",
    "Binding loop",
    "Cannot assign",
    "Unable to assign",
    "Invalid property assignment",
    "is not a type",
    "Failed to load",
    "WARN scene:",
]


def _assert_clean_logs(out: str, label: str) -> None:
    hits = [line for line in out.splitlines() if any(pat in line for pat in BAD_LOG_PATTERNS)]
    assert not hits, f"[{label}] unexpected QML runtime warnings/errors:\n" + "\n".join(hits)


def test_emojis_service_categories_search_and_skintones() -> None:
    with tempfile.TemporaryDirectory(prefix="vacuited-emoji-cfg-") as cfg_dir, \
         tempfile.TemporaryDirectory(prefix="vacuited-emoji-cache-") as cache_dir:
        qml = r"""
import QtQuick
import Quickshell
import qs.modules.launcher.services

ShellRoot {
    id: root
    property int ticks: 0

    Component.onCompleted: Emojis.reload()

    Timer {
        interval: 150
        repeat: true
        running: true
        onTriggered: {
            root.ticks++;
            if (!Emojis.loaded) {
                if (root.ticks >= 40) {
                    console.log("FAILURES=LOAD_TIMEOUT");
                    Qt.quit();
                }
                return;
            }
            stop();

            const failures = [];

            // 1. Dataset scale & category coverage (Recent -> Favourites -> All)
            if (Emojis.categories[0].id !== "recent" || Emojis.categories[1].id !== "favourites" || Emojis.categories[2].id !== "all")
                failures.push("tab_order=" + Emojis.categories[0].id + "," + Emojis.categories[1].id + "," + Emojis.categories[2].id);
            if (Emojis.totalEmojiCount < 1900)
                failures.push("emojiCount=" + Emojis.totalEmojiCount);
            if (Emojis.totalGlyphCount < 10000)
                failures.push("glyphCount=" + Emojis.totalGlyphCount);

            const requiredCats = ["smileys", "people", "nature", "food", "travel", "activities", "objects", "symbols", "flags", "glyphs"];
            for (const c of requiredCats) {
                const list = Emojis.getItems(c, "");
                if (!list || list.length === 0)
                    failures.push("empty_cat:" + c);
            }

            // 2. Default "all" browse starts with Smileys (not ¿? arrows)
            const allBrowse = Emojis.getItems("all", "");
            if (!allBrowse.length || allBrowse[0].char !== "😀")
                failures.push("all_first=" + (allBrowse[0] ? allBrowse[0].char : "none"));

            // 3. Clean title / emoticon / codepoint / Nerd Font details
            const grin = allBrowse[0];
            const grinDet = Emojis.getDetails(grin);
            if (grinDet.title !== "Grinning Face")
                failures.push("grin_title=" + grinDet.title);
            if (grinDet.codepoints !== "U+1F600")
                failures.push("grin_cp=" + grinDet.codepoints);
            if (!grinDet.tags || grinDet.tags.length < 3)
                failures.push("grin_tags=" + JSON.stringify(grinDet.tags));

            // 4. Ranked search: "fire" prioritizes 🔥 over Nerd Font glyphs
            const fireHits = Emojis.getItems("all", "fire");
            if (!fireHits.length || fireHits[0].char !== "🔥")
                failures.push("fire_first=" + (fireHits[0] ? fireHits[0].char + ":" + fireHits[0].name : "none"));

            // Emoticon search ":D" finds 😄 first
            const smileHits = Emojis.getItems("all", ":D");
            if (!smileHits.length || smileHits[0].char !== "😄")
                failures.push("emoticon_first=" + (smileHits[0] ? smileHits[0].char : "none"));
            else {
                const det = Emojis.getDetails(smileHits[0]);
                if (!det.emoticons.includes(":D"))
                    failures.push("emoticon_meta=" + JSON.stringify(det.emoticons));
            }

            // Nerd Font search works from "all" and parses pack metadata
            const nfHits = Emojis.getItems("all", "nf-cod-account");
            if (!nfHits.length || !nfHits[0].isGlyph)
                failures.push("nf_first=" + (nfHits[0] ? nfHits[0].name : "none"));
            else {
                const nfDet = Emojis.getDetails(nfHits[0]);
                if (nfDet.glyphPack !== "Codicons" || nfDet.title !== "Account")
                    failures.push("nf_meta=" + nfDet.glyphPack + ":" + nfDet.title);
            }

            // 5. Fitzpatrick skin tone rules (wave + FE0F hand + non-toneable brain)
            const people = Emojis.getItems("people", "");
            const wave = people.find(it => it.char === "👋");
            const splayed = people.find(it => it.char === "🖐️");
            const brain = people.find(it => it.char === "🧠");
            if (!wave || !wave.canSkinTone)
                failures.push("wave_toneable_false");
            if (!splayed || !splayed.canSkinTone)
                failures.push("splayed_toneable_false");
            if (!brain || brain.canSkinTone)
                failures.push("brain_toneable_true");

            Emojis.setSkinTone(3);
            if (wave && Emojis.displayChar(wave) !== "👋🏽")
                failures.push("wave_toned=" + Emojis.displayChar(wave));
            if (splayed && Emojis.displayChar(splayed) !== "🖐🏽")
                failures.push("splayed_toned=" + Emojis.displayChar(splayed));
            if (brain && Emojis.displayChar(brain) !== "🧠")
                failures.push("brain_toned=" + Emojis.displayChar(brain));

            // 6. Favourites & Recent tab separation (All stays clean canonical order)
            Emojis.toggleFavourite(fireHits[0]);
            const favs = Emojis.getItems("favourites", "");
            if (favs.length !== 1 || favs[0].char !== "🔥" || Emojis.favouriteCount !== 1)
                failures.push("fav_add=" + favs.length + ":" + Emojis.favouriteCount);

            // Recent tab starts empty, still searches globally, then orders by frequency + recency tie-break
            if (Emojis.getItems("recent", "").length !== 0)
                failures.push("recent_not_empty");
            const recentSearch = Emojis.getItems("recent", "fire");
            if (!recentSearch.length || recentSearch[0].char !== "🔥")
                failures.push("recent_global_search=" + (recentSearch[0] ? recentSearch[0].char : "none"));
            Emojis.recordUsage("🔥");
            Emojis.recordUsage("😂");
            let recents = Emojis.getItems("recent", "");
            if (recents.length !== 2 || recents[0].char !== "😂" || recents[1].char !== "🔥")
                failures.push("recent_tie=" + recents.map(r => r.char).join(","));
            Emojis.recordUsage("🔥");
            recents = Emojis.getItems("recent", "");
            if (recents[0].char !== "🔥")
                failures.push("recent_freq=" + recents[0].char);

            // "all" remains purely canonical (starts with 😀, not jumbled by recents/favs)
            const allAfterFav = Emojis.getItems("all", "");
            if (allAfterFav[0].char !== "😀")
                failures.push("all_canonical=" + allAfterFav[0].char);

            console.log("FAILURES=" + (failures.length ? failures.join(";") : "NONE"));
            Qt.quit();
        }
    }
}
"""
        rc, out = run_qml(
            qml,
            timeout=15,
            extra_env={"XDG_CONFIG_HOME": cfg_dir, "XDG_CACHE_HOME": cache_dir},
        )
        assert rc == 0, f"quickshell exited {rc}:\n{out}"
        _assert_clean_logs(out, "emojis_service")
        assert "FAILURES=NONE" in out, out

        prefs_file = Path(cfg_dir) / "caelestia" / "emoji-prefs.json"
        assert prefs_file.is_file(), f"Missing {prefs_file}"
        prefs = json.loads(prefs_file.read_text(encoding="utf-8"))
        assert prefs.get("skinToneIndex") == 3, prefs
        print("PASS: test_emojis_service_categories_search_and_skintones")


def test_emoji_launcher_ui_splitpane_and_navigation() -> None:
    with tempfile.TemporaryDirectory(prefix="vacuited-emoji-ui-cfg-") as cfg_dir, \
         tempfile.TemporaryDirectory(prefix="vacuited-emoji-ui-cache-") as cache_dir:
        qml = r"""
import QtQuick
import Quickshell
import qs.components
import qs.modules.launcher as Launcher
import qs.modules.launcher.services

ShellRoot {
    ScreenState {
        id: sState
        launcher: true
    }

    FloatingWindow {
        visible: false
        width: 980
        height: 600

        Launcher.Content {
            id: launcherContent
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            screenState: sState
            panels: ({})
            maxHeight: 540
        }
    }

    function findByObjectName(item, targetName) {
        if (!item) return null;
        if (item.objectName === targetName) return item;
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++) {
            const hit = findByObjectName(kids[i], targetName);
            if (hit) return hit;
        }
        return null;
    }

    function findContentList(item) {
        if (!item) return null;
        if (item.animState !== undefined && item.showEmoji !== undefined) return item;
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++) {
            const hit = findContentList(kids[i]);
            if (hit) return hit;
        }
        return null;
    }

    function activeLoaderCount(cl) {
        let count = 0;
        for (let i = 0; i < cl.children.length; i++) {
            const c = cl.children[i];
            if (c && c.sourceComponent !== undefined && c.active === true)
                count++;
        }
        return count;
    }

    property int step: 0
    property var failures: []

    Timer {
        interval: 550
        repeat: true
        running: true
        onTriggered: {
            const search = findByObjectName(launcherContent, "launcherSearch");
            const cl = findContentList(launcherContent);
            if (!search || !cl) {
                failures.push("MISSING_SEARCH_OR_CL");
                console.log("FAILURES=" + failures.join(";"));
                stop();
                Qt.quit();
                return;
            }

            if (step === 0) {
                search.text = ">emoji ";
            } else if (step === 1) {
                // Wait for emoji list to finish loading if still reading CLI
                if (!Emojis.loaded)
                    return;
                const el = findByObjectName(launcherContent, "launcherEmojiList");
                if (cl.state !== "emoji" || activeLoaderCount(cl) !== 1 || !el)
                    failures.push("enter_emoji:" + cl.state + ":" + activeLoaderCount(cl) + ":" + !!el);
                if (el && (el.width < 460 || el.width > 640 || el.height < 300 || el.count < 1000))
                    failures.push("emoji_geom:" + el.width + "x" + el.height + " count=" + el.count);
                const ind = findByObjectName(el, "emojiTabIndicator");
                if (!ind || ind.width < 20 || ind.height < 2)
                    failures.push("indicator_geom:" + (ind ? ind.width + "x" + ind.height : "null"));
                if (el) {
                    const prevListRev = Emojis.listRevision;
                    el.hoveredIndex = 2;
                    if (!el.previewItem || el.previewItem !== el.currentItems[2])
                        failures.push("hover_preview_mismatch");
                    el.hoveredIndex = -1;
                    el.moveRight();
                    if (el.currentIndex !== 1)
                        failures.push("moveRight:" + el.currentIndex);
                    el.moveDown();
                    if (el.currentIndex <= 1)
                        failures.push("moveDown:" + el.currentIndex);
                    el.moveUp();
                    if (el.currentIndex !== 1)
                        failures.push("moveUp:" + el.currentIndex);
                    el.moveLeft();
                    if (el.currentIndex !== 0)
                        failures.push("moveLeft:" + el.currentIndex);
                    if (Emojis.listRevision !== prevListRev)
                        failures.push("nav_bumped_listRevision");
                    el.setCategory("recent");
                }
            } else if (step === 2) {
                const el = findByObjectName(launcherContent, "launcherEmojiList");
                const ind = findByObjectName(el, "emojiTabIndicator");
                if (!el || el.displayedCategory !== "recent" || !ind || ind.x !== 0)
                    failures.push("recent_tab:" + (el ? el.displayedCategory : "null") + " indX=" + (ind ? ind.x : "null"));
                if (el)
                    el.setCategory("people");
            } else if (step === 3) {
                const el = findByObjectName(launcherContent, "launcherEmojiList");
                if (!el || el.displayedCategory !== "people" || el.count < 300)
                    failures.push("people_tab:" + (el ? el.displayedCategory + ":" + el.count : "null"));
                if (el) {
                    const revBeforeTone = Emojis.listRevision;
                    el.cycleSkinTone();
                    if (Emojis.skinToneIndex !== 1)
                        failures.push("cycleTone:" + Emojis.skinToneIndex);
                    if (Emojis.listRevision !== revBeforeTone)
                        failures.push("tone_bumped_listRevision");
                    el.setCategory("glyphs");
                }
            } else if (step === 4) {
                const el = findByObjectName(launcherContent, "launcherEmojiList");
                if (!el || el.displayedCategory !== "glyphs" || el.count < 10000)
                    failures.push("glyphs_tab:" + (el ? el.displayedCategory + ":" + el.count : "null"));
                if (el)
                    el.searchTag("fire");
            } else if (step === 5) {
                const el = findByObjectName(launcherContent, "launcherEmojiList");
                if (!el || el.activeCategory !== "all" || !el.selectedData || el.selectedData.char !== "🔥")
                    failures.push("searchTag:" + (el ? el.activeCategory + ":" + (el.selectedData ? el.selectedData.char : "null") : "null"));
                sState.launcher = false;
            } else if (step === 6) {
                sState.launcher = true;
            } else if (step === 7) {
                if (cl.state !== "apps" || activeLoaderCount(cl) !== 1)
                    failures.push("reopen_apps:" + cl.state + ":" + activeLoaderCount(cl));
                console.log("FAILURES=" + (failures.length ? failures.join(";") : "NONE"));
                stop();
                Qt.quit();
                return;
            }
            step++;
        }
    }
}
"""
        rc, out = run_qml(
            qml,
            timeout=25,
            extra_env={"XDG_CONFIG_HOME": cfg_dir, "XDG_CACHE_HOME": cache_dir},
        )
        assert rc == 0, f"quickshell exited {rc}:\n{out}"
        _assert_clean_logs(out, "emoji_launcher_ui")
        assert "FAILURES=NONE" in out, out
        print("PASS: test_emoji_launcher_ui_splitpane_and_navigation")


def main() -> int:
    test_emojis_service_categories_search_and_skintones()
    test_emoji_launcher_ui_splitpane_and_navigation()
    return 0


if __name__ == "__main__":
    sys.exit(main())
