import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
KCM.SimpleKCM {
    property alias cfg_useColors: opt_useColors.checked
    property alias cfg_green: opt_green.shade
    property alias cfg_yellow: opt_yellow.shade
    property alias cfg_yellowAt: opt_yellowAt.value
    property alias cfg_orange: opt_orange.shade
    property alias cfg_orangeAt: opt_orangeAt.value
    property alias cfg_red: opt_red.shade
    property alias cfg_redAt: opt_redAt.value

    Kirigami.FormLayout {
        C.CheckBox { id: opt_useColors; Kirigami.FormData.label: "Numbers, icons and bars"; text: "Colour by level" }
        Shade { id: opt_green; enabled: opt_useColors.checked; Kirigami.FormData.label: "Normal, and while charging" }
        RowLayout {
            Kirigami.FormData.label: "Yellow"
            enabled: opt_useColors.checked
            Shade { id: opt_yellow }
            C.Label { text: "at or below" }
            C.SpinBox { id: opt_yellowAt; from: 3; to: 99; editable: true }
            C.Label { text: "%" }
        }
        RowLayout {
            Kirigami.FormData.label: "Orange"
            enabled: opt_useColors.checked
            Shade { id: opt_orange }
            C.Label { text: "at or below" }
            C.SpinBox { id: opt_orangeAt; from: 2; to: 98; editable: true }
            C.Label { text: "%" }
        }
        RowLayout {
            Kirigami.FormData.label: "Red"
            enabled: opt_useColors.checked
            Shade { id: opt_red }
            C.Label { text: "at or below" }
            C.SpinBox { id: opt_redAt; from: 1; to: 97; editable: true }
            C.Label { text: "%" }
        }

        Hint { text: "The colours are used in the panel, the pop-up and the box when the mouse is over the widget. They don't change what counts as low: that is set under Devices." }
        C.Label { visible: opt_useColors.checked && (opt_redAt.value >= opt_orangeAt.value || opt_orangeAt.value >= opt_yellowAt.value); text: "One of the colours will never show: red must be lower than orange, and orange lower than yellow."; Layout.fillWidth: true; Layout.maximumWidth: Kirigami.Units.gridUnit * 26; wrapMode: Text.WordWrap; color: Kirigami.Theme.negativeTextColor }
    }
}
