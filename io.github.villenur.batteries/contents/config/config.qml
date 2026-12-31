import QtQuick
import org.kde.plasma.configuration
ConfigModel {
    ConfigCategory { name: "Panel"; icon: "preferences-desktop"; source: "configPanel.qml" }
    ConfigCategory { name: "Pop-up"; icon: "view-list-details"; source: "configPopup.qml" }
    ConfigCategory { name: "Colours"; icon: "preferences-desktop-color"; source: "configColours.qml" }
    ConfigCategory { name: "Devices"; icon: "input-mouse"; source: "configDevices.qml" }
    ConfigCategory { name: "Device history"; icon: "view-history"; source: "configSeen.qml" }
}
