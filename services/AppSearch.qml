pragma Singleton

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell

/**
 * - Eases fuzzy searching for applications by name
 * - Guesses icon name for window class name
 */
Singleton {
    id: root
    property bool sloppySearch: Config.options?.search.sloppy ?? false
    property real scoreThreshold: 0.2
    property var substitutions: ({
        "code-url-handler": "visual-studio-code",
        "Code": "visual-studio-code",
        "gnome-tweaks": "org.gnome.tweaks",
        "pavucontrol-qt": "pavucontrol",
        "wps": "wps-office2019-kprometheus",
        "wpsoffice": "wps-office2019-kprometheus",
        "footclient": "foot",
    })
    property var regexSubstitutions: [
        {
            "regex": /^steam_app_(\d+)$/,
            "replace": "steam_icon_$1"
        },
        {
            "regex": /Minecraft.*/,
            "replace": "minecraft"
        },
        {
            "regex": /.*polkit.*/,
            "replace": "system-lock-screen"
        },
        {
            "regex": /gcr.prompter/,
            "replace": "system-lock-screen"
        }
    ]

    // Deduped list to fix double icons (first entry per id wins).
    // Single pass with a Set: the previous findIndex-per-entry version was
    // O(n^2) QML property reads, and it re-ran on every DesktopEntries change.
    // Quickshell rescans the desktop entries whenever anything touches a
    // parent of an applications dir (e.g. ~/.hermes being chmod'ed when the
    // Hermes window gains focus), and emits several changes per rescan when an
    // id exists in more than one data dir.
    readonly property list<DesktopEntry> list: {
        const seen = new Set();
        const out = [];
        for (const app of DesktopEntries.applications.values) {
            if (seen.has(app.id)) continue;
            seen.add(app.id);
            out.push(app);
        }
        return out;
    }

    // Bumped once the desktop entry list has been quiet for 250 ms; invalidates
    // the caches below. Debounced because a single rescan can emit many changes
    // in a row, and every bump re-evaluates each guessIcon() binding in the bar.
    property int _listVersion: 0
    onListChanged: listVersionTimer.restart()
    Timer {
        id: listVersionTimer
        interval: 250
        onTriggered: root._listVersion++
    }

    // Caches are plain objects mutated IN PLACE (never reassigned): guessIcon()
    // and fuzzyQuery() run inside other bindings, and writing a property that
    // the running binding also reads would create a binding loop.
    readonly property var _fuzzyCache: ({ version: -1, names: null, icons: null })
    readonly property var _iconMemo: ({ key: "", map: ({}) })

    // Fuzzy indexes are only needed by a search / an icon fallback, so build
    // them lazily (once per list version) instead of eagerly on every change.
    function _ensureFuzzyCache() {
        const c = root._fuzzyCache;
        if (c.version !== root._listVersion) {
            c.version = root._listVersion;
            c.names = null;
            c.icons = null;
        }
        return c;
    }
    function preppedNames() {
        const c = root._ensureFuzzyCache();
        if (!c.names) c.names = root.list.map(a => ({
            name: Fuzzy.prepare(`${a.name} `),
            entry: a
        }));
        return c.names;
    }
    function preppedIcons() {
        const c = root._ensureFuzzyCache();
        if (!c.icons) c.icons = root.list.map(a => ({
            name: Fuzzy.prepare(`${a.icon} `),
            entry: a
        }));
        return c.icons;
    }

    // Window class -> desktop entry via StartupWMClass (lowercased). Webapps
    // (shell webapps, webapp-manager, Chromium/Brave "install as app") open as
    // e.g. "brave-mega.nz__-Default", which only their launcher's
    // StartupWMClass knows; this gives them the launcher's icon.
    readonly property var startupClassEntries: {
        const map = {};
        for (const app of root.list) {
            const cls = (app.startupClass ?? "").toLowerCase();
            if (cls !== "" && !(cls in map)) map[cls] = app;
        }
        return map;
    }

    function fuzzyQuery(search: string): var { // Idk why list<DesktopEntry> doesn't work
        if (root.sloppySearch) {
            const results = list.map(obj => ({
                entry: obj,
                score: Levendist.computeScore(obj.name.toLowerCase(), search.toLowerCase())
            })).filter(item => item.score > root.scoreThreshold)
                .sort((a, b) => b.score - a.score)
            return results
                .map(item => item.entry)
        }

        return Fuzzy.go(search, root.preppedNames(), {
            all: true,
            key: "name"
        }).map(r => {
            return r.obj.entry
        });
    }

    function iconExists(iconName) {
        if (!iconName || iconName.length == 0) return false;
        return (SystemAppearance.iconPath(iconName, true).length > 0) 
            && !iconName.includes("image-missing");
    }

    function getReverseDomainNameAppName(str) {
        return str.split('.').slice(-1)[0]
    }

    function getKebabNormalizedAppName(str) {
        return str.toLowerCase().replace(/\s+/g, "-");
    }

    function getUndescoreToKebabAppName(str) {
        return str.toLowerCase().replace(/_/g, "-");
    }

    // Memoized per (desktop entry list, icon theme, resolved-icon revision):
    // window classes with no desktop entry (e.g. com.nousresearch.hermes vs
    // StartupWMClass=Hermes) fall through to fuzzy searches, and the bar calls
    // this for every window-list update. The key reads keep bindings reactive
    // to the same inputs iconPath() already depends on.
    function guessIcon(str) {
        if (!str || str.length == 0) return "image-missing";
        const key = `${root._listVersion}|${SystemAppearance.iconTheme}|${SystemAppearance.iconRevision}`;
        const memo = root._iconMemo;
        if (memo.key !== key) {
            memo.key = key;
            memo.map = ({});
        }
        if (str in memo.map) return memo.map[str];
        const result = root._guessIconUncached(str);
        memo.map[str] = result;
        return result;
    }

    function _guessIconUncached(str) {
        // Quickshell's desktop entry lookup
        const entry = DesktopEntries.byId(str);
        if (entry) return entry.icon;

        // Launcher whose StartupWMClass is this window class (webapps)
        const classEntry = root.startupClassEntries[str.toLowerCase()];
        if (classEntry && classEntry.icon) return classEntry.icon;

        // Normal substitutions
        if (substitutions[str]) return substitutions[str];
        if (substitutions[str.toLowerCase()]) return substitutions[str.toLowerCase()];

        // Regex substitutions
        for (let i = 0; i < regexSubstitutions.length; i++) {
            const substitution = regexSubstitutions[i];
            const replacedName = str.replace(
                substitution.regex,
                substitution.replace,
            );
            if (replacedName != str) return replacedName;
        }

        // Icon exists -> return as is
        if (iconExists(str)) return str;


        // Simple guesses
        const lowercased = str.toLowerCase();
        if (iconExists(lowercased)) return lowercased;

        const reverseDomainNameAppName = getReverseDomainNameAppName(str);
        if (iconExists(reverseDomainNameAppName)) return reverseDomainNameAppName;

        const lowercasedDomainNameAppName = reverseDomainNameAppName.toLowerCase();
        if (iconExists(lowercasedDomainNameAppName)) return lowercasedDomainNameAppName;

        const kebabNormalizedGuess = getKebabNormalizedAppName(str);
        if (iconExists(kebabNormalizedGuess)) return kebabNormalizedGuess;

        const undescoreToKebabGuess = getUndescoreToKebabAppName(str);
        if (iconExists(undescoreToKebabGuess)) return undescoreToKebabGuess;

        // Search in desktop entries
        const iconSearchResults = Fuzzy.go(str, root.preppedIcons(), {
            all: true,
            key: "name"
        }).map(r => {
            return r.obj.entry
        });
        if (iconSearchResults.length > 0) {
            const guess = iconSearchResults[0].icon
            if (iconExists(guess)) return guess;
        }

        const nameSearchResults = root.fuzzyQuery(str);
        if (nameSearchResults.length > 0) {
            const guess = nameSearchResults[0].icon
            if (iconExists(guess)) return guess;
        }

        // Quickshell's desktop entry lookup
        const heuristicEntry = DesktopEntries.heuristicLookup(str);
        if (heuristicEntry) return heuristicEntry.icon;

        // Give up
        return "application-x-executable";
    }
}
