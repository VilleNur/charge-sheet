import QtQuick
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
KCM.SimpleKCM {
    property alias cfg_notifyLow: opt_notifyLow.checked
    property alias cfg_notifyFull: opt_notifyFull.checked

    Kirigami.FormLayout {
        C.CheckBox { id: opt_notifyLow; text: "When the battery gets low"; Kirigami.FormData.label: "Notify" }
        C.CheckBox { id: opt_notifyFull; text: "When it is fully charged" }

        Hint { text: "Notifications are for the devices that the widget reads itself. Plasma warns about the laptop and the others, which are marked under Devices.\n\nWhat counts as low is set under Devices, where you can also turn notifications off for one device.\n\nWith the widget on several panels you get each notification once. If the low levels differ, the highest one counts. To stop notifications, turn them off in every panel's widget." }

    }
}
