import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.desktop
import qs.services

// The desktop background. Uses, in order: the picture set in Kirkshell's
// settings, the wallpaper you chose in Plasma, or the Kirkus wallpaper.
// The desktop's icons and menu are drawn on it.
PanelWindow {
    id: root

    required property var modelData
    property string file: ""

    screen: modelData
    color: Theme.view
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "kirkshell-wallpaper"
    // (the desktop takes the keyboard when it is clicked)
    WlrLayershell.keyboardFocus: !desktop.wantKeys ? WlrKeyboardFocus.None
        : desktop.keysKick ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function resolve() {
        resolver.running = false;
        resolver.running = true;
    }

    Component.onCompleted: resolve()
    // (the window overview shows it too)
    onFileChanged: if (screen) Overview.setWallpaper(screen.name, file)

    Connections {
        target: Settings
        function onWallpaperChanged() { root.resolve(); }
    }

    Connections {
        target: Theme
        function onDarkChanged() { root.resolve(); }
    }

    // Find the picture: a file, or the best image in a wallpaper package
    Process {
        id: resolver
        environment: ({
            KS_WALLPAPER: Settings.wallpaper,
            KS_DARK: Theme.dark ? "1" : "0",
            KS_WIDTH: String(root.screen ? root.screen.width : 1920)
        })
        command: ["sh", "-c", `
            cfg="\${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
            data="\${XDG_DATA_HOME:-$HOME/.local/share}"
            plasma=""
            if [ -r "$cfg" ]; then
                plasma=$(awk '/^\\[Containments\\]\\[[0-9]+\\]\\[Wallpaper\\]\\[org.kde.image\\]\\[General\\]$/ {f=1; next}
                              /^\\[/ {f=0}
                              f && /^Image=/ {sub(/^Image=/, ""); print; exit}' "$cfg")
            fi
            for w in "$KS_WALLPAPER" "$plasma" "$data/wallpapers/kirkus" /usr/share/wallpapers/kirkus; do
                [ -n "$w" ] || continue
                w=\${w#file://}
                w=\${w%/}
                case "$w" in "~"/*) w="$HOME/\${w#\\~/}" ;; esac
                if [ -f "$w" ]; then printf '%s\\n' "$w"; exit 0; fi
                if [ -d "$w/contents" ]; then
                    if [ "$KS_DARK" = 1 ]; then subs="images_dark images"; else subs="images images_dark"; fi
                    for s in $subs; do
                        [ -d "$w/contents/$s" ] || continue
                        best=$(ls "$w/contents/$s" | awk -F'[x.]' -v want="$KS_WIDTH" '
                            { w = $1 + 0; d = w - want; if (d < 0) d = -d * 2;
                              if (best == "" || d < bd) { best = $0; bd = d } }
                            END { print best }')
                        if [ -n "$best" ]; then printf '%s\\n' "$w/contents/$s/$best"; exit 0; fi
                    done
                fi
            done`]
        stdout: StdioCollector {
            onStreamFinished: root.file = text.trim()
        }
    }

    Image {
        id: image
        anchors.fill: parent
        source: root.file !== "" ? "file://" + root.file : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(root.screen ? root.screen.width : 1920, root.screen ? root.screen.height : 1080)
        asynchronous: true
        cache: false
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 400 } }
    }

    Desktop {
        id: desktop
        anchors.fill: parent
        screen: root.screen
    }
}
