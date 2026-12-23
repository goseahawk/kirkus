import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common
import qs.services

// One monitor's lock screen: a big, light clock over the wallpaper, blurred,
// and your picture (or the Kirkus bird) and name over a round password box.
// Light words on a dark picture, in light mode too.
WlSessionLockSurface {
    id: root

    required property var lock

    readonly property color dimmed: "#d9d4cb"
    readonly property color errorColor: "#ff8a80"
    readonly property int clockSize: Math.max(96, Math.min(200, Math.round(height * 0.15)))
    // (big clocks leave AM and PM out)
    readonly property string clockFormat: Settings.timeFormat(false).replace(/[\s\u00a0\u202f]*a(p\b|\b)[\s\u00a0\u202f]*/i, "")

    color: Theme.ink

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Fade in
    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 250 } }

        Backdrop {
            anchors.fill: parent
            screenName: root.screen ? root.screen.name : ""
        }

        // Typing anywhere goes to the password box
        MouseArea {
            anchors.fill: parent
            onClicked: input.forceActiveFocus()
        }

        // The time and date
        Column {
            id: top
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.145)
            spacing: 4

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                height: root.clockSize
                verticalAlignment: Text.AlignVCenter
                text: Qt.formatTime(clock.date, root.clockFormat)
                color: Theme.bone
                font.family: Theme.brandFont
                font.pixelSize: root.clockSize
                font.weight: Font.Light
                // (the font's shapes for big sizes)
                font.variableAxes: ({ "opsz": 40, "wght": 300 })
                font.letterSpacing: -root.clockSize * 0.022
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Settings.dateText(clock.date, "dddd, MMMM d")
                color: root.dimmed
                font.family: Theme.brandFont
                font.pixelSize: Math.min(34, Math.round(root.clockSize * 0.19))
            }
        }

        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(top.y + top.height + 32, Math.round(parent.height * 0.52))
            spacing: 14

            // Your picture, or the bird
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 96
                implicitHeight: 96
                radius: 48
                color: Theme.alpha(Theme.bone, 0.1)
                border.width: 1
                border.color: Theme.alpha(Theme.bone, 0.12)

                BirdIcon {
                    anchors.centerIn: parent
                    visible: picture.status !== Image.Ready
                    body: Theme.bone
                    fallback: "user-identity"
                    implicitSize: 64
                }
                ClippingRectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: width / 2
                    color: "transparent"
                    visible: picture.status === Image.Ready

                    Image {
                        id: picture
                        anchors.fill: parent
                        source: User.avatarUrl
                        sourceSize: Qt.size(256, 256)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 480
                text: User.name
                color: Theme.bone
                font.family: Theme.fontFamily
                font.pixelSize: 24
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            // Password box with the round arrow button
            Rectangle {
                id: pill
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 6
                implicitWidth: 360
                implicitHeight: 52
                radius: 26
                color: Theme.alpha(Theme.bone, 0.1)
                border.width: 1
                border.color: root.lock.error !== "" ? root.errorColor : Theme.alpha(Theme.bone, input.activeFocus ? 0.26 : 0.14)
                Behavior on border.color { ColorAnimation { duration: 150 } }

                transform: Translate { id: shake }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: shake; property: "x"; to: -10; duration: 50 }
                    NumberAnimation { target: shake; property: "x"; to: 10; duration: 70 }
                    NumberAnimation { target: shake; property: "x"; to: -6; duration: 60 }
                    NumberAnimation { target: shake; property: "x"; to: 4; duration: 50 }
                    NumberAnimation { target: shake; property: "x"; to: 0; duration: 40 }
                }

                Connections {
                    target: root.lock
                    function onShakesChanged() { shakeAnim.restart(); }
                }

                TextInput {
                    id: input
                    anchors.left: parent.left
                    anchors.right: go.left
                    anchors.leftMargin: 22
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    focus: true
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    color: Theme.bone
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    clip: true
                    enabled: !root.lock.busy
                    text: root.lock.password
                    onTextChanged: if (text !== root.lock.password) root.lock.password = text
                    onAccepted: root.lock.submit()
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_CapsLock) capsLater.restart();
                        if (event.key === Qt.Key_Escape) root.lock.password = "";
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: input.text === ""
                        text: "Password"
                        color: Theme.alpha(Theme.bone, 0.72)
                        font: input.font
                    }
                }

                Timer {
                    id: capsLater
                    interval: 80
                    onTriggered: root.lock.checkCapsLock()
                }

                Rectangle {
                    id: go
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 40
                    radius: 20
                    color: goMouse.pressed ? Qt.darker(Theme.accent, 1.15) : goMouse.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent
                    opacity: root.lock.busy ? 0.6 : 1

                    LineIcon {
                        anchors.centerIn: parent
                        name: "arrow"
                        size: 20
                        thickness: 2.4
                        color: Theme.accentText
                    }

                    MouseArea {
                        id: goMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.lock.submit()
                    }
                }
            }

            // Messages under the box
            Message {
                Layout.alignment: Qt.AlignHCenter
                opacity: text !== "" ? 1 : 0
                text: root.lock.error !== "" ? root.lock.error
                    : root.lock.capsLock ? "Caps Lock is on" : ""
                textColor: root.lock.error !== "" ? root.errorColor : root.dimmed
            }
        }

        // The keyboard layout (click for the next one) and the battery
        Row {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 40
            spacing: 10

            Pill {
                visible: Keyboard.activeLayouts.length > 1
                width: layoutName.implicitWidth + 28

                Words {
                    id: layoutName
                    anchors.centerIn: parent
                    text: Keyboard.activeLabel
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Keyboard.next()
                }
            }
            Pill {
                visible: Power.hasBattery
                width: battery.implicitWidth + 28

                Row {
                    id: battery
                    anchors.centerIn: parent
                    spacing: 8

                    // (drawn here: the icon theme's is dark in light mode)
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 25
                        height: 12

                        Rectangle {
                            width: 22
                            height: 12
                            radius: 3.5
                            color: "transparent"
                            border.width: 1.4
                            border.color: root.dimmed

                            Rectangle {
                                x: 3
                                y: 3
                                width: Math.max(2, 16 * Power.percent / 100)
                                height: 6
                                radius: 1.5
                                color: Power.low ? root.errorColor : root.dimmed
                            }
                        }
                        Rectangle {
                            x: 23
                            y: 4
                            width: 2
                            height: 4
                            radius: 1
                            color: root.dimmed
                        }
                    }
                    Words {
                        text: Power.percent + "%" + (Power.charging ? ", charging" : "")
                    }
                }
            }
        }

        // Sleep, restart and shut down. The last two would close everything
        // without saving, so they ask for a second click.
        Row {
            id: powerButtons
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 40
            spacing: 12

            property string asked: ""

            Timer {
                id: askedTimer
                interval: 4000
                onTriggered: powerButtons.asked = ""
            }

            Repeater {
                model: [
                    { icon: "sleep", text: "Sleep", cmd: ["systemctl", "suspend"] },
                    { icon: "restart", text: "Restart", again: "Click again to restart", cmd: ["systemctl", "reboot"] },
                    { icon: "shutdown", text: "Shut Down", again: "Click again to shut down", cmd: ["systemctl", "poweroff"] }
                ]

                Rectangle {
                    id: button
                    required property var modelData
                    readonly property bool asked: powerButtons.asked === modelData.icon
                    width: 52
                    height: 52
                    radius: 26
                    color: asked ? Theme.accent : Theme.alpha(Theme.bone, buttonMouse.pressed ? 0.24 : buttonMouse.containsMouse ? 0.17 : 0.1)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    LineIcon {
                        anchors.centerIn: parent
                        name: button.modelData.icon
                        size: 22
                        color: button.asked ? Theme.accentText : Theme.bone
                    }
                    MouseArea {
                        id: buttonMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (button.modelData.again && !button.asked) {
                                powerButtons.asked = button.modelData.icon;
                                askedTimer.restart();
                                return;
                            }
                            powerButtons.asked = "";
                            Quickshell.execDetached(button.modelData.cmd);
                        }
                    }
                    // (its right end stays on the screen)
                    Message {
                        anchors.bottom: parent.top
                        anchors.bottomMargin: 10
                        x: Math.min((parent.width - width) / 2, powerButtons.width - button.x - width)
                        visible: button.asked || (buttonMouse.containsMouse && powerButtons.asked === "")
                        text: button.asked ? button.modelData.again : button.modelData.text
                    }
                }
            }
        }
    }

    component Words: Text {
        color: "#d9d4cb"
        font.family: Theme.fontFamily
        font.pixelSize: 16
        font.weight: Font.Medium
    }

    component Pill: Rectangle {
        height: 36
        radius: 18
        color: Theme.alpha(Theme.bone, 0.08)
    }

    // Words on a dark pill, to be read on any picture
    component Message: Rectangle {
        property alias text: words.text
        property alias textColor: words.color
        implicitWidth: words.implicitWidth + 28
        implicitHeight: 32
        radius: 16
        color: Theme.alpha(Theme.ink, 0.6)

        Text {
            id: words
            anchors.centerIn: parent
            color: Theme.bone
            font.family: Theme.fontFamily
            font.pixelSize: 15
        }
    }
}
