import QtQuick
import QtQuick.Effects

// An icon drawn in one color (on the accent color, say): the icon's shape
// filled with `color`, whatever colors the icon theme drew it in
Item {
    id: root

    property string name: ""
    property string fallback: ""
    property int size: 22
    property color color: Theme.text

    implicitWidth: size
    implicitHeight: size

    KIcon {
        id: shape
        anchors.fill: parent
        name: root.name
        fallback: root.fallback
        line: true
        implicitSize: root.size
        visible: false
        layer.enabled: true
    }

    Rectangle {
        id: paint
        anchors.fill: parent
        color: root.color
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        source: paint
        maskEnabled: true
        maskSource: shape
        // (these two keep the icon's soft edges)
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
}
