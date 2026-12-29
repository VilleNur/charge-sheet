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
        cfg_deviceRules=JSON.stringify(obj)
    }
    property alias cfg_lowThreshold: opt_lowThreshold.value
    property alias cfg_history: opt_history.checked
    property alias cfg_offline: opt_offline.checked
    property alias cfg_system: opt_system.checked
    property alias cfg_interval: opt_interval.value
    Choices { id: list }
    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        Kirigami.FormLayout {
            Layout.fillWidth: true
            C.CheckBox { id: opt_system; Kirigami.FormData.label: "Show"; text: "All other devices with a battery, not only Logitech" }
            C.CheckBox { id: opt_offline; text: "Logitech devices also while they are disconnected" }
            C.SpinBox { id: opt_lowThreshold; Kirigami.FormData.label: "Low means at or below (%)"; from: 1; to: 95; editable: true }
            Item { Kirigami.FormData.isSection: true }
            C.SpinBox { id: opt_interval; Kirigami.FormData.label: "Read Logitech devices every (seconds)"; from: 10; to: 600; editable: true }
            C.CheckBox { id: opt_history; text: "Estimate their time until empty" }
            Hint { text: "The estimate is learned from your own use over the last 30 days and stays on this PC. To stop the learning, turn it off in every panel's widget." }
        }
        RowLayout {
            Kirigami.Heading { Layout.fillWidth: true; text: "Each device"; level: 3 }
            C.Button { text: "Look for devices again"; icon.name: "view-refresh"; onClicked: list.store.refresh() }
        }
        Hint {
            Layout.maximumWidth: -1
            text: "Devices that aren't connected can be hidden or shown under Devices seen. The notification boxes work only while the same notification is on under Notifications, and a hidden device sends none."
        }
        C.Label { visible: !list.batteries.length; text: list.store.error || "No batteries found yet." }
        Repeater {
            model: list.batteries
            delegate: C.GroupBox {
                id: card
                required property var modelData
                readonly property bool ours: modelData.id!=="laptop" && !modelData.id.startsWith("system:")
                readonly property var rule: page.rules[modelData.id] || ({})
                Layout.fillWidth: true
                title: Logic.plain(modelData.model)
                Kirigami.FormLayout {
                    anchors.fill: parent
                    C.TextField {
                        Kirigami.FormData.label: "Name in the widget:"
                        placeholderText: Logic.plain(card.modelData.model)
                        text: card.rule.name || ""
                        maximumLength: 35
                        onTextEdited: page.edit(card.modelData.id,"name",text)
                    }
                    C.SpinBox {
                        Kirigami.FormData.label: "Place in the list (lowest number first):"
                        from: 1; to: 99
                        value: card.rule.order || card.modelData.order
                        onValueModified: page.edit(card.modelData.id,"order",value)
                    }
                    C.CheckBox { text: "Hide in this panel's widget"; checked: !!card.rule.hide; onToggled: page.edit(card.modelData.id,"hide",checked) }
                    C.SpinBox {
                        Kirigami.FormData.label: "Low at or below (%), 0 = the general level:"
                        from: 0; to: 95
                        value: card.rule.low || 0
                        onValueModified: page.edit(card.modelData.id,"low",value)
                    }
                    C.CheckBox { visible: card.ours && !card.rule.hide; text: "Notify when low"; checked: card.rule.notify !== false; onToggled: page.edit(card.modelData.id,"notify",checked) }
                    C.CheckBox { visible: card.ours && !card.rule.hide; text: "Notify when fully charged"; checked: card.rule.full !== false; onToggled: page.edit(card.modelData.id,"full",checked) }
                }
            }
        }
    }
}
