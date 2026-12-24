import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets

// An icon from the icon theme (Icons finds it) or a file, with a fallback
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
        return Icons.find(n, line) || Icons.find(fallback, line);
    }
}
