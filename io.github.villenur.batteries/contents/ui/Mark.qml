import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as K
// A small lightning bolt (charging) or plug (on the cable), with an edge in the panel's colour
// so that it stands out on another icon. The theme's "flash-symbolic" is a video symbol.
Item {
    id: mark
    property bool plug: false
    property color color: K.Theme.textColor
    property bool edge: true // off when it stands alone
    readonly property string shape: plug ? "M4 0h2v4h4V0h2v4h2v4a5 5 0 0 1-5 5v3H7v-3a5 5 0 0 1-5-5V4h2z" : "M10 0 3 9h4l-1.5 7L13 6.5H8.5z"
    implicitWidth: 13
    implicitHeight: implicitWidth
    Shape {
        width: 16
        height: 16
        scale: mark.width/16
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer // smooth edges
        ShapePath {
            fillColor: mark.color
            strokeColor: mark.edge ? K.Theme.backgroundColor : "transparent"
            strokeWidth: 3
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: mark.shape }
        }
        ShapePath {
            fillColor: mark.color
            strokeColor: "transparent"
            PathSvg { path: mark.shape }
        }
    }
}
