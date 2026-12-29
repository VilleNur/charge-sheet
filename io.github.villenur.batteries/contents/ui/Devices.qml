import QtQuick
import org.kde.plasma.plasma5support as P5
QtObject {
    id: store
    property var options: ({preview:true})
    property var all: []
    readonly property var devices: all.filter(d => !d.hide)
    property string error: ""
    property double updated: 0
    property bool ask: false // the user pressed refresh: also ask devices that are asked rarely
    function refresh(byUser) { if (byUser) ask = true; delay.restart() }
    onOptionsChanged: { refresh(); schedule() }
    Component.onCompleted: { refresh(); schedule() }
    // The next reading, at a whole multiple of the interval on the clock: the widgets on
    // both panels then ask at the same moment and with the same command, and Plasma runs
    // that once for both. A timer can be a little early, so a very short wait is skipped.
    function schedule() {
        poll.stop()
        if (options.preview) return
        const every = 1000 * Math.max(10,options.interval || 120)
        const left = every - Date.now() % every
        poll.interval = left < 2000 ? left+every : left
        poll.start()
    }
    property Timer delay: Timer {
        interval: 180
        onTriggered: {
            if (reader.connectedSources.length) { restart(); return }
            const file = decodeURIComponent(Qt.resolvedUrl("../code/read.py").toString().replace(/^file:\/\//, ""))
            const args = encodeURIComponent(JSON.stringify(store.ask ? Object.assign({ask:true},store.options) : store.options)).replace(/'/g,"%27")
            reader.connectSource("exec python3 -I -S '" + file.replace(/'/g, "'\\''") + "' '" + args + "'")
            store.ask = false
        }
    }
    property Timer poll: Timer { onTriggered: { store.refresh(); store.schedule() } }
    property P5.DataSource reader: P5.DataSource {
        engine: "executable"
        onNewData: (source,data) => {
            disconnectSource(source)
            try {
                const list = JSON.parse(data.stdout)
                if (!Array.isArray(list)) throw Error("No battery list")
                // The time of the last reading is only shown for devices that are off.
                const same = l => JSON.stringify(l.map(d => d.online ? Object.assign({},d,{last:0}) : d))
                if (same(list) !== same(store.all)) store.all = list
                store.updated = Date.now()
                store.error = ""
            } catch (e) {
                store.error = "Unable to refresh battery readings"
                console.warn("battery-widget:",e,data.stderr)
            }
        }
    }
}
