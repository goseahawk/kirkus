pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Finds the picture for the name of an icon, in the icon theme.
//
// Kirkshell's own icons are Conflux (services/IconTheme.qml), with two
// additions for the shell: folders in the accent color, which are taken
// right from their files, as the shell itself only gets a new icon theme
// some seconds later (qt6ct); and line icons for what Conflux has a picture
// of, by names of their own.
Singleton {
    id: root

    // The folder with your icon themes, and Conflux's in it
    readonly property string home: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/icons"
    readonly property string conflux: "Conflux-Kirkshell"

    // Where the folders are, while Conflux is used: "file:///.../places/scalable/"
    // (IconTheme sets it)
    property string folders: ""
    // Their names, and those of the line icons ({ name: true })
    readonly property var folderNames: folderList.names
    readonly property var lineNames: lineList.names

    // The address of a picture for this name, or "". line: a line icon
    function find(name, line) {
        if (!name) return "";
        // (in this order, a new accent color only has folders looked up again)
        if (!line && folderNames[name] === true && folders !== "") return folders + name + ".svg";
        const path = line && lineNames[name] === true && Quickshell.iconPath("kirkshell-" + name, true) || Quickshell.iconPath(name, true);
        // A new address once the icon theme or colors change, so the icon
        // is drawn again. (Quickshell looks in "path" only for an icon the
        // theme doesn't have, and these are ones it has.)
        return path !== "" && Theme.iconRevision > 0 ? path + "?path=/kirkshell-" + Theme.iconRevision : path;
    }

    // Once Conflux has been downloaded
    function readNames() {
        folderList.reload();
        lineList.reload();
    }

    // bin/kirkshell-icons wrote them, a name on each line. They are there
    // before the first icon is drawn, and only new ones are passed on, as
    // every icon is looked up again then (that takes a moment)
    component NameList: FileView {
        id: list
        property var names: ({})
        property string last: ""
        blockLoading: true
        printErrors: false

        function read() {
            const now = list.text();
            if (now === list.last) return;
            list.last = now;
            const m = {};
            for (const name of now.split("\n")) if (name !== "") m[name] = true;
            list.names = m;
        }

        onLoaded: list.read()
        Component.onCompleted: list.read()
    }

    NameList {
        id: folderList
        path: root.home + "/" + root.conflux + "/folders.list"
    }

    NameList {
        id: lineList
        path: root.home + "/" + root.conflux + "/lines.list"
    }
}
