import QtQuick
import QtQuick.Controls as C
import QtQuick.Dialogs
C.Button {
    id: button
    property string shade: "#ffffff"
    implicitWidth: 72
    Accessible.name: "Choose a colour, now "+shade
    C.ToolTip.text: "Choose a colour"
    C.ToolTip.visible: hovered
    Rectangle { anchors { fill: parent; margins: 7 } radius: 4; color: button.shade }
    onClicked: { picker.selectedColor = shade; picker.open() }
    ColorDialog { id: picker; onAccepted: button.shade = selectedColor.toString() }
}
