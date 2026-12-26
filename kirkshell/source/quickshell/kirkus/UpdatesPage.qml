import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.settings

// Updates, in Kirkshell Settings (and System Update's own window): whether there's a new version of kirkus,
// installing it, and how the next ones come. Versions and History are part of it.
SettingsPage {
    id: page

    readonly property var computer: Kirkus.computer
    readonly property var now: computer.now
    readonly property bool ready: now !== null
    // An update's output is shown
    property bool detailed: false
    // The advanced options are shown
    property bool advanced: false
    // Arch mode as picked in the switch, until it's on or off
    property var wanted: null

    title: "Updates"
    description: ready ? now.about : ""

    onShown: computer.use(page)
    Component.onDestruction: computer.leave(page)

    // Versions, with one version's notes open ("": none)
    function showVersion(version) {
        computer.openVersion = version;
        Ui.settingsPage = "versions";
    }

    function problem(where) {
        return ready && now.problem.where === where ? now.problem.text : "";
    }

    function clicked(button) {
        const what = button.do;
        if (!what.ask) {
            computer.ask(what.do, what);
            return;
        }
        question.ask({
            title: `Install kirkus ${what.version}?`,
            text: "Your computer gets this version and the system software that came with it. It takes a few minutes, then you restart.",
            yes: "Install",
            run: () => computer.ask(what.do, what)
        });
    }

    function archMode(on) {
        question.ask(on ? {
            title: "Turn on Arch mode?",
            text: "Everything is as new as it gets: each update comes as soon as Arch Linux publishes it, without the week in which Arch's own users try it first."
                + "\n\nNow and then an update needs a step by hand. Arch's news says so: read it before updating. Automatic updates wait while there's news."
                + "\n\nYou can't go back to an earlier version of kirkus in Arch mode" + (now.snapshots ? ", but snapshots still work." : "."),
            yes: "Turn On",
            run: () => setArchMode(true)
        } : {
            title: "Turn off Arch mode?",
            text: "kirkus's versions choose your system software again. You keep the newer software you have, and they take over as they catch up.",
            yes: "Turn Off",
            run: () => setArchMode(false)
        });
    }

    function setArchMode(on) {
        wanted = on;
        computer.ask("arch", { on: on });
    }

    Connections {
        target: page.computer
        function onOutput(lines, fresh) {
            output.add(lines, fresh);
        }
        function onDone(what) {
            if (what !== "arch" || page.wanted !== true) return;
            question.ask({
                title: "Arch mode is on. Update now?",
                text: "Your computer gets the newest software Arch Linux has published. If Arch has posted news since your last update, read that first.",
                yes: "Update Now",
                no: "Later",
                run: () => page.computer.ask("update")
            });
        }
    }

    onDetailedChanged: computer.ask("log", { on: detailed })

    // ---- What needs doing first
    Card {
        visible: page.ready && page.now.restart

        SettingRow {
            title: "Restart to finish updating"
            note: "Your computer uses the new software once it has restarted."

            KButton {
                text: "Restart Now"
                primary: true
                onClicked: page.computer.ask("restart")
            }
        }
    }
    // (a snapshot restored on Snapshots comes back as the computer restarts; kirk-update waits for that)
    Card {
        visible: Kirkus.restored !== "" && !(page.ready && page.now.restart)

        SettingRow {
            title: "Restart to finish restoring a snapshot"
            note: "kirkus doesn't update until then."

            KButton {
                text: "Restart Now"
                primary: true
                onClicked: page.computer.ask("restart")
            }
        }
    }
    // (nor does it started from a snapshot in the boot menu: the usual system wouldn't have the update)
    Card {
        visible: Kirkus.booted && Kirkus.restored === ""

        SettingRow {
            title: "Started from a snapshot"
            note: "An update would be gone when you restart, so kirkus doesn't update now. Restore the snapshot to keep it, or restart as usual."

            KButton {
                visible: Ui.settingsOpen
                text: "Show Snapshots"
                onClicked: Ui.settingsPage = "snapshots"
            }
        }
    }
    Card {
        id: archNews
        readonly property var news: page.ready ? page.now.news : null
        visible: news !== null

        SettingRow {
            title: "Arch Linux has posted news since your last update"
            note: archNews.news === null ? ""
                : `“${archNews.news.title}”` + (archNews.news.more > 0 ? `, and ${archNews.news.more} more` : "")
                  + ". Read it before updating: it may ask you to do something first."

            KButton {
                text: "Read the News"
                onClicked: Quickshell.execDetached(["xdg-open", archNews.news.link])
            }
        }
    }

    // ---- How it stands
    StatusCard {
        card: page.computer.card
        waiting: page.ready && page.now.asking !== "" || Kirkus.fleeting && page.computer.card.name !== "offline"
        detailed: page.detailed
        onClicked: button => page.clicked(button)
        onShowNews: page.showVersion(page.computer.versions.length > 0 ? page.computer.versions[0].version : "")
        onShowDetails: page.detailed = !page.detailed
    }
    Note {
        Layout.leftMargin: 4
        visible: text !== ""
        text: page.problem("start")
        color: Theme.negative
    }
    ColumnLayout {
        visible: page.detailed && !!page.computer.card.details
        Layout.fillWidth: true
        spacing: 6

        Output {
            id: output
        }
        Note {
            Layout.leftMargin: 4
            text: "Every update's whole output, in Konsole: journalctl -u 'kirk-*update*'"
        }
    }

    // ---- The next ones
    Card {
        ChoiceRow {
            enabled: page.ready && page.now.asking === ""
            title: "Automatic updates"
            note: page.problem("auto") !== "" ? page.problem("auto")
                : !page.ready ? ""
                : page.now.auto === "no" ? "kirkus doesn't look for updates by itself. Look here now and then."
                : page.now.auto === "notify" ? "You're told when a new version of kirkus is ready. Install it here."
                : "New versions of kirkus install once they're out, and apps from Discover update once a week. kirkus waits until you're plugged in and not on a metered connection"
                  + (page.now.snapshots ? ", and takes a snapshot first." : ".")
            noteColor: page.problem("auto") !== "" ? Theme.negative : Theme.textMuted
            popupLayer: page.popupLayer
            value: page.ready ? page.now.auto : "yes"
            options: [
                { value: "yes", text: "On" },
                { value: "notify", text: "Just tell me" },
                { value: "no", text: "Off" }
            ]
            onActivated: v => { if (v !== page.now.auto) page.computer.ask("auto", { mode: v }) }
        }
        SettingRow {
            readonly property bool arch: page.ready && page.now.arch
            readonly property bool snapshots: page.ready && page.now.snapshots
            visible: !arch || snapshots
            title: "Something stopped working after an update?"
            note: arch ? "Restore a snapshot from before it."
                : "Go back to the version you had before" + (snapshots ? ", or restore a snapshot." : ".")

            KButton {
                text: "Go Back…"
                onClicked: page.showVersion("")
            }
        }
    }

    // ---- More about them
    Card {
        SettingRow {
            title: "Versions"
            note: "What's new in each version of kirkus."

            KButton {
                text: "Show Versions"
                onClicked: page.showVersion("")
            }
        }
        SettingRow {
            title: "History"
            note: "Every update this computer has had."

            KButton {
                text: "Show History"
                onClicked: Ui.settingsPage = "history"
            }
        }
    }

    // ---- What most people never need
    KButton {
        text: "Advanced Options"
        icon: page.advanced ? "chevron-up" : "chevron-down"
        onClicked: page.advanced = !page.advanced
    }
    Card {
        visible: page.advanced

        SwitchRow {
            enabled: page.ready && page.now.asking === "" && !page.now.busy && !Kirkus.fleeting
            title: "Arch mode"
            note: page.problem("arch") !== "" ? page.problem("arch")
                : "Get system software straight from Arch Linux as soon as it's out, instead of a week later with kirkus's versions."
            noteColor: page.problem("arch") !== "" ? Theme.negative : Theme.textMuted
            checked: page.ready && page.now.arch
            onToggled: on => page.archMode(on)
        }
    }

    Question {
        id: question
    }
}
