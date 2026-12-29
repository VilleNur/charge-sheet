import QtQml
import org.kde.plasma.plasma5support as P5
import "logic.js" as Logic
// Has seen.py write down new devices, and entries without a name or a level, whenever the list
// changes. It takes everything the system reports, not one panel's options, so both panels agree.
QtObject {
    id: recorder
    property bool ready: false // the first reading is done
    property var system: []
    property var logitech: []
    readonly property string list: ready ? JSON.stringify(Logic.entries(system, logitech)) : ""
    property string told: ""
    onListChanged: if (list) wait.restart()
    // A device that has just connected gets its name a moment later.
    property Timer wait: Timer { interval: 1000; onTriggered: recorder.tell() }
    function tell() {
        if (list === told) return
        told = list
        const file = decodeURIComponent(Qt.resolvedUrl("../code/seen.py").toString().replace(/^file:\/\//, ""))
        runner.connectSource("exec python3 -I -S '" + file.replace(/'/g, "'\\''") + "' '" + encodeURIComponent(list).replace(/'/g,"%27") + "'")
    }
    property P5.DataSource runner: P5.DataSource {
        engine: "executable"
        onNewData: (source,data) => { disconnectSource(source); if (data["exit code"]) console.warn("battery-widget devices seen:", data.stderr) }
    }
}
