import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets

// An icon from the icon theme (or a file), with a fallback
IconImage {
    id: root

    property string name: ""
    property string fallback: ""
    // A line icon, drawn in the color of text (apps' icons are not)
    property bool line: false

    implicitSize: 22
    asynchronous: true
    // (no blink when it is drawn again)
    backer.retainWhileLoading: true

    // Drawn for the other mode (just switched between light and dark)
    layer.enabled: line && Theme.colorIcons
    layer.effect: MultiEffect { brightness: Theme.dark ? 1 : -1 }

    source: {
        let n = name || "";
        // (an app's tray icon is an address with the icon's name in it)
        if (n.startsWith("image://icon/") && !n.includes("?")) n = n.slice(13);
        if (n.startsWith("/")) return "file://" + n;
        if (n.startsWith("file:") || n.startsWith("image:") || n.startsWith("data:") || n.startsWith("qrc:") || n.startsWith("http"))
            return n;
        // A new address once the icon theme or colors change, so the icon
        // is drawn again. (Quickshell looks in "path" only for an icon the
        // theme doesn't have, and these are ones it has.)
        const again = Theme.iconRevision > 0 ? "?path=/kirkshell-" + Theme.iconRevision : "";
        if (n !== "") {
            const p = Quickshell.iconPath(n, true);
            if (p !== "") return p + again;
        }
        const f = fallback !== "" ? Quickshell.iconPath(fallback, true) : "";
        return f !== "" ? f + again : "";
    }
}
