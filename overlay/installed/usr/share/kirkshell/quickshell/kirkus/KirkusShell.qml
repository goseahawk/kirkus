import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// What kirkus adds to the shell itself (shell.qml has it). kirk-system-update opens kirkus's pages in Kirkshell
// Settings with "qs ipc call kirkus open PAGE": a Kirkshell without them (an account's own copy, or one from before)
// doesn't answer, and it opens System Update's own window instead.
Scope {
    IpcHandler {
        target: "kirkus"
        function open(page: string): void { Ui.openSettings(page || "updates"); }
    }
}
