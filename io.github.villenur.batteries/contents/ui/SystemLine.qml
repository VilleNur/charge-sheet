import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as K
import org.kde.plasma.components as C
import "logic.js" as Logic
// Part of the pop-up: system info on one line, and the details after a click on it.
// They open inside the pop-up or in a drawer. Off by default, and read only while it can be seen.
ColumnLayout {
    id: line
    required property var host
    readonly property var cfg: host.cfg
    property bool open: false
    property Component corner: null // the pop-up's buttons, when this line is its top row
    // On the desktop there is no pop-up that a drawer could be beside.
    readonly property int place: host.popup ? cfg.sysPlace ?? 0 : 0 // 0 inside, 1 above, 2 beside
    // The drawer beside the pop-up is as wide as it, and goes to the right if there is no room on the left.
    readonly property bool onRight: place>0 && host.popup.x - host.popup.width - K.Units.smallSpacing < Screen.virtualX
    readonly property bool inside: open && place===0
    // Details inside go to the side where the pop-up grows. So the line stays under the mouse, for a second click.
    readonly property bool upwards: place===0 && !!host.growsUp
    readonly property bool wanted: !!cfg.showSystem
    readonly property bool seen: visible && (Window.window?.visible ?? false) // visible is false too when the tray shows another widget
    property var values: loader.item?.values ?? null
    readonly property var partsNow: values ? Logic.systemParts(values, cfg) : []
    readonly property var rowsNow: open ? Logic.systemRows(values ?? {}, cfg) : []
    // Values come one by one. The last ones stay until as many new ones are there, or the pop-up would jump each time.
    property var oldParts: []
    property var lastRows: ({})
    property var gone: []
    onPartsNowChanged: if (partsNow.length >= oldParts.length || settled) oldParts = partsNow
    onRowsNowChanged: {
        const come = rowsNow.filter(r => r[1])
        if (!come.length) return
        lastRows = Logic.rowTexts(come, lastRows)
        if (come.some(r => gone.includes(r[0]))) gone = gone.filter(name => !come.some(r => r[0] === name))
    }
    property bool settled: false
    // Other values chosen in the settings: nothing of the old line stays.
    readonly property string chosen: [cfg.sysLine, cfg.sysCpu, cfg.sysMemory, cfg.sysGpu].join()
    onChosenChanged: { settled = false; Qt.callLater(() => { oldParts = partsNow; gone = []; lastRows = Logic.rowTexts(rowsNow) }) }
    onSettledChanged: if (settled) { oldParts = partsNow; if (open) gone = rowsNow.filter(r => !r[1]).map(r => r[0]) }
    readonly property var parts: Logic.systemChosen(cfg) ? oldParts : []
    readonly property var rows: Logic.steadyRows(rowsNow, lastRows, gone)
    readonly property bool empty: open ? !rowsNow.some(r => r[1]) : Logic.systemChosen(cfg) && !partsNow.length
    property url reader: "Sensors.qml"
    property bool late: false
    onSeenChanged: late = settled = false
    onOpenChanged: late = settled = false
    spacing: K.Units.smallSpacing

    Loader {
        id: loader
        visible: false
        active: line.seen && (line.open || Logic.systemChosen(line.cfg))
        source: line.reader
        onLoaded: { item.cfg = Qt.binding(() => line.cfg); item.all = Qt.binding(() => line.open) }
    }
    Timer { interval: 3000; running: line.seen && !line.settled; onTriggered: line.settled = true }
    Timer { interval: 4000; running: line.seen && line.empty && !line.late; onTriggered: line.late = true }

    component Small: C.Label {
        textFormat: Text.PlainText
        font: K.Theme.smallFont
        opacity: 0.78
    }

    component Inside: Loader {
        Layout.fillWidth: true
        Layout.leftMargin: K.Units.smallSpacing
        Layout.rightMargin: K.Units.smallSpacing
        visible: active
        sourceComponent: SystemDetails { info: line }
    }
    Inside { active: line.inside && line.upwards }
    RowLayout {
        spacing: K.Units.smallSpacing
        Layout.fillWidth: true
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
                // The arrow is on the side where the details open.
                layoutDirection: line.place===2 && !line.onRight ? Qt.RightToLeft : Qt.LeftToRight
                // Goes on to a second line between two values, never inside one.
                Flow {
                    Layout.fillWidth: true
                    spacing: K.Units.largeSpacing
                    Small {
                        visible: !line.parts.length
                        text: !line.empty ? "System info" : line.late ? "No system info available" : "Reading system info…"
                    }
                    Repeater {
                        model: line.parts
                        delegate: Small { required property string modelData; text: modelData }
                    }
                }
                K.Icon {
                    // Points to where the details open, and back.
                    source: "arrow-"+(line.place===2 ? line.onRight ? ["right","left"] : ["left","right"] : line.place===1 || line.upwards ? ["up","down"] : ["down","up"])[line.open ? 1 : 0]+"-symbolic"
                    Layout.preferredWidth: K.Units.iconSizes.small
                    Layout.preferredHeight: Layout.preferredWidth
                }
            }
        }
        Loader { active: !!line.corner; visible: active; sourceComponent: line.corner }
    }
    Inside { active: line.inside && !line.upwards }
    // The drawer is a window of its own. It goes away with the pop-up, and comes back with it.
    Loader {
        id: drawer
        visible: false
        active: line.open && line.place>0 && line.seen
        source: "SystemDrawer.qml"
        onLoaded: { item.info = line; item.visible = true }
    }
}
