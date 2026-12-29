import QtQml
import org.kde.plasma.plasma5support as P5
// Which programs are using a camera. camera.py answers once that differs from `apps`
// and sleeps until then. Both panels' widgets give the same command, so they share it.
QtObject {
    id: camera
    property var apps: [] // names
    property bool known: false
    property string running: ""
    function watch() {
        const file = decodeURIComponent(Qt.resolvedUrl("../code/camera.py").toString().replace(/^file:\/\//, ""))
        const args = encodeURIComponent(JSON.stringify(known ? apps : null)).replace(/'/g,"%27")
        running = "exec python3 -I -S '" + file.replace(/'/g, "'\\''") + "' '" + args + "'"
        reader.connectSource(running)
    }
    Component.onCompleted: watch()
    property Timer retry: Timer { interval: 60000; onTriggered: camera.watch() }
    property P5.DataSource reader: P5.DataSource {
        engine: "executable"
        onNewData: (source,data) => {
            disconnectSource(source)
            try {
                const list = JSON.parse(data.stdout)
                if (!Array.isArray(list)) throw Error("No list of programs")
                camera.apps = list
                camera.known = true
                Qt.callLater(camera.watch)
            } catch (e) {
                console.warn("battery-widget camera:",e,data.stderr)
                camera.apps = []
                camera.known = false
                camera.retry.start()
            }
        }
    }
}
