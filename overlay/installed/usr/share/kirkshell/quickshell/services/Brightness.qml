pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen and keyboard backlight (via brightnessctl)
Singleton {
    id: root

    property bool available: false
    property real value: 0          // 0..1
    property bool keyboardAvailable: false
    property real keyboard: 0

    function refresh() {
        if (!reader.running) reader.running = true;
    }

    function set(v) {
        v = Math.max(0.01, Math.min(1, v));
        value = v;
        Quickshell.execDetached(["brightnessctl", "-q", "set", Math.round(v * 100) + "%"]);
    }

    function setKeyboard(v) {
        v = Math.max(0, Math.min(1, v));
        keyboard = v;
        Quickshell.execDetached(["brightnessctl", "-q", "-d", "*::kbd_backlight", "set", Math.round(v * 100) + "%"]);
    }

    Process {
        id: reader
        running: true
        command: ["sh", "-c", "brightnessctl -m -c backlight 2>/dev/null | head -1; echo '--'; brightnessctl -m -d '*::kbd_backlight' 2>/dev/null | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("--");
                const screen = (parts[0] || "").trim().split(",");
                const kbd = (parts[1] || "").trim().split(",");
                root.available = screen.length >= 5;
                if (root.available) root.value = parseInt(screen[3]) / 100;
                root.keyboardAvailable = kbd.length >= 5;
                if (root.keyboardAvailable) root.keyboard = parseInt(kbd[3]) / 100;
            }
        }
    }
}
