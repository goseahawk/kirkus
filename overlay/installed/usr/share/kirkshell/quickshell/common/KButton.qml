import QtQuick

// A push button: a soft filled shape, in the accent color for the main one.
// Switched off, its words turn gray (not faded, they can still be read).
Item {
    id: root

    property string text: ""
    property string icon: ""
    property bool primary: false
    readonly property bool hovered: mouse.containsMouse

    signal clicked

    implicitWidth: Math.max(80, row.implicitWidth + 28)
    implicitHeight: Math.max(34, row.implicitHeight + 14)
    activeFocusOnTab: true

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: !root.enabled ? Theme.controlOff
             : root.primary ? (mouse.pressed ? Theme.accentFillPressed : root.hovered ? Theme.accentFillHover : Theme.accentFill)
             : (mouse.pressed ? Theme.controlPressed : root.hovered ? Theme.controlHover : Theme.control)
        border.width: root.activeFocus ? 2 : 0
        border.color: root.primary ? Theme.text : Theme.accent

        Behavior on color { ColorAnimation { duration: Theme.shortAnim } }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7

        KIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            line: true
            implicitSize: 16
            visible: root.icon !== ""
            opacity: root.enabled ? 1 : 0.5
        }

        KText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: !root.enabled ? Theme.textMuted : root.primary ? Theme.accentText : Theme.text
            font.weight: Font.Medium
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }

    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
}
