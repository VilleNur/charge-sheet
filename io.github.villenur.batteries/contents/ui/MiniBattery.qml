import QtQuick
import org.kde.kirigami as Kirigami

// A small horizontal battery drawn in the theme's colours.
Item {
    id: battery
    property int percent: -1
    property bool charging: false
    property bool showBolt: true
    property color fillColor: Kirigami.Theme.textColor
    property color outlineColor: Kirigami.Theme.textColor

    implicitWidth: Math.round(Kirigami.Units.iconSizes.small * 1.4)
    implicitHeight: Math.round(Kirigami.Units.iconSizes.small * 0.7)

    Rectangle {
        id: body
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: nub.left }
        color: "transparent"
        border.color: battery.outlineColor
        border.width: 1.5
        radius: 2.5

        Rectangle {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 2.5 }
            width: battery.percent < 0 ? 0 : Math.max(1.5, (body.width - 5) * battery.percent / 100)
            radius: 1
            color: battery.fillColor
            Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration } }
        }
    }
    Rectangle {
        id: nub
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 2
        height: parent.height * 0.45
        radius: 1
        color: battery.outlineColor
    }
    Mark {
        visible: battery.charging && battery.showBolt
        anchors.centerIn: body
        width: body.height + 4
        height: width
    }
}
