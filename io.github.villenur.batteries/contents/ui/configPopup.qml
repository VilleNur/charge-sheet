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
    property alias cfg_powerMode: opt_powerMode.currentIndex
    property alias cfg_showTooltip: opt_showTooltip.checked
    property alias cfg_bars: opt_bars.checked
    property alias cfg_details: opt_details.checked

    Loader { id: power; source: "Power.qml" }
    readonly property bool laptop: !!power.item?.laptop

    Kirigami.FormLayout {
        C.CheckBox { id: opt_showAwake; Kirigami.FormData.label: "Show"; text: "Keep awake buttons" }
        C.CheckBox { id: opt_showPrograms; text: "Programs that keep the PC awake" }
        C.CheckBox { id: opt_watts; visible: page.laptop; text: "The laptop's power use in watts" }
        C.CheckBox { id: opt_showLimit; visible: page.laptop; text: "Charge limit, if the laptop supports it" }
        C.ComboBox { id: opt_powerMode; Kirigami.FormData.label: "Show the power mode"; model: ["Only on a laptop","Always","Never"] }
        Item { Kirigami.FormData.isSection: true }
        C.CheckBox { id: opt_showTooltip; Kirigami.FormData.label: "When the mouse is over the widget"; text: "Show a box with the levels" }
        C.CheckBox { id: opt_bars; enabled: opt_showTooltip.checked; text: "Level bars" }
        C.CheckBox { id: opt_details; enabled: opt_showTooltip.checked; text: "Status, such as Charging, and when it was read" }
        Item { Kirigami.FormData.isSection: true }
        Hint { text: "The pop-up opens with a click. It always shows the devices with their bars and status." }
    }
}
