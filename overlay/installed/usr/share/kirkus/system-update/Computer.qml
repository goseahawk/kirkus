import QtQuick
import Quickshell
import Quickshell.Io

// This computer's updates: what backend.py says about them, and what is asked of it.
Scope {
    id: root

    // What to show. backend.py explains each part, at Backend.now, card and versions
    property var now: null
    readonly property var card: now ? now.card : ({ name: "checking", heading: "", body: "" })
    property var versions: []
    property var history: []

    // An update's output came in: whole lines, from its start if `fresh`
    signal output(var lines, bool fresh)
    // Something asked for with `ask` is done ("arch")
    signal done(string what)

    function ask(what, more) {
        program.write(JSON.stringify(Object.assign({ do: what }, more || {})) + "\n");
    }

    function read(line) {
        const said = JSON.parse(line);
        if (said.versions) versions = said.versions;
        if (said.history) history = said.history;
        if (said.now) now = said.now;
        if (said.log) output(said.log, said.fresh);
        if (said.done) done(said.done);
    }

    Process {
        id: program
        running: true
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellPath("backend.py")]
        stdout: SplitParser { onRead: line => root.read(line) }
        onExited: code => {
            console.error("backend.py stopped by itself:", code);
            Qt.exit(1);
        }
    }
}
