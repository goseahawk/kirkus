import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.desktop
import qs.services

// The desktop background: the picture set in Kirkshell's settings, or the
// default one (bin/kirkshell-wallpaper finds it). The desktop's icons and
// menu are drawn on it.
PanelWindow {
    id: root

    required property var modelData
    property string file: ""
    // Whether it is a bright picture, on the whole: names of files on it are
    // dark then, not white
    readonly property bool bright: {
        const c = average.colors[0];
        return c ? 0.3 * c.r + 0.59 * c.g + 0.11 * c.b > 0.55 : !Theme.dark;
    }

    // The screen's size in its own pixels
    readonly property size pixels: Qt.size(Math.round((screen ? screen.width : 1920) * devicePixelRatio),
                                           Math.round((screen ? screen.height : 1080) * devicePixelRatio))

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

    // (once for what changes together)
    Component.onCompleted: Qt.callLater(resolve)
    onPixelsChanged: Qt.callLater(resolve)

    Connections {
        target: Settings
        function onWallpaperChanged() { Qt.callLater(root.resolve); }
    }

    Connections {
        target: Theme
        function onDarkChanged() { Qt.callLater(root.resolve); }
    }

    Process {
        id: resolver
        command: [Quickshell.shellDir + "/../bin/kirkshell-wallpaper", Theme.dark ? "dark" : "light",
                  root.pixels.width + "x" + root.pixels.height, Settings.wallpaper]
        stdout: StdioCollector {
            onStreamFinished: {
                const [shown, dark] = text.trim().split("\n");
                root.file = shown;
                // (others show it too)
                if (root.screen) Overview.setWallpaper(root.screen.name, shown, dark || shown);
            }
        }
    }

    // (all of the picture's colors in one)
    ColorQuantizer {
        id: average
        source: root.file !== "" ? "file://" + root.file : ""
        depth: 0
        rescaleSize: 64
    }

    // (under it: a picture for the login screen being drawn)
    Loader {
        active: LoginScreen.drawing !== "" && root.screen === LoginScreen.screen
        sourceComponent: LoginPicture {
            width: root.width
            height: root.height
            screenName: root.screen.name
            density: root.devicePixelRatio
        }
    }

    Image {
        id: image
        anchors.fill: parent
        source: root.file !== "" ? "file://" + root.file : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: root.pixels
        asynchronous: true
        cache: false
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 400 } }
    }

    Desktop {
        id: desktop
        anchors.fill: parent
        screen: root.screen
        bright: root.bright
    }
}
