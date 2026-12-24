import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common

// Kirkshell Settings: everything there is to set, from the screens to the
// people who use the computer. One page each (Ui.settingsPages), listed in
// groups in the sidebar, with "Find a setting" over them.
FloatingWindow {
    id: win

    title: "Kirkshell Settings"
    color: Theme.window
    implicitWidth: 1000
    implicitHeight: 780
    minimumSize: Qt.size(760, 560)

    // The pages, in the order of the StackLayout below (the sidebar shows
    // them in the groups of Ui.settingsPages)
    readonly property var stackOrder: ["displays", "sound", "network", "bluetooth", "printers", "power",
        "notifications", "appearance", "touchpad", "mouse", "keyboard", "desktop", "windows",
        "apps", "startup", "users", "region", "datetime", "about"]
    readonly property int current: Math.max(0, stackOrder.indexOf(Ui.settingsPage))
    readonly property string currentId: stackOrder[current]

    // The sidebar: the pages found by "Find a setting", with a gap where a
    // new group starts
    property string find: ""
    readonly property var entries: {
        const found = Ui.findSettings(find);
        return found.map((p, i) => ({ page: p, gap: i > 0 && found[i - 1].group !== p.group }));
    }

    // (a list left open belongs to the page before)
    onCurrentChanged: {
        dropLayer.close();
        sidebar.positionViewAtIndex(entries.findIndex(e => e.page.id === currentId), ListView.Contain);
    }

    onClosed: {
        displaysPage.closing();
        Ui.settingsOpen = false;
    }

    Item {
        anchors.fill: parent

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // The list of pages, with a search over it
            ColumnLayout {
                Layout.fillHeight: true
                Layout.preferredWidth: 220
                Layout.maximumWidth: 220
                Layout.margins: 10
                Layout.topMargin: 8
                spacing: 10

                KTextField {
                    id: finder
                    Layout.fillWidth: true
                    implicitHeight: 34
                    icon: "search"
                    placeholder: "Find a setting"
                    onTextChanged: win.find = text
                    onKeyPressed: event => {
                        if (event.key === Qt.Key_Escape && finder.text !== "") {
                            finder.text = "";
                            event.accepted = true;
                        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && finder.text !== "" && win.entries.length > 0) {
                            Ui.settingsPage = win.entries[0].page.id;
                            event.accepted = true;
                        }
                    }
                }

                ListView {
                    id: sidebar
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.entries

                    delegate: Item {
                        id: entry

                        required property var modelData
                        readonly property var target: modelData.page
                        readonly property bool selected: win.currentId === target.id
                        readonly property int gap: modelData.gap ? 12 : 0

                        width: ListView.view.width
                        implicitHeight: gap + 32

                        Item {
                            id: line
                            y: entry.gap
                            width: parent.width
                            height: 31

                            HoverRect {
                                anchors.fill: parent
                                hovered: entryMouse.containsMouse
                                pressed: entryMouse.pressed
                                checked: entry.selected
                            }

                            // a line icon, in the accent color for the page shown
                            KIcon {
                                id: entryIcon
                                visible: !entry.selected
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                name: entry.target.icon
                                line: true
                                fallback: "configure"
                                implicitSize: 16
                                opacity: 0.75
                            }
                            Loader {
                                active: entry.selected
                                anchors.fill: entryIcon
                                sourceComponent: TintIcon {
                                    name: entry.target.icon
                                    fallback: "configure"
                                    size: 16
                                    color: Theme.accentWords
                                }
                            }

                            KText {
                                anchors.left: entryIcon.right
                                anchors.leftMargin: 11
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                text: entry.target.name
                                font.weight: entry.selected ? Font.Medium : Font.Normal
                            }

                            MouseArea {
                                id: entryMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Ui.settingsPage = entry.target.id
                            }
                        }
                    }

                    KText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 16
                        visible: win.entries.length === 0
                        text: "Nothing found"
                        color: Theme.textMuted
                    }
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
                    currentIndex: win.current

                    DisplaysPage {
                        id: displaysPage
                        popupLayer: dropLayer
                    }
                    SoundPage {
                        popupLayer: dropLayer
                    }
                    NetworkPage {
                        popupLayer: dropLayer
                    }
                    BluetoothPage {
                        popupLayer: dropLayer
                    }
                    PrintersPage {
                        popupLayer: dropLayer
                    }
                    PowerPage {
                        popupLayer: dropLayer
                    }
                    NotificationsPage {
                        popupLayer: dropLayer
                    }
                    AppearancePage {
                        popupLayer: dropLayer
                    }
                    PointerPage {
                        kind: "touchpad"
                        popupLayer: dropLayer
                    }
                    PointerPage {
                        kind: "mouse"
                        popupLayer: dropLayer
                    }
                    KeyboardPage {
                        popupLayer: dropLayer
                    }
                    DesktopPage {
                        popupLayer: dropLayer
                    }
                    WindowsPage {
                        popupLayer: dropLayer
                    }
                    DefaultAppsPage {
                        popupLayer: dropLayer
                    }
                    StartupPage {
                        popupLayer: dropLayer
                    }
                    UsersPage {
                        popupLayer: dropLayer
                    }
                    RegionPage {
                        popupLayer: dropLayer
                    }
                    DateTimePage {
                        popupLayer: dropLayer
                    }
                    AboutPage {
                        popupLayer: dropLayer
                    }
                }
            }
        }

        // After Apply on the Displays page: keep the new settings? (on any page)
        Rectangle {
            anchors.fill: parent
            visible: displaysPage.confirming
            color: Theme.alpha(Theme.window, 0.6)

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onWheel: w => w.accepted = true
            }

            Frame {
                anchors.centerIn: parent
                width: 420
                height: confirmCol.implicitHeight + 40

                ColumnLayout {
                    id: confirmCol
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    KText {
                        Layout.fillWidth: true
                        text: "Keep these display settings?"
                        font.pointSize: Theme.fontSize + 2
                        font.weight: Font.DemiBold
                    }

                    KText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                        text: `The previous settings come back in ${displaysPage.countdown} second${displaysPage.countdown === 1 ? "" : "s"}.`
                        color: Theme.textMuted
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 8

                        Item { Layout.fillWidth: true }

                        KButton {
                            text: "Revert"
                            onClicked: displaysPage.revert()
                        }

                        KButton {
                            text: "Keep"
                            primary: true
                            onClicked: displaysPage.keep()
                        }
                    }
                }
            }
        }

        DropDownLayer {
            id: dropLayer
        }
    }
}
