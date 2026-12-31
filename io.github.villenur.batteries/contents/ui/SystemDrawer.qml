import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.plasma.core as Core
import org.kde.plasma.components as C
// System info in a drawer above or beside the pop-up, which keeps its size.
Core.PopupPlasmaWindow {
    id: drawer
    property var info: null // SystemLine.qml
    readonly property var popup: info?.host.popup ?? null
    visualParent: popup?.mainItem ?? null
    // Away from the panel. Plasma takes the other side if there is no room.
    popupDirection: info?.place===2 ? Qt.LeftEdge : info?.host.panelAbove ? Qt.BottomEdge : Qt.TopEdge
    margin: K.Units.smallSpacing
    // Plasma places it only when something of its own changes, so tell it when the pop-up has moved or grown.
    function follow() { margin++; margin-- }
    Connections {
        target: drawer.popup
        function onHeightChanged() { Qt.callLater(drawer.follow) }
        function onYChanged() { Qt.callLater(drawer.follow) }
        function onXChanged() { Qt.callLater(drawer.follow) }
    }
    // Without the focus, or the pop-up would close.
    flags: Qt.ToolTip | Qt.WindowDoesNotAcceptFocus
    width: popup?.width ?? 300
    height: Math.max(1, content.implicitHeight + 2*K.Units.largeSpacing + topPadding + bottomPadding)
    mainItem: Item {
        ColumnLayout {
            id: content
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: K.Units.largeSpacing }
            spacing: K.Units.smallSpacing
            C.Label { text: "System info"; font.weight: Font.DemiBold }
            Loader { Layout.fillWidth: true; active: !!drawer.info; sourceComponent: SystemDetails { info: drawer.info } }
        }
    }
}
