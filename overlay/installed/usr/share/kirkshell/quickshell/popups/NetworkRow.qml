import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import qs.common
import qs.services

// A Wi-Fi network in a list (the network pop-up and Kirkshell Settings >
// Network): click it for its Connect or Disconnect button, and the
// password when one is needed.
Item {
    id: row

    property var network: null
    // its details (connect button, password) are shown
    property bool open: false
    signal requestOpen(bool open)
    readonly property bool busy: network && network.stateChanging
    property string error: ""

    implicitHeight: open ? details.y + details.implicitHeight + 10 : 48

    HoverRect {
        anchors.fill: parent
        hovered: rowMouse.containsMouse
        checked: row.network && row.network.connected
    }

    MouseArea {
        id: rowMouse
        width: parent.width
        height: 48
        hoverEnabled: true
        onClicked: {
            row.error = "";
            row.requestOpen(!row.open);
            Qt.callLater(() => {
                if (row.open && password.visible) password.forceFocus();
            });
        }
    }

    RowLayout {
        x: 10
        width: parent.width - 20
        height: 48
        spacing: 10

        KIcon {
            name: Net.signalIcon(row.network ? row.network.signalStrength : 0)
            line: true
            implicitSize: 22
        }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            KText {
                text: row.network ? row.network.name : ""
                Layout.fillWidth: true
            }
            KText {
                text: {
                    const n = row.network;
                    if (!n) return "";
                    if (row.error !== "") return row.error;
                    if (n.connected) return "Connected";
                    if (row.busy) return "Connecting…";
                    if (n.known) return "Saved";
                    return Net.secured(n) ? "Secured" : "Open";
                }
                color: row.error !== "" ? Theme.negative : row.network && row.network.connected ? Theme.text : Theme.textMuted
                font.pointSize: Theme.smallFontSize
                Layout.fillWidth: true
            }
        }
        KIcon {
            visible: row.network && Net.secured(row.network)
            name: "object-locked"
            line: true
            fallback: "lock"
            implicitSize: 16
            opacity: 0.7
        }
    }

    // Connect / disconnect, and the password when one is needed
    ColumnLayout {
        id: details
        visible: row.open
        x: 10
        y: 52
        width: parent.width - 20
        spacing: 8

        KTextField {
            id: password
            visible: row.network && !row.network.connected && Net.needsPassword(row.network)
            Layout.fillWidth: true
            password: true
            placeholder: "Password"
            onAccepted: connectButton.clicked()
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            KButton {
                visible: row.network && row.network.known && !row.network.connected
                text: "Forget"
                onClicked: { row.network.forget(); row.requestOpen(false); }
            }
            Item { Layout.fillWidth: true }
            KButton {
                id: connectButton
                primary: !(row.network && row.network.connected)
                enabled: !row.busy
                text: row.network && row.network.connected ? "Disconnect" : "Connect"
                onClicked: {
                    const n = row.network;
                    if (!n) return;
                    row.error = "";
                    if (n.connected) {
                        n.disconnect();
                    } else if (password.visible) {
                        if (password.text === "") { password.forceFocus(); return; }
                        n.connectWithPsk(password.text);
                    } else {
                        n.connect();
                    }
                }
            }
        }
    }

    Connections {
        target: row.network
        function onConnectionFailed(reason) {
            row.error = reason === ConnectionFailReason.NoSecrets ? "Wrong password" : "Could not connect";
            row.requestOpen(true);
        }
        function onConnectedChanged() {
            if (row.network.connected && row.open) row.requestOpen(false);
        }
    }
}
