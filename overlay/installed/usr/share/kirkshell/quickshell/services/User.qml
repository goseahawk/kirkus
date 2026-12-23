pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Who is logged in (name and picture) and their usual folders
Singleton {
    id: root

    readonly property string login: Quickshell.env("USER") || ""
    readonly property string home: Quickshell.env("HOME") || ""
    property string fullName: ""
    property string avatar: ""
    // (changes when the picture is changed, so pictures shown are read again)
    property int avatarVersion: 0
    readonly property string avatarUrl: avatar !== "" ? "file://" + avatar + "?v=" + avatarVersion : ""
    readonly property string name: fullName !== "" ? fullName : login
    property var dirs: ({})
    // (dirs has been read)
    property bool dirsLoaded: false

    // Places in the launcher, like Kickoff's "Computer" list
    readonly property var places: {
        const d = dirs;
        const list = [{ name: "Home", icon: "user-home", url: home }];
        const known = [
            ["DESKTOP", "Desktop", "user-desktop"],
            ["DOCUMENTS", "Documents", "folder-documents"],
            ["DOWNLOAD", "Downloads", "folder-download"],
            ["MUSIC", "Music", "folder-music"],
            ["PICTURES", "Pictures", "folder-pictures"],
            ["VIDEOS", "Videos", "folder-videos"]
        ];
        for (const k of known) {
            const p = d[k[0]];
            if (p && p !== home) list.push({ name: k[1], icon: k[2], url: p });
        }
        list.push({ name: "Trash", icon: "user-trash", url: "trash:/" });
        list.push({ name: "Root", icon: "folder-root", url: "/" });
        return list;
    }

    function openPlace(url) {
        if (url.startsWith("trash:")) Quickshell.execDetached(["dolphin", url]);
        else Quickshell.execDetached(["xdg-open", url]);
    }

    // read the name and picture again (Settings > Users changed them)
    function reload() {
        reader.running = true;
    }

    Process {
        id: reader
        running: true
        // (the picture: AccountsService's first, as KDE apps and the login
        // screen look for it)
        command: ["sh", "-c", `
            for f in "/var/lib/AccountsService/icons/$USER" "$HOME/.face.icon" "$HOME/.face"; do
                if [ -r "$f" ] && [ -s "$f" ]; then printf 'avatar\\t%s\\n' "$f"; break; fi
            done
            printf 'name\\t%s\\n' "$(getent passwd "$USER" | cut -d: -f5 | cut -d, -f1)"
            for d in DESKTOP DOCUMENTS DOWNLOAD MUSIC PICTURES VIDEOS; do
                printf 'dir\\t%s\\t%s\\n' "$d" "$(xdg-user-dir "$d" 2>/dev/null)"
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const dirs = {};
                let avatar = "";
                for (const line of text.split("\n")) {
                    const f = line.split("\t");
                    if (f[0] === "avatar") avatar = f[1];
                    else if (f[0] === "name") root.fullName = (f[1] || "").trim();
                    else if (f[0] === "dir" && f[2]) dirs[f[1]] = f[2];
                }
                root.avatar = avatar;
                root.avatarVersion++;
                root.dirs = dirs;
                root.dirsLoaded = true;
            }
        }
    }
}
