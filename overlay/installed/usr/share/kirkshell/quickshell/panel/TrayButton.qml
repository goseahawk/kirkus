import QtQuick
import qs.common

// A button in the tray (Kirkshell's own: hidden icons, media, keyboard
// layout, clipboard)
Item {
    id: root

    required property var panel
    property string icon: ""
    property string fallbackIcon: ""
    property string source: ""
    // Words shown instead of an icon (the keyboard layout)
    property string label: ""
    property string tooltip: ""
    property string subtext: ""
    // The pop-up this icon opens, if any
    property string popupName: ""
    // A small number shown on the icon (for example unread notifications)
    property int badge: 0
    property bool dimmed: false
    readonly property bool open: popupName !== "" && Ui.popup === popupName && Ui.popupScreen === panel.screen
    readonly property bool hovered: mouse.containsMouse

    signal clicked(var mouse)
    signal wheel(int delta)

    implicitWidth: Math.max(panel.iconSize, label.visible ? label.implicitWidth : 0) + 12
    implicitHeight: panel.thickness

    function togglePopup() {
        if (popupName !== "") panel.togglePopup(popupName, root);
    }

    HoverRect {
        anchors.fill: parent
        anchors.topMargin: 7
        anchors.bottomMargin: 7
        hovered: root.hovered
        pressed: mouse.pressed
        checked: root.open
    }

    KIcon {
        id: image
        visible: root.label === ""
        anchors.centerIn: parent
        name: root.source !== "" ? root.source : root.icon
        line: root.source === ""
        fallback: root.fallbackIcon
        implicitSize: root.panel.iconSize
        opacity: root.dimmed ? 0.55 : 1
    }

    KText {
        id: label
        visible: root.label !== ""
        anchors.centerIn: parent
        text: root.label
        font.weight: Font.DemiBold
        opacity: root.dimmed ? 0.55 : 1
    }

    Rectangle {
        visible: root.badge > 0
        anchors.right: image.right
        anchors.bottom: image.bottom
        anchors.rightMargin: -5
        anchors.bottomMargin: -3
        height: 15
        width: Math.max(15, count.implicitWidth + 6)
        radius: 7.5
        color: Theme.accent

        Text {
            id: count
            anchors.centerIn: parent
            text: root.badge > 99 ? "99+" : String(root.badge)
            color: Theme.accentText
            font.family: Theme.fontFamily
            font.pixelSize: 10
            font.weight: Font.Bold
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: m => {
            if (m.button === Qt.LeftButton && root.popupName !== "") root.togglePopup();
            root.clicked(m);
        }
        onWheel: w => {
            const d = w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x;
            if (d !== 0) root.wheel(d);
        }
    }

    Tooltip {
        target: root
        show: root.hovered && !root.open
        text: root.tooltip
        subtext: root.subtext
    }
}
