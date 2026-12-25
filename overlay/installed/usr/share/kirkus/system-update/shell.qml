//@ pragma AppId kirkus-auto-update
//@ pragma Env QS_NO_RELOAD_POPUP=1

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.common
import qs.settings

// System Update, kirkus's update window: whether there's a newer version, installing it, automatic updates,
// going back to an earlier version, and past updates. (kirk-system-update opens it.)
//
// It's made of Kirkshell's own parts, so it looks and works like Kirkshell Settings, light or dark, and stays
// that way as Kirkshell changes: "common" and "settings" here are links to them. kirkshell/check.sh opens it
// with every new Kirkshell. What it shows comes from backend.py (Computer.qml).
ShellRoot {
    id: root

    // The page shown (kirk-system-update PAGE opens it at another), and the version opened on Versions
    property string page: "updates"
    property string openVersion: ""

    readonly property var pages: [
        { id: "updates", name: "Updates", icon: "refresh-cw" },
        { id: "versions", name: "Versions", icon: "history" },
        { id: "history", name: "History", icon: "clipboard-list" }
    ]

    // (an update puts new files in this folder: a window that's open keeps the ones it started with)
    settings.watchFiles: false

    function showPage(name) {
        if (pages.some(p => p.id === name)) page = name;
    }
    Component.onCompleted: showPage(Quickshell.env("KIRK_PAGE"))

    // Opened again while it's open: to the front
    readonly property var own: Hyprland.toplevels.values.find(t => t.title === win.title) ?? null
    function show() {
        if (own && Quickshell.env("KIRKSHELL_DIR")) {
            Hyprland.dispatch("kirkshell.activate('0x" + String(own.address).replace(/^0x/, "") + "')");
        } else {
            win.visible = false;
            win.visible = true;
        }
    }

    IpcHandler {
        target: "window"
        function open(page: string): void {
            root.showPage(page);
            root.show();
        }
    }

    Computer {
        id: computer
    }

    FloatingWindow {
        id: win

        title: "System Update"
        color: Theme.window
        implicitWidth: 860
        implicitHeight: 620
        minimumSize: Qt.size(620, 440)

        onClosed: Qt.quit()

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // The list of pages, under kirkus's name and version
            ColumnLayout {
                Layout.fillHeight: true
                Layout.preferredWidth: 190
                Layout.maximumWidth: 190
                Layout.margins: 10
                Layout.topMargin: 12
                spacing: 1

                RowLayout {
                    Layout.leftMargin: 6
                    Layout.bottomMargin: 14
                    spacing: 11

                    Image {
                        source: "file:///usr/share/icons/hicolor/scalable/apps/kirkus-logo.svg"
                        sourceSize: Qt.size(36 * Screen.devicePixelRatio, 36 * Screen.devicePixelRatio)
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                    }
                    ColumnLayout {
                        spacing: 0

                        KText {
                            text: "kirkus"
                            font.pointSize: Theme.fontSize + 1
                            font.weight: Font.DemiBold
                        }
                        KText {
                            visible: text !== ""
                            text: computer.now ? computer.now.version : ""
                            color: Theme.textMuted
                            font.pointSize: Theme.smallFontSize
                        }
                    }
                }

                Repeater {
                    model: root.pages

                    SidebarEntry {
                        required property var modelData
                        name: modelData.name
                        icon: modelData.icon
                        selected: root.page === modelData.id
                        onClicked: root.page = modelData.id
                    }
                }

                Item { Layout.fillHeight: true }

                SidebarEntry {
                    name: "Help"
                    icon: "external-link"
                    onClicked: if (computer.now) Quickshell.execDetached(["xdg-open", computer.now.guide])
                }
            }

            // The page, on a panel of its own
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.rightMargin: 8
                Layout.bottomMargin: 8
                Layout.topMargin: 2
                radius: Theme.cardRadius
                color: Theme.page

                StackLayout {
                    anchors.fill: parent
                    currentIndex: root.pages.findIndex(p => p.id === root.page)

                    UpdatesPage {
                        computer: computer
                        question: question
                        popupLayer: dropLayer
                        onShowVersion: v => {
                            root.openVersion = v;
                            root.page = "versions";
                        }
                    }
                    VersionsPage {
                        computer: computer
                        question: question
                        open: root.openVersion
                        onOpened: v => root.openVersion = v
                        onStarted: root.page = "updates"
                    }
                    HistoryPage {
                        computer: computer
                    }
                }
            }
        }

        Question {
            id: question
        }

        DropDownLayer {
            id: dropLayer
        }
    }

    // A page's name in the list, as in Kirkshell Settings
    component SidebarEntry: Item {
        id: entry

        property string name: ""
        property string icon: ""
        property bool selected: false
        signal clicked

        Layout.fillWidth: true
        implicitHeight: 31

        HoverRect {
            anchors.fill: parent
            hovered: entryMouse.containsMouse
            pressed: entryMouse.pressed
            checked: entry.selected
        }
        LineIcon {
            id: entryIcon
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            name: entry.icon
            size: 16
            color: entry.selected ? Theme.accentWords : Theme.mix(Theme.text, Theme.window, 0.25)
        }
        KText {
            anchors.left: entryIcon.right
            anchors.leftMargin: 11
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: entry.name
            font.weight: entry.selected ? Font.Medium : Font.Normal
        }
        MouseArea {
            id: entryMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: entry.clicked()
        }
    }
}
