import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
// A row in a list on a settings page: a tick, a name, and arrows that move it. More can be put at its end.
RowLayout {
    id: row
    property string name
    property bool shown: true
    property bool fixed: false // always shown
    property bool first: false
    property bool last: false
    signal ticked(bool on)
    signal moved(int step)
    C.CheckBox {
        id: tick
        enabled: !row.fixed
        checked: row.shown
        // The click has cut the binding: take it up again, as Defaults can change it too.
        onToggled: { const on = checked; checked = Qt.binding(() => row.shown); row.ticked(on) }
        Accessible.name: "Show "+row.name
    }
    C.Label { Layout.fillWidth: true; text: row.name; elide: Text.ElideRight; opacity: row.shown ? 1 : 0.6 }
    component Arrow: C.ToolButton {
        property int step
        visible: !row.first || !row.last // nowhere to move
        icon.name: step < 0 ? "arrow-up" : "arrow-down"
        onClicked: row.moved(step)
        Accessible.name: "Move "+row.name+(step < 0 ? " up" : " down")
        C.ToolTip.text: step < 0 ? "Move up" : "Move down"
        C.ToolTip.visible: hovered
    }
    Arrow { step: -1; enabled: !row.first }
    Arrow { step: 1; enabled: !row.last }
}
