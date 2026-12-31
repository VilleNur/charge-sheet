import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
KCM.SimpleKCM {
    id: page
    property alias cfg_watts: opt_watts.checked
    property alias cfg_showLimit: opt_showLimit.checked
    property alias cfg_showAwake: opt_showAwake.checked
    property alias cfg_showPrograms: opt_showPrograms.checked
    property alias cfg_showSystem: opt_showSystem.checked
    property alias cfg_sysCpu: opt_sysCpu.checked
    property alias cfg_sysCpuTemp: opt_sysCpuTemp.checked
    property alias cfg_sysMemory: opt_sysMemory.checked
    property alias cfg_sysGpu: opt_sysGpu.checked
    property alias cfg_sysGpuTemp: opt_sysGpuTemp.checked
    property alias cfg_sysNetwork: opt_sysNetwork.checked
    property alias cfg_sysDisk: opt_sysDisk.checked
    property alias cfg_powerMode: opt_powerMode.currentIndex

    Loader { id: power; source: "Power.qml" }
    readonly property bool laptop: !!power.item?.laptop

    Kirigami.FormLayout {
        C.CheckBox { id: opt_showAwake; Kirigami.FormData.label: "Show"; text: "Keep awake buttons" }
        C.CheckBox { id: opt_showPrograms; text: "Programs that keep the PC awake" }
        C.CheckBox { id: opt_watts; visible: page.laptop; text: "The laptop's power use in watts" }
        C.CheckBox { id: opt_showLimit; visible: page.laptop; text: "Charge limit, if the laptop supports it" }
        C.ComboBox { id: opt_powerMode; Kirigami.FormData.label: "Show the power mode"; model: ["Only on a laptop","Always","Never"] }
        Hint { text: "The pop-up opens with a click. It always shows the devices with their bars and status." }

        Item { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "System info" }
        C.CheckBox { id: opt_showSystem; text: "Show a line with system info" }
        C.CheckBox { id: opt_sysCpu; enabled: opt_showSystem.checked; text: "Processor use (CPU)"; Kirigami.FormData.label: "What it shows" }
        C.CheckBox { id: opt_sysCpuTemp; enabled: opt_showSystem.checked; text: "Processor temperature" }
        C.CheckBox { id: opt_sysMemory; enabled: opt_showSystem.checked; text: "Memory" }
        C.CheckBox { id: opt_sysGpu; enabled: opt_showSystem.checked; text: "Graphics card use (GPU)" }
        C.CheckBox { id: opt_sysGpuTemp; enabled: opt_showSystem.checked; text: "Graphics card temperature" }
        C.CheckBox { id: opt_sysNetwork; enabled: opt_showSystem.checked; text: "Network speed" }
        C.CheckBox { id: opt_sysDisk; enabled: opt_showSystem.checked; text: "Disk space used, all disks together" }
        Hint { text: "It is read only while the pop-up is open. A click on the line opens System Monitor.\n\nOf several graphics cards, the one with the most memory is shown. What the computer doesn't tell is left out." }
    }
}
