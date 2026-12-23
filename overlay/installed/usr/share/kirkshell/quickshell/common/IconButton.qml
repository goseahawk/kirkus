import QtQuick

// A flat button with an icon (and an optional label under or next to it)
Item {
    id: root

    property string icon: ""
    property string fallbackIcon: ""
    property string text: ""
    property string tooltip: ""
    property int iconSize: 22
    property bool checked: false
    property bool flat: true
    property bool labelBeside: true
    readonly property bool hovered: mouse.containsMouse
    readonly property bool pressed: mouse.pressed

    signal clicked(var mouse)
    signal pressAndHold

    implicitWidth: row.implicitWidth + 12
    implicitHeight: Math.max(iconSize, label.implicitHeight) + 12

    HoverRect {
        anchors.fill: parent
        hovered: root.hovered
        pressed: root.pressed
        checked: root.checked
        idleColor: root.flat ? "transparent" : Theme.alpha(Theme.text, 0.07)
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        KIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            line: true
            fallback: root.fallbackIcon
            implicitSize: root.iconSize
            visible: root.icon !== ""
        }

        KText {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            visible: root.text !== ""
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => root.clicked(m)
        onPressAndHold: root.pressAndHold()
    }
}
