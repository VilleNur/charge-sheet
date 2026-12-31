import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as K
import org.kde.plasma.components as C
import "logic.js" as Logic
// Part of the pop-up: the power mode, and a laptop's charge limit.
ColumnLayout {
    id: controls
    required property var host
    readonly property var cfg: host.cfg
    readonly property var profile: host.profileControl
    readonly property bool hasModes: host.showProfiles && (profile?.profiles.length ?? 0)>0
    readonly property bool hasLimit: cfg.showLimit && !!host.supply?.supported
    readonly property bool wanted: hasModes || hasLimit
    spacing: K.Units.largeSpacing

    RowLayout {
        id: modes
        readonly property string current: controls.profile?.activeProfile ?? ""
        readonly property string limited: current === "performance" ? (controls.profile?.degradationReason ?? "") : ""
        visible: controls.hasModes
        Layout.fillWidth: true
        spacing: K.Units.smallSpacing
        PartTitle { icon: "speedometer-symbolic"; text: "Power mode" }
        C.Label {
            Layout.fillWidth: true
            Layout.leftMargin: K.Units.smallSpacing
            text: Logic.modeName(modes.current)
            color: modes.limited ? K.Theme.neutralTextColor : K.Theme.textColor // the button says why
            opacity: 0.78
            elide: Text.ElideRight
        }
        Repeater {
            model: controls.profile?.profiles ?? []
            delegate: C.ToolButton {
                required property string modelData
                icon.name: Logic.modeIcon(modelData)
                down: pressed || modes.current === modelData
                onClicked: controls.profile.setProfile(modelData)
                Accessible.name: QQC2.ToolTip.text
                Accessible.checked: modes.current === modelData
                QQC2.ToolTip.text: Logic.modeName(modelData) + (modes.limited && modelData === modes.current ? "\nLimited now: "+modes.limited.replace(/-/g," ") : "")
                QQC2.ToolTip.delay: K.Units.toolTipDelay
                QQC2.ToolTip.visible: hovered
            }
        }
    }
    K.Separator { visible: controls.hasModes && controls.hasLimit; Layout.fillWidth: true }
    RowLayout {
        id: limit
        readonly property var supply: controls.host.supply ?? null
        visible: controls.hasLimit
        Layout.fillWidth: true
        spacing: K.Units.smallSpacing
        PartTitle { icon: "battery-080-symbolic"; text: "Charge limit" }
        C.Label {
            Layout.fillWidth: true
            Layout.leftMargin: K.Units.smallSpacing
            text: limit.supply?.note || (!limit.supply?.limited ? "Off" : limit.supply.end ? "Stops at "+limit.supply.end+"%" : "Stops before 100%")
            opacity: 0.78
            elide: Text.ElideRight
        }
        C.Switch {
            checked: limit.supply?.limited ?? false
            onClicked: { limit.supply.limit(checked); checked = Qt.binding(() => limit.supply?.limited ?? false) }
            Accessible.name: "Charge limit"
            QQC2.ToolTip.text: "Slows the battery's ageing. Turn it off before a trip, to charge to 100%"
            QQC2.ToolTip.delay: K.Units.toolTipDelay
            QQC2.ToolTip.visible: hovered
        }
    }
}
