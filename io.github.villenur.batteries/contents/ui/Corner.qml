import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as K
import org.kde.plasma.components as C
// The buttons in the top right corner of the pop-up: settings and keep open.
RowLayout {
    id: corner
    required property var host
    property bool small: false // no higher than a line of text needs
    spacing: 0
    component Button: C.ToolButton {
        display: QQC2.AbstractButton.IconOnly
        icon.width: K.Units.iconSizes.small
        icon.height: K.Units.iconSizes.small
        Layout.preferredWidth: corner.small ? K.Units.iconSizes.small + 2*K.Units.smallSpacing : implicitWidth
        Layout.preferredHeight: corner.small ? Layout.preferredWidth : implicitHeight
        QQC2.ToolTip.text: text
        QQC2.ToolTip.visible: hovered
        QQC2.ToolTip.delay: K.Units.toolTipDelay
    }
    Button { icon.name: "configure"; text: "Settings"; onClicked: corner.host.openSettings() }
    Button { icon.name: "window-pin"; text: "Keep open"; checkable: true; checked: !!corner.host.cfg.pin; onToggled: corner.host.cfg.pin = checked }
}
