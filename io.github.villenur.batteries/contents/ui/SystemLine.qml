import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as K
import org.kde.plasma.components as C
import "logic.js" as Logic
// System info at the bottom of the pop-up: one line, and the details after a click on it.
// Off by default, and read only while it can be seen.
ColumnLayout {
    id: line
    required property var host
    readonly property var cfg: host.cfg
    property bool open: false
    readonly property bool wanted: !!cfg.showSystem
    readonly property bool seen: visible && (Window.window?.visible ?? false) // visible is false too when the tray shows another widget
    property var values: loader.item?.values ?? null
    readonly property var parts: values ? Logic.systemParts(values, cfg) : []
    readonly property var rows: open && values ? Logic.systemRows(values) : []
    readonly property bool empty: open ? !rows.length : Logic.systemChosen(cfg) && !parts.length
    property url reader: "Sensors.qml"
    property bool late: false
    onSeenChanged: late = false
    onOpenChanged: late = false
    visible: wanted
    spacing: K.Units.smallSpacing

    Loader {
        id: loader
        visible: false
        active: line.seen && (line.open || Logic.systemChosen(line.cfg))
        source: line.reader
        onLoaded: { item.cfg = Qt.binding(() => line.cfg); item.all = Qt.binding(() => line.open) }
    }
    Timer { interval: 4000; running: line.seen && line.empty && !line.late; onTriggered: line.late = true }

    component Small: C.Label {
        textFormat: Text.PlainText
        font: K.Theme.smallFont
        opacity: 0.78
    }

    K.Separator { Layout.fillWidth: true }
    T.AbstractButton {
        id: button
        Layout.fillWidth: true
        implicitHeight: face.implicitHeight + 2 * padding
        padding: K.Units.smallSpacing
        hoverEnabled: true
        Accessible.name: (line.open ? "Hide the system info" : "Show more system info") + (line.parts.length ? ": "+line.parts.join(", ") : "")
        onClicked: line.open = !line.open
        background: Rectangle {
            radius: K.Units.cornerRadius
            color: Qt.alpha(K.Theme.highlightColor, button.pressed ? 0.35 : button.hovered || button.visualFocus ? 0.18 : 0)
        }
        contentItem: RowLayout {
            id: face
            C.Label { visible: line.open; Layout.fillWidth: true; text: "System info"; font.weight: Font.DemiBold }
            // Goes on to a second line between two values, never inside one.
            Flow {
                visible: !line.open
                Layout.fillWidth: true
                spacing: K.Units.largeSpacing
                Small {
                    visible: !line.parts.length
                    text: !line.empty ? "System info" : line.late ? "No system info available" : "Reading system info…"
                }
                Repeater {
                    model: line.open ? [] : line.parts
                    delegate: Small { required property string modelData; text: modelData }
                }
            }
            K.Icon {
                source: line.open ? "arrow-up-symbolic" : "arrow-down-symbolic"
                Layout.preferredWidth: K.Units.iconSizes.small
                Layout.preferredHeight: Layout.preferredWidth
            }
        }
    }
    ColumnLayout {
        visible: line.open
        Layout.fillWidth: true
        Layout.leftMargin: K.Units.smallSpacing
        Layout.rightMargin: K.Units.smallSpacing
        spacing: K.Units.smallSpacing
        Small { visible: line.empty; text: line.late ? "No system info available" : "Reading system info…" }
        Repeater {
            // Only the number of rows, so that the rows stay while their values change.
            model: line.rows.length
            delegate: RowLayout {
                id: row
                required property int index
                readonly property var what: line.rows[index] ?? ["", ""]
                Layout.fillWidth: true
                Small { text: row.what[0] }
                Small { Layout.fillWidth: true; text: row.what[1]; opacity: 1; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; font.features: ({"tnum":1}) }
            }
        }
        C.ToolButton {
            visible: !!line.cfg.sysMonitor
            Layout.alignment: Qt.AlignRight
            text: "Open System Monitor"
            icon.name: "utilities-system-monitor-symbolic"
            onClicked: line.host.openMonitor()
        }
    }
}
