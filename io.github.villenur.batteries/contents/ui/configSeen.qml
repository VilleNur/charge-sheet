import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5
import "logic.js" as Logic

KCM.SimpleKCM {
    id: page
    property string cfg_deviceRules: "{}"
    property var log: ({devices: [], odd: []})
    property bool loaded: false
    Choices { id: list }
    readonly property var here: list.batteries.filter(b => !b.missing).map(b => b.id)
    readonly property bool laptop: here.includes("laptop")
    function parsed(text) { try { const o = JSON.parse(text || "{}"); return o && typeof o==="object" ? o : {} } catch (e) { return {} } }
    function hide(id, on) {
        const rules = parsed(cfg_deviceRules)
        rules[id] = Object.assign({}, rules[id], {hide: on})
        cfg_deviceRules = JSON.stringify(rules)
    }
    function run(task) {
        const file = decodeURIComponent(Qt.resolvedUrl("../code/seen.py").toString().replace(/^file:\/\//, ""))
        reader.connectSource("exec python3 -I -S '" + file.replace(/'/g, "'\\''") + "' " + task)
    }
    Component.onCompleted: run("show")
    P5.DataSource {
        id: reader
        engine: "executable"
        onNewData: (source,data) => {
            disconnectSource(source)
            try {
                const log = JSON.parse(data.stdout)
                page.log = {devices: log.devices.reverse(), odd: log.odd.reverse()}
                page.loaded = true
            } catch (e) { console.warn("battery-widget devices seen:", e, data.stderr) }
        }
    }
    TextEdit { id: clipboard; visible: false; textFormat: TextEdit.PlainText }
    component Records: ColumnLayout {
        id: part
        property string title
        property string empty
        property string about
        property var records: []
        property bool canHide: false
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Heading { text: part.title; level: 3 }
        C.Label { Layout.fillWidth: true; visible: !!text; text: part.about; wrapMode: Text.WordWrap; opacity: 0.75 }
        C.Label { visible: page.loaded && !part.records.length; text: part.empty; opacity: 0.75 }
        Repeater {
            model: part.records
            delegate: ColumnLayout {
                id: row
                required property var modelData
                property bool open: false
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Separator { Layout.fillWidth: true }
                RowLayout {
                    C.Label { Layout.fillWidth: true; text: row.modelData.name || "No name"; textFormat: Text.PlainText; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    C.CheckBox { visible: part.canHide; text: "Hide"; checked: !!page.parsed(page.cfg_deviceRules)[row.modelData.id]?.hide; onToggled: page.hide(row.modelData.id, checked) }
                    C.Button {
                        visible: part.canHide && list.store.updated>0 && !page.here.includes(row.modelData.id)
                        text: "Forget"
                        onClicked: page.run("forget '"+encodeURIComponent(row.modelData.id).replace(/'/g,"%27")+"'")
                        C.ToolTip.text: "Removes it from this list. If it is connected again, it is recorded as new"
                        C.ToolTip.visible: hovered
                    }
                    C.Button { text: "Details"; checkable: true; onToggled: row.open = checked }
                }
                C.Label { Layout.fillWidth: true; text: Logic.recordPlain(row.modelData); textFormat: Text.PlainText; wrapMode: Text.Wrap }
                Kirigami.SelectableLabel {
                    Layout.fillWidth: true
                    visible: row.open
                    opacity: 0.75
                    text: Logic.recordText(row.modelData).split("\n").slice(1).join("\n")
                    textFormat: TextEdit.PlainText
                    wrapMode: Text.Wrap
                }
            }
        }
    }
    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        C.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Every device with a battery that the widget has seen, also those that aren't connected now. New devices show in the widget until you hide them. Hiding is for this panel only, and a hidden device stays in this list. Forget removes one that isn't connected." + (page.laptop ? " The laptop's own battery is under Devices." : "")
        }
        RowLayout {
            C.Button { text: "Refresh"; icon.name: "view-refresh"; onClicked: page.run("show") }
            C.Button {
                text: "Copy all"; icon.name: "edit-copy"; enabled: page.log.devices.length+page.log.odd.length>0
                onClicked: { clipboard.text = Logic.copyText(page.log); clipboard.selectAll(); clipboard.copy() }
            }
        }
        C.Label {
            Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.75
            text: "Copy all takes only the names, types and levels of the devices, and when they were seen. Look it through before you post it: a device's name can have your own name in it. Details has more, also serial numbers and kernel messages, so don't post that."
        }
        Records { title: "Devices"; empty: "None seen yet."; records: page.log.devices; canHide: true }
        Item { implicitHeight: Kirigami.Units.largeSpacing }
        Records { title: "Without a name or level"; empty: "None seen yet."; about: "A log, not more devices: one row for each time an entry showed \"?\" or had no name."; records: page.log.odd }
        C.Button { text: "Clear log"; icon.name: "edit-clear-history"; visible: page.log.odd.some(r => r.until); onClicked: page.run("clear") }
    }
}
