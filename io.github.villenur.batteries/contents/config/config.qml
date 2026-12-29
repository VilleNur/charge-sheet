import QtQuick
import org.kde.plasma.configuration
ConfigModel {
    ConfigCategory { name: "Panel"; icon: "preferences-desktop"; source: "configPanel.qml" }
    ConfigCategory { name: "Pop-up"; icon: "view-list-details"; source: "configPopup.qml" }
    ConfigCategory { name: "Colours"; icon: "preferences-desktop-color"; source: "configColours.qml" }
    ConfigCategory { name: "Devices"; icon: "input-mouse"; source: "configDevices.qml" }
    ConfigCategory { name: "Devices seen"; icon: "view-history"; source: "configSeen.qml" }
    ConfigCategory { name: "Notifications"; icon: "preferences-desktop-notification"; source: "configNotifications.qml" }
    ConfigCategory { name: "Keep awake"; icon: "kteatime"; source: "configAwake.qml" }
}
