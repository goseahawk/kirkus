import QtQuick
import QtQuick.Shapes

// One of Kirkshell's own line icons, in any color and size. For the lock and
// log out screens, which are dark in light mode too: the icon theme's icons
// would be dark on dark there.
Item {
    id: root

    // (drawn in a square of 24 by 24)
    readonly property var paths: ({
        "sleep": "M 20 14.5 A 8 8 0 0 1 9.5 4 A 8 8 0 1 0 20 14.5 Z",
        "restart": "M 20 12 A 8 8 0 1 1 17.7 6.3 M 20 4 V 9 H 15",
        "shutdown": "M 12 3 V 11 M 6.6 6.6 A 8 8 0 1 0 17.4 6.6",
        "logout": "M 15 4 H 18 A 2 2 0 0 1 20 6 V 18 A 2 2 0 0 1 18 20 H 15 M 10 17 L 5 12 L 10 7 M 5 12 H 16",
        "arrow": "M 5 12 H 19 M 13 6 L 19 12 L 13 18"
    })

    property string name: ""
    property int size: 24
    property color color: Theme.bone
    // How thick its lines are, in that square
    property real thickness: 1.9

    implicitWidth: size
    implicitHeight: size

    // (a Shape takes its own size from what is drawn, so it can't be the
    // icon itself: the icon would be off center)
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.color
            strokeWidth: root.thickness * root.size / 24
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            scale: Qt.size(root.size / 24, root.size / 24)
            PathSvg { path: root.paths[root.name] || "" }
        }
    }
}
