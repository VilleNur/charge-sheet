import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "logic.js" as Logic

KCM.SimpleKCM {
    id: page
    property string cfg_deviceRules: "{}"
    readonly property var rules: parsed(cfg_deviceRules)
    function parsed(text) { try { const o = JSON.parse(text || "{}"); return o && typeof o==="object" ? o : {} } catch (e) { return {} } }
    function edit(key, field, value) {
        const obj = parsed(cfg_deviceRules)
        if (!obj[key]) obj[key]={}
        obj[key][field]=value
        naming = field==="name"
        cfg_deviceRules=JSON.stringify(obj)
        naming = false
    }
    function move(id, step) { cfg_deviceRules = JSON.stringify(Logic.moved(list.batteries, parsed(cfg_deviceRules), id, step)) }
    property alias cfg_lowThreshold: opt_lowThreshold.value
    property alias cfg_notifyLow: opt_notifyLow.checked
    property alias cfg_notifyFull: opt_notifyFull.checked
    property alias cfg_history: opt_history.checked
    property alias cfg_offline: opt_offline.checked
    property alias cfg_interval: opt_interval.value
    Choices { id: list; onBatteriesChanged: page.arrange() }
    onCfg_deviceRulesChanged: if (!naming) arrange()
    Component.onCompleted: arrange()
    // Only when a device comes, goes or moves. New rows would close the open one and stop the typing of a name.
    property var shown: []
    property string opened: ""
    property bool naming: false // two with the same place are sorted by name: not while it is being typed
    function arrange() {
        // Not from `rules`: that may not have followed a change yet.
        const now = Logic.inOrder(list.batteries, parsed(cfg_deviceRules)), ids = l => JSON.stringify(l.map(b => [b.id, b.model]))
        if (ids(now) !== ids(shown)) shown = now
    }
    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        Kirigami.FormLayout {
            Layout.fillWidth: true
            Item { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Low and full" }
            RowLayout {
                Kirigami.FormData.label: "Low"
                C.Label { text: "At or below" }
                C.SpinBox { id: opt_lowThreshold; from: 1; to: 95; editable: true; Accessible.name: "Low at or below, in percent" }
                C.Label { text: "%" }
            }
            C.CheckBox { id: opt_notifyLow; Kirigami.FormData.label: "Notify"; text: "When a battery gets low" }
            C.CheckBox { id: opt_notifyFull; text: "When it is fully charged" }
            Hint { text: "Plasma itself warns about the laptop and the devices that it reads. To stop these notifications, turn them off in every panel's widget." }

            Item { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Reading" }
            RowLayout {
                Kirigami.FormData.label: "Read levels"
                C.Label { text: "Every" }
                C.SpinBox { id: opt_interval; from: 10; to: 600; editable: true; Accessible.name: "Read the levels every, in seconds" }
                C.Label { text: "seconds" }
            }
            C.CheckBox { id: opt_history; Kirigami.FormData.label: "Show"; text: "Time left, learned from your own use" }
            C.CheckBox { id: opt_offline; text: "Disconnected devices, with their last level" }
            Hint { text: "What is learned stays on this PC, for 30 days. To stop the learning, turn it off in every panel's widget." }
        }
        RowLayout {
            Kirigami.Heading { Layout.fillWidth: true; text: "Your devices"; level: 3 }
            C.Button { text: "Look again"; icon.name: "view-refresh"; onClicked: list.store.refresh() }
        }
        C.Label { visible: !list.batteries.length; text: list.store.error || "No batteries found yet." }
        Repeater {
            model: page.shown
            delegate: ColumnLayout {
                id: card
                required property var modelData
                required property int index
                readonly property string key: modelData.id
                readonly property bool ours: key!=="laptop" && !key.startsWith("system:")
                readonly property var rule: page.rules[key] || ({})
                readonly property string name: Logic.plain((rule.name || "").trim() || modelData.model)
                readonly property bool open: page.opened===key
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Separator { Layout.fillWidth: true }
                RowLayout {
                    C.CheckBox { checked: !card.rule.hide; onToggled: page.edit(card.key,"hide",!checked); Accessible.name: "Show "+card.name; C.ToolTip.text: "Show in this panel's widget"; C.ToolTip.visible: hovered }
                    C.Label { Layout.fillWidth: true; text: card.name; elide: Text.ElideRight; font.weight: Font.DemiBold; opacity: card.rule.hide ? 0.6 : 1 }
                    C.ToolButton { icon.name: "arrow-up"; enabled: card.index>0; onClicked: page.move(card.key,-1); Accessible.name: "Move "+card.name+" up"; C.ToolTip.text: "Move up"; C.ToolTip.visible: hovered }
                    C.ToolButton { icon.name: "arrow-down"; enabled: card.index<page.shown.length-1; onClicked: page.move(card.key,1); Accessible.name: "Move "+card.name+" down"; C.ToolTip.text: "Move down"; C.ToolTip.visible: hovered }
                    C.Button { text: "Options"; checkable: true; checked: card.open; onClicked: page.opened = card.open ? "" : card.key; Accessible.name: "Options for "+card.name }
                }
                Loader {
                    Layout.fillWidth: true
                    active: card.open
                    visible: active
                    sourceComponent: Kirigami.FormLayout {
                        C.TextField {
                            Kirigami.FormData.label: "Name"
                            placeholderText: Logic.plain(card.modelData.model)
                            text: card.rule.name || ""
                            maximumLength: 35
                            onTextEdited: page.edit(card.key,"name",text)
                        }
                        C.SpinBox {
                            Kirigami.FormData.label: "Low at or below"
                            from: 0; to: 95
                            implicitWidth: Kirigami.Units.gridUnit * 11
                            textFromValue: v => v===0 ? "Same as the others" : v+"%"
                            value: card.rule.low || 0
                            onValueModified: page.edit(card.key,"low",value)
                        }
                        C.CheckBox { visible: card.ours && !card.rule.hide && page.cfg_notifyLow; text: "Notify when low"; checked: card.rule.notify !== false; onToggled: page.edit(card.key,"notify",checked) }
                        C.CheckBox { visible: card.ours && !card.rule.hide && page.cfg_notifyFull; text: "Notify when fully charged"; checked: card.rule.full !== false; onToggled: page.edit(card.key,"full",checked) }
                        C.Label { visible: !card.ours; text: "Read by Plasma, which also warns when it is low"; opacity: 0.75 }
                    }
                }
            }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        Hint { Layout.maximumWidth: -1; text: "The tick shows the device in this panel's widget. Hidden devices send no notifications. Older devices are under Device history." }
    }
}
