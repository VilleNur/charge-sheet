import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
KCM.SimpleKCM {
    property alias cfg_green: opt_green.shade
    property alias cfg_yellow: opt_yellow.shade
    property alias cfg_yellowAt: opt_yellowAt.value
    property alias cfg_orange: opt_orange.shade
    property alias cfg_orangeAt: opt_orangeAt.value
    property alias cfg_red: opt_red.shade
    property alias cfg_redAt: opt_redAt.value

    Kirigami.FormLayout {
        Shade { id: opt_green; Kirigami.FormData.label: "Normal, and while charging" }
        Shade { id: opt_yellow; Kirigami.FormData.label: "Yellow" }
        C.SpinBox { id: opt_yellowAt; Kirigami.FormData.label: "Yellow at or below (%)"; from: 3; to: 99; editable: true }
        Shade { id: opt_orange; Kirigami.FormData.label: "Orange" }
        C.SpinBox { id: opt_orangeAt; Kirigami.FormData.label: "Orange at or below (%)"; from: 2; to: 98; editable: true }
        Shade { id: opt_red; Kirigami.FormData.label: "Red" }
        C.SpinBox { id: opt_redAt; Kirigami.FormData.label: "Red at or below (%)"; from: 1; to: 97; editable: true }

        Hint { text: "These colours are used for the numbers, icons and bars, unless colouring is turned off under Panel. They don't change what counts as low: that is set under Devices." }
        C.Label { visible: opt_redAt.value >= opt_orangeAt.value || opt_orangeAt.value >= opt_yellowAt.value; text: "One of the colours will never show: red must be lower than orange, and orange lower than yellow."; Layout.fillWidth: true; Layout.maximumWidth: Kirigami.Units.gridUnit * 26; wrapMode: Text.WordWrap; color: Kirigami.Theme.negativeTextColor }
    }
}
