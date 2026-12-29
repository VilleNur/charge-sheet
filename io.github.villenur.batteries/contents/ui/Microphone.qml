import QtQml
import org.kde.plasma.private.volume as Volume
// Which programs are recording from a microphone. Plasma's volume module reports every
// change, so nothing is polled. It is loaded separately: the module isn't a public one,
// and the batteries must still show if an update changes it.
QtObject {
    id: microphone
    property var apps: [] // [{name, muted}]
    function count() {
        const found = new Map()
        for (let i = 0; i < streams.count; i++) {
            const s = streams.objectAt(i)
            if (s?.live) found.set(s.name, (found.get(s.name) ?? true) && s.muted)
        }
        const list = Array.from(found, ([name,muted]) => ({name,muted})).sort((a,b) => a.name.localeCompare(b.name))
        if (JSON.stringify(list) !== JSON.stringify(apps)) apps = list
    }
    property Instantiator sources: Instantiator {
        model: Volume.SourceModel {}
        delegate: QtObject {
            required property var model
            readonly property var source: model.PulseObject
        }
        onObjectAdded: streams.revision++
        onObjectRemoved: streams.revision++
    }
    property Instantiator streams: Instantiator {
        id: streams
        property int revision: 0
        model: Volume.SourceOutputModel {}
        delegate: QtObject {
            required property var model
            readonly property var stream: model.PulseObject
            readonly property var props: stream?.properties ?? ({})
            // The source it records from, or undefined for a stream that isn't connected to one.
            readonly property var source: {
                streams.revision
                for (let i = 0; i < microphone.sources.count; i++) {
                    const s = microphone.sources.objectAt(i)?.source
                    if (s && s.index === stream?.deviceIndex) return s
                }
                return undefined
            }
            // Not recordings of what the PC plays, nor the level meters of volume settings.
            readonly property bool live: !!source && !stream.corked && !stream.virtualStream
                && source.pulseProperties["device.class"] !== "monitor"
                && props["stream.monitor"] !== "true" && props["resample.peaks"] !== "true"
            readonly property bool muted: !!source && (source.muted || stream.muted)
            // Chromium browsers call theirs "Brave input"
            readonly property string name: (props["application.name"] || stream?.client?.name || props["node.name"] || "Unknown program").replace(/ input$/,"")
            onLiveChanged: Qt.callLater(microphone.count)
            onMutedChanged: Qt.callLater(microphone.count)
            onNameChanged: Qt.callLater(microphone.count)
        }
        onObjectAdded: Qt.callLater(microphone.count)
        onObjectRemoved: Qt.callLater(microphone.count)
    }
}
