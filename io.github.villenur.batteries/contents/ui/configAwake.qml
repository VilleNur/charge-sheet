import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
KCM.SimpleKCM {
    id: page
    property alias cfg_shortStep: opt_shortStep.value
    property alias cfg_longStep: opt_longStep.value
    property alias cfg_endAwakeAt: opt_endAwakeAt.value

    Loader { id: power; source: "Power.qml" }
    readonly property bool laptop: !!power.item?.laptop

    Kirigami.FormLayout {
        C.SpinBox { id: opt_shortStep; Kirigami.FormData.label: "First + button adds (minutes)"; from: 1; to: 720; editable: true }
        C.SpinBox { id: opt_longStep; Kirigami.FormData.label: "Second + button adds (minutes)"; from: 1; to: 720; editable: true }
        C.SpinBox { id: opt_endAwakeAt; visible: page.laptop; Kirigami.FormData.label: "On battery, end at this level (%)"; from: 0; to: 95; editable: true }

        Hint { text: "Keep awake stops the PC from sleeping and locking the screen by itself. You can still choose Sleep yourself. Turn it on in the pop-up, with or without an end time (at most 24 hours ahead). It also ends when you log out or Plasma restarts." + (page.laptop ? "\n\nThe last option saves the battery if you forget Keep awake on. 0 means it never ends because of the battery." : "") }
    }
}
