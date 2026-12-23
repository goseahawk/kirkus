pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Colors and fonts. Taken from the KDE color scheme (kdeglobals), the one
// Kirkshell Settings > Appearance sets, so the shell always matches KDE apps.
// Falls back to the Kirkus palette.
Singleton {
    id: root

    // Kirkus palette, and the accent color to start with (install.sh,
    // bin/kirkshell and hypr/kirkshell/kde.lua have it too)
    readonly property color ink: "#16171b"
    readonly property color bone: "#f3efe6"
    readonly property color graphite: "#2e2f34"
    readonly property color purple: "#9b6ef3"

    property var scheme: ({})

    // Goes up when the icon theme or the colors change (Kirkshell Settings >
    // Appearance), once the shell has them, so that icons are drawn again
    property int iconRevision: 0
    // Between a switch to light or dark and that (some seconds with qt6ct)
    property bool iconsBehind: false
    // Line icons get their color from KIcon then, and while no colors were
    // ever picked: the shell is dark, but the icons suit KDE's own colors,
    // which are light
    readonly property bool colorIcons: iconsBehind || value("Colors:Window", "BackgroundNormal", "") === ""

    function redrawIcons() {
        iconRevision++;
        if (iconsBehind) iconsBehindEnd.interval = 400;
        if (iconsBehind) iconsBehindEnd.restart();
    }

    onDarkChanged: {
        if (!started.done) return;
        iconsBehind = true;
        iconsBehindEnd.interval = 9000;
        iconsBehindEnd.restart();
    }

    Timer {
        id: iconsBehindEnd
        onTriggered: root.iconsBehind = false
    }

    // (the colors are read as the shell starts: that is no switch)
    Timer {
        id: started
        property bool done: false
        running: true
        interval: 3000
        onTriggered: done = true
    }

    readonly property color window: schemeColor("Colors:Window", "BackgroundNormal", "#1f2025")
    readonly property color view: schemeColor("Colors:View", "BackgroundNormal", "#16171b")
    readonly property color button: schemeColor("Colors:Button", "BackgroundNormal", "#292a30")
    readonly property color text: schemeColor("Colors:Window", "ForegroundNormal", "#f3efe6")
    readonly property color textMuted: schemeColor("Colors:Window", "ForegroundInactive", "#a29e95")
    readonly property color accent: generalAccent !== "" ? parseColor(generalAccent, purple) : schemeColor("Colors:Selection", "BackgroundNormal", purple)
    readonly property color accentText: schemeColor("Colors:Selection", "ForegroundNormal", "#16171b")
    readonly property color negative: schemeColor("Colors:Window", "ForegroundNegative", "#f07066")
    readonly property color positive: schemeColor("Colors:Window", "ForegroundPositive", "#78be82")
    readonly property color neutral: schemeColor("Colors:Window", "ForegroundNeutral", "#f2a93b")
    readonly property color tooltip: schemeColor("Colors:Tooltip", "BackgroundNormal", "#1f2025")
    readonly property color tooltipText: schemeColor("Colors:Tooltip", "ForegroundNormal", "#f3efe6")
    readonly property bool dark: (0.299 * window.r + 0.587 * window.g + 0.114 * window.b) < 0.5

    // Lines and hover/press shades on top of the window color
    readonly property color line: Qt.rgba(text.r, text.g, text.b, 0.12)
    readonly property color hover: Qt.rgba(text.r, text.g, text.b, 0.08)
    readonly property color pressed: Qt.rgba(text.r, text.g, text.b, 0.14)
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, 0.22)

    // Kirkshell's own surfaces, from back to front: a window's frame (the
    // window color, as its title bar has), a page in it and cards on the
    // page. Worked out from the window color, so they suit light and dark
    // colors alike. The buttons and lists on them are a shade of the text
    // color, to stand out on see-through pop-ups too.
    readonly property color page: dark ? mix(window, text, 0.025) : mix(window, white, 0.45)
    readonly property color card: dark ? mix(window, text, 0.062) : mix(window, white, 0.88)
    readonly property color control: alpha(text, dark ? 0.09 : 0.1)
    readonly property color controlHover: alpha(text, dark ? 0.14 : 0.15)
    readonly property color controlPressed: alpha(text, dark ? 0.18 : 0.19)
    // Thin outlines round cards, pop-ups and the panel
    readonly property color edge: alpha(text, dark ? 0.08 : 0.12)
    // Text that matters least (dates, other months' days); still easy to read
    readonly property color textDim: mix(text, window, dark ? 0.42 : 0.36)
    // The accent color for words: as much of it as can still be read well
    readonly property color accentWords: {
        for (let t = 0; t < 1; t += 0.05) {
            const c = mix(accent, text, t);
            if (contrast(c, window) >= 4.8) return c;
        }
        return text;
    }

    // The panel, pop-ups, menus and notifications: see-through, with the
    // blur Hyprland puts behind them, unless Reduce transparency is on
    // (Kirkshell Settings > Appearance)
    readonly property bool glass: !Settings.reduceTransparency
    readonly property color surface: dark ? mix(window, black, 0.04) : mix(window, white, 0.4)
    readonly property color glassSurface: alpha(surface, glass ? (dark ? 0.8 : 0.9) : 1)
    readonly property color black: Qt.rgba(0, 0, 0, 1)
    readonly property color white: Qt.rgba(1, 1, 1, 1)

    readonly property string generalAccent: value("General", "AccentColor", "")

    // Fonts: the general font from Kirkshell Settings > Appearance; DM Sans
    // for the lock screen's clock and date.
    readonly property var fontParts: value("General", "font", "Google Sans,10").split(",")
    readonly property string fontFamily: fontParts[0] || "Google Sans"
    readonly property real fontSize: Math.max(7, parseFloat(fontParts[1]) || 10)
    readonly property real smallFontSize: Math.max(7, fontSize - 1)
    readonly property string brandFont: "DM Sans"

    // Sizes. Corners: buttons, fields and list rows; cards; pop-ups and
    // menus; the big pop-ups (launcher, quick settings)
    readonly property int radius: 9
    readonly property int cardRadius: 12
    readonly property int bigRadius: 16
    readonly property int hugeRadius: 20
    readonly property int spacing: 6
    // Text size of page titles in Kirkshell Settings
    readonly property real titleFontSize: fontSize + 8
    readonly property real animationFactor: {
        const f = parseFloat(value("KDE", "AnimationDurationFactor", "1"));
        return isNaN(f) ? 1 : Math.max(0, f);
    }
    // Hover and press; pop-ups opening; bigger moves
    readonly property int shortAnim: Math.round(120 * animationFactor)
    readonly property int popAnim: Math.round(180 * animationFactor)
    readonly property int longAnim: Math.round(220 * animationFactor)

    function value(group, key, fallback) {
        const g = scheme[group];
        if (!g || g[key] === undefined || g[key] === "") return fallback;
        return g[key];
    }

    function schemeColor(group, key, fallback) {
        return parseColor(value(group, key, ""), fallback);
    }

    function parseColor(v, fallback) {
        if (!v) return fallback;
        const m = String(v).match(/^\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)(?:\s*,\s*(\d+))?/);
        if (m) return Qt.rgba(m[1] / 255, m[2] / 255, m[3] / 255, m[4] !== undefined ? m[4] / 255 : 1);
        if (/^\s*#[0-9a-fA-F]{6,8}\s*$/.test(v)) return String(v).trim();
        return fallback;
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // How well two colors can be told apart (WCAG: 1 to 21)
    function contrast(a, b) {
        const light = c => {
            const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
            return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
        };
        const x = light(a), y = light(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    function parseIni(text, into) {
        let group = "";
        const lines = (text || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.length === 0 || line[0] === "#" || line[0] === ";") continue;
            const g = line.match(/^\[(.*)\]$/);
            if (g) {
                group = g[1];
                if (!into[group]) into[group] = {};
                continue;
            }
            const eq = line.indexOf("=");
            if (eq <= 0 || group === "") continue;
            const key = line.slice(0, eq).trim().replace(/\[\$[a-z]+\]$/, "");
            into[group][key] = line.slice(eq + 1).trim();
        }
        return into;
    }

    function rebuild() {
        const merged = {};
        parseIni(systemFile.ok ? systemFile.text() : "", merged);
        parseIni(userFile.ok ? userFile.text() : "", merged);
        scheme = merged;
    }

    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")

    property FileView systemFile: FileView {
        property bool ok: false
        path: "/etc/xdg/kdeglobals"
        watchChanges: true
        printErrors: false
        onLoaded: { ok = true; root.rebuild(); }
        onLoadFailed: { ok = false; root.rebuild(); }
        onFileChanged: reload()
    }

    property FileView userFile: FileView {
        property bool ok: false
        path: root.configHome + "/kdeglobals"
        watchChanges: true
        printErrors: false
        onLoaded: { ok = true; root.rebuild(); }
        onLoadFailed: { ok = false; root.rebuild(); }
        onFileChanged: reload()
    }
}
