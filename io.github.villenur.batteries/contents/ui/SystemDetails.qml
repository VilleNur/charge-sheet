import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.plasma.components as C
// The rows of system info when it is open, inside the pop-up or in the drawer.
ColumnLayout {
    id: details
    required property var info // SystemLine.qml
    spacing: K.Units.smallSpacing
    component Small: C.Label {
        textFormat: Text.PlainText
        font: K.Theme.smallFont
        opacity: 0.78
    }
    Small { visible: !details.info.rows.length; text: details.info.late ? "No system info available" : "Reading system info…" }
    Repeater {
        // Only the number of rows, so that the rows stay while their values change.
        model: details.info.rows.length
        delegate: RowLayout {
            id: row
            required property int index
            readonly property var what: details.info.rows[index] ?? ["", ""]
            Layout.fillWidth: true
            Small { text: row.what[0] }
            Small { Layout.fillWidth: true; text: row.what[1]; opacity: 1; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; font.features: ({"tnum":1}) }
        }
    }
    C.ToolButton {
        visible: !!details.info.cfg.sysMonitor
        Layout.alignment: Qt.AlignRight
        text: "Open System Monitor"
        icon.name: "utilities-system-monitor-symbolic"
        onClicked: details.info.host.openMonitor()
    }
}
