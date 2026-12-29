import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "logic.js" as Logic
KCM.SimpleKCM {
    id: page
    property string cfg_mainBattery: "auto"
    property alias cfg_panelMode: opt_panelMode.currentIndex
    property alias cfg_iconStyle: opt_iconStyle.currentIndex
    property alias cfg_showPercent: opt_showPercent.checked
    property alias cfg_showTime: opt_showTime.checked
    property alias cfg_bolt: opt_bolt.checked
    property alias cfg_useColors: opt_useColors.checked
    property alias cfg_showMicrophone: opt_showMicrophone.checked
    property alias cfg_showCamera: opt_showCamera.checked
    property alias cfg_awakeIcon: opt_awakeIcon.currentIndex
    property alias cfg_modeIcon: opt_modeIcon.checked
    property alias cfg_programsIcon: opt_programsIcon.checked
    property alias cfg_middleClick: opt_middleClick.currentIndex
    Choices { id: list }
    property int cfg_powerMode: 0 // chosen under Pop-up; only read here
    readonly property bool modeShown: cfg_powerMode===1 || cfg_powerMode===0 && list.batteries.some(b => b.id==="laptop")

    Kirigami.FormLayout {
        C.ComboBox {
            id: main
            Kirigami.FormData.label: "Always show"
            textRole: "text"; valueRole: "value"
            model: [{text:"The laptop, else the lowest device",value:"auto"},{text:"The laptop",value:"laptop"},{text:"The lowest device, not the laptop",value:"lowest"}]
                .concat(list.batteries.filter(b => b.id!=="laptop").map(b => ({text:Logic.plain(b.model),value:b.id})))
            // A chosen device may be away just now: keep it chosen.
            readonly property int chosen: model.findIndex(m => m.value===page.cfg_mainBattery)
            currentIndex: chosen
            displayText: chosen<0 ? "A device that isn't connected now" : currentText
            onActivated: page.cfg_mainBattery = currentValue
        }
        C.ComboBox { id: opt_panelMode; Kirigami.FormData.label: "Other batteries"; model: ["Only when low","Always","Never"] }
        C.ComboBox { id: opt_iconStyle; Kirigami.FormData.label: "Icon"; model: ["A battery that fills","The type of device","Always a mouse","Always a keyboard"] }
        C.CheckBox { id: opt_showPercent; text: "Level in percent beside the icon" }
        C.CheckBox { id: opt_showTime; enabled: opt_showPercent.checked; text: "Also the time left, when it is known" }
        C.CheckBox { id: opt_bolt; text: "Bolt while charging, plug when plugged in" }
        C.CheckBox { id: opt_useColors; text: "Colour by level (set under Colours)" }
        Item { Kirigami.FormData.isSection: true }
        C.CheckBox { id: opt_showMicrophone; Kirigami.FormData.label: "Also show"; text: "Microphone icon, while a program uses it" }
        C.CheckBox { id: opt_showCamera; text: "Camera icon, while a program uses it" }
        C.CheckBox { id: opt_modeIcon; enabled: page.modeShown; text: "Power mode icon, when it is Save or Performance" }
        C.CheckBox { id: opt_programsIcon; text: "Icon, while a program keeps the PC awake" }
        C.ComboBox { id: opt_awakeIcon; Kirigami.FormData.label: "While Keep awake is on"; model: ["No icon","A cup","A cup and the time left"] }
        C.ComboBox { id: opt_middleClick; Kirigami.FormData.label: "Middle-click"; model: ["Reads the batteries now","Turns Keep awake on or off"] }
        Item { Kirigami.FormData.isSection: true }
        Hint { text: "The options on all these pages are for this panel only. The widget on another panel has its own.\n\nWhat counts as low is set under Devices." + (page.modeShown ? "" : "\n\nThe power mode icon needs the power mode to be shown. Set that under Pop-up.") }
    }
}
