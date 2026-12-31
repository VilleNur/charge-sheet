import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "logic.js" as Logic
KCM.SimpleKCM {
    id: page
    property string cfg_popupOrder
    property bool cfg_showHeader
    property bool cfg_showButtons
    property bool cfg_showSystem
    property bool cfg_showAwake
    property bool cfg_showPrograms
    property int cfg_powerMode // 0: on a laptop, until it is chosen here
    property alias cfg_shortStep: opt_shortStep.value
    property alias cfg_longStep: opt_longStep.value
    property alias cfg_endAwakeAt: opt_endAwakeAt.value
    property alias cfg_watts: opt_watts.checked
    property alias cfg_showLimit: opt_showLimit.checked
    property alias cfg_sysLine: opt_sysLine.currentIndex
    property alias cfg_sysCpu: opt_sysCpu.checked
    property alias cfg_sysMemory: opt_sysMemory.checked
    property alias cfg_sysGpu: opt_sysGpu.checked
    property alias cfg_sysPlace: opt_sysPlace.currentIndex
    property alias cfg_sysMonitor: opt_sysMonitor.checked

    Loader { id: power; source: "Power.qml" }
    readonly property bool laptop: !!power.item?.laptop
    readonly property var order: Logic.partOrder(cfg_popupOrder)
    readonly property var names: ({system:"System info", batteries:"Batteries", power:"Power mode", awake:"Keep awake", programs:"Programs that keep the PC awake"})
    readonly property var on: ({system:cfg_showSystem, batteries:true, power:cfg_powerMode===1 || cfg_powerMode===0 && laptop, awake:cfg_showAwake, programs:cfg_showPrograms})
    function show(part, yes) {
        if (part==="system") cfg_showSystem = yes
        else if (part==="power") cfg_powerMode = yes ? 1 : 2
        else if (part==="awake") cfg_showAwake = yes
        else if (part==="programs") cfg_showPrograms = yes
    }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Heading { text: "Shown in the pop-up, from the top"; level: 3 }
        Kirigami.Separator { Layout.fillWidth: true }
        // Always at the top, so they can't be moved.
        OrderRow { name: "Title and refresh button"; shown: page.cfg_showHeader; first: true; last: true; onTicked: yes => page.cfg_showHeader = yes }
        Kirigami.Separator { Layout.fillWidth: true }
        OrderRow { name: "Settings and keep open buttons"; shown: page.cfg_showButtons; first: true; last: true; onTicked: yes => page.cfg_showButtons = yes }
        Repeater {
            model: page.order
            delegate: ColumnLayout {
                id: part
                required property string modelData
                required property int index
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Separator { Layout.fillWidth: true }
                OrderRow {
                    name: page.names[part.modelData]
                    shown: page.on[part.modelData]
                    fixed: part.modelData==="batteries"
                    first: part.index===0
                    last: part.index===page.order.length-1
                    onTicked: yes => page.show(part.modelData, yes)
                    onMoved: step => page.cfg_popupOrder = Logic.partMoved(page.cfg_popupOrder, part.modelData, step)
                }
            }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        Kirigami.FormLayout {
            Layout.fillWidth: true
            C.ComboBox { id: opt_sysLine; visible: page.cfg_showSystem; Kirigami.FormData.label: "System info line"; model: ["Loads","Temperatures"] }
            RowLayout {
                visible: page.cfg_showSystem
                C.CheckBox { id: opt_sysCpu; text: "Processor" }
                C.CheckBox { id: opt_sysMemory; enabled: opt_sysLine.currentIndex===0; text: "Memory" }
                C.CheckBox { id: opt_sysGpu; text: "Graphics card" }
            }
            C.ComboBox { id: opt_sysPlace; visible: page.cfg_showSystem; Kirigami.FormData.label: "Its details open"; model: ["Inside the pop-up","In a drawer above","In a drawer beside"] }
            C.CheckBox { id: opt_sysMonitor; visible: page.cfg_showSystem; text: "With a System Monitor button" }
            RowLayout {
                visible: page.cfg_showAwake
                Kirigami.FormData.label: "Keep awake buttons"
                C.Label { text: "Add" }
                C.SpinBox { id: opt_shortStep; from: 1; to: 720; editable: true; Accessible.name: "First button adds, in minutes" }
                C.Label { text: "and" }
                C.SpinBox { id: opt_longStep; from: 1; to: 720; editable: true; Accessible.name: "Second button adds, in minutes" }
                C.Label { text: "minutes" }
            }
            RowLayout {
                visible: page.laptop
                Kirigami.FormData.label: "Keep awake ends"
                C.Label { text: "On battery at" }
                C.SpinBox { id: opt_endAwakeAt; from: 0; to: 95; editable: true; Accessible.name: "End at this battery level, in percent" }
                C.Label { text: "%  (0: never)" }
            }
            C.CheckBox { id: opt_watts; visible: page.laptop; Kirigami.FormData.label: "Laptop"; text: "Power use in watts" }
            C.CheckBox { id: opt_showLimit; visible: page.laptop; text: "Charge limit, if the laptop supports it" }
        }
    }
}
