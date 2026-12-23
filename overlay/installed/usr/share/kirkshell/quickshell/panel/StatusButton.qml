import QtQuick
import Quickshell.Bluetooth
import qs.common
import qs.services

// The status button: network, Bluetooth (while a device is connected),
// sound and the battery in one pill. Click for quick settings; scroll to
// change the volume, middle-click to mute.
Item {
    id: root

    required property var panel
    readonly property bool open: Ui.popup === "quick" && Ui.popupScreen === panel.screen
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var connectedDevices: adapter && adapter.enabled ? Bluetooth.devices.values.filter(d => d.connected) : []
    readonly property int iconSize: panel.thickness >= 40 ? 18 : 16

    implicitWidth: pill.width + 4
    implicitHeight: panel.thickness

    Rectangle {
        id: pill
        anchors.centerIn: parent
        width: icons.implicitWidth + 22
        height: Math.min(root.panel.thickness - 12, 34)
        radius: height / 2
        color: root.open ? Theme.accentSoft
             : mouse.pressed ? Theme.alpha(Theme.text, 0.18)
             : mouse.containsMouse ? Theme.alpha(Theme.text, 0.12) : Theme.alpha(Theme.text, 0.06)
        Behavior on color { ColorAnimation { duration: Theme.shortAnim } }

        Row {
            id: icons
            anchors.centerIn: parent
            spacing: 9

            KIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: Net.available
                name: Net.icon
                line: true
                fallback: "network-wired"
                implicitSize: root.iconSize
            }

            KIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.connectedDevices.length > 0
                name: "network-bluetooth-activated"
                line: true
                fallback: "network-bluetooth"
                implicitSize: root.iconSize
            }

            KIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: Audio.ready
                name: Audio.volumeIcon(Audio.volume, Audio.muted)
                line: true
                implicitSize: root.iconSize
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: Power.hasBattery
                spacing: 4

                KIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: Power.icon
                    line: true
                    fallback: "battery-good"
                    implicitSize: root.iconSize
                }

                KText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Power.percent + "%"
                    font.features: { "tnum": 1 }
                }
            }

            // With none of those (no network, sound or battery known yet)
            KIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: !Net.available && !Audio.ready && !Power.hasBattery
                name: "configure"
                line: true
                fallback: "preferences-system"
                implicitSize: root.iconSize
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: m => {
            if (m.button === Qt.MiddleButton) {
                Audio.toggleMute();
                Osd.showVolume();
            } else {
                root.panel.togglePopup("quick", root);
            }
        }
        onWheel: w => {
            const d = w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x;
            if (d === 0 || !Audio.ready) return;
            Audio.setVolume(Audio.volume + (d > 0 ? 0.05 : -0.05));
            Osd.showVolume();
        }
    }

    Tooltip {
        target: root
        show: mouse.containsMouse && !root.open
        text: "Quick Settings"
        subtext: [
            Net.available ? Net.status : "",
            Audio.ready ? (Audio.muted ? "Sound muted" : "Volume at " + Math.round(Audio.volume * 100) + "%") : "",
            Power.hasBattery ? "Battery at " + Power.percent + "%, " + Power.status.charAt(0).toLowerCase() + Power.status.slice(1) : ""
        ].filter(t => t !== "").join("\n")
    }
}
