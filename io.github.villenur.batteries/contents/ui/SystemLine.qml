import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import QtQuick.Controls as QQC2
import org.kde.kirigami as K
import org.kde.plasma.components as C
import "logic.js" as Logic
// System info on one line at the bottom of the pop-up. Off by default, and read only while it can be seen.
ColumnLayout {
    id: line
    required property var host
    readonly property var cfg: host.cfg
    readonly property bool wanted: !!cfg.showSystem && Logic.systemChosen(cfg)
    readonly property bool seen: visible && (Window.window?.visible ?? false) // visible is false too when the tray shows another widget
    property var values: loader.item?.values ?? null
    readonly property var parts: values ? Logic.systemParts(values, cfg) : []
    property url reader: "Sensors.qml"
    property bool late: false
    onSeenChanged: late = false
    visible: wanted
    spacing: K.Units.smallSpacing

    Loader {
        id: loader
        visible: false
        active: line.seen
        source: line.reader
        onLoaded: item.cfg = Qt.binding(() => line.cfg)
    }
    Timer { interval: 4000; running: line.seen; onTriggered: line.late = true }

    K.Separator { Layout.fillWidth: true }
    T.AbstractButton {
        id: button
        Layout.fillWidth: true
        implicitHeight: words.implicitHeight + 2 * padding
        padding: K.Units.smallSpacing
        hoverEnabled: true
        Accessible.name: "System info: " + (line.parts.join(", ") || waiting.text)
        QQC2.ToolTip.text: "Open System Monitor"
        QQC2.ToolTip.delay: K.Units.toolTipDelay
        QQC2.ToolTip.visible: hovered
        onClicked: line.host.openMonitor()
        background: Rectangle {
            radius: K.Units.cornerRadius
            color: Qt.alpha(K.Theme.highlightColor, button.pressed ? 0.35 : button.hovered || button.visualFocus ? 0.18 : 0)
        }
        // Goes on to a second line between two values, never inside one.
        contentItem: Flow {
            id: words
            spacing: K.Units.largeSpacing
            C.Label {
                id: waiting
                visible: !line.parts.length
                text: line.late ? "No system info available" : "Reading system info…"
                font: K.Theme.smallFont
                opacity: 0.78
            }
            Repeater {
                model: line.parts
                delegate: C.Label {
                    required property string modelData
                    text: modelData
                    textFormat: Text.PlainText
                    font: K.Theme.smallFont
                    opacity: 0.78
                }
            }
        }
    }
}
