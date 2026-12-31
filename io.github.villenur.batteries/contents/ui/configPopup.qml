import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
KCM.SimpleKCM {
    id: page
    property alias cfg_showAwake: opt_showAwake.checked
    property alias cfg_shortStep: opt_shortStep.value
    property alias cfg_longStep: opt_longStep.value
    property alias cfg_endAwakeAt: opt_endAwakeAt.value
    property alias cfg_showPrograms: opt_showPrograms.checked
    property alias cfg_powerMode: opt_powerMode.currentIndex
    property alias cfg_watts: opt_watts.checked
    property alias cfg_showLimit: opt_showLimit.checked
    property alias cfg_showSystem: opt_showSystem.checked
    property alias cfg_sysCpu: opt_sysCpu.checked
    property alias cfg_sysMemory: opt_sysMemory.checked
    property alias cfg_sysGpu: opt_sysGpu.checked
    property alias cfg_sysMonitor: opt_sysMonitor.checked

    Loader { id: power; source: "Power.qml" }
    readonly property bool laptop: !!power.item?.laptop

    Kirigami.FormLayout {
        Item { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Keep awake" }
        C.CheckBox { id: opt_showAwake; Kirigami.FormData.label: "Show"; text: "Keep awake buttons" }
        C.CheckBox { id: opt_showPrograms; text: "Programs that keep the PC awake" }
        RowLayout {
            Kirigami.FormData.label: "Buttons add"
            enabled: opt_showAwake.checked
            C.SpinBox { id: opt_shortStep; from: 1; to: 720; editable: true; Accessible.name: "First button adds, in minutes" }
            C.Label { text: "and" }
            C.SpinBox { id: opt_longStep; from: 1; to: 720; editable: true; Accessible.name: "Second button adds, in minutes" }
            C.Label { text: "minutes" }
        }
        RowLayout {
            visible: page.laptop
            Kirigami.FormData.label: "On battery"
            C.Label { text: "End at" }
            C.SpinBox { id: opt_endAwakeAt; from: 0; to: 95; editable: true; Accessible.name: "End at this battery level, in percent" }
            C.Label { text: "%  (0: never)" }
        }
        Hint { text: "Keep awake stops the PC from sleeping and locking the screen by itself, until you turn it off, log out or restart Plasma." }

        Item { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Power" }
        C.ComboBox { id: opt_powerMode; Kirigami.FormData.label: "Power mode"; model: ["Show only on a laptop","Always show","Never show"] }
        C.CheckBox { id: opt_watts; visible: page.laptop; text: "Show the laptop's power use in watts" }
        C.CheckBox { id: opt_showLimit; visible: page.laptop; text: "Show the charge limit, if the laptop supports it" }

        Item { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "System info" }
        C.CheckBox { id: opt_showSystem; text: "Show a line that opens with a click" }
        C.CheckBox { id: opt_sysCpu; visible: opt_showSystem.checked; Kirigami.FormData.label: "On the line"; text: "Processor (CPU)" }
        C.CheckBox { id: opt_sysMemory; visible: opt_showSystem.checked; text: "Memory" }
        C.CheckBox { id: opt_sysGpu; visible: opt_showSystem.checked; text: "Graphics card (GPU)" }
        C.CheckBox { id: opt_sysMonitor; visible: opt_showSystem.checked; Kirigami.FormData.label: "When open"; text: "Button for System Monitor" }
        Hint { visible: opt_showSystem.checked; text: "Open, it also shows network speed, disk space and more. It is read only while the pop-up is open." }
    }
}
