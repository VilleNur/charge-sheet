import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.plasma.core as Core
// System info in a drawer above or beside the pop-up, which keeps its size.
Core.PopupPlasmaWindow {
    id: drawer
    property var info: null // SystemLine.qml
    readonly property var popup: info?.host.popup ?? null
    readonly property int gap: K.Units.smallSpacing
    // Plasma doesn't look for another side: without room it would put the drawer over the pop-up.
    readonly property bool roomAbove: !!popup && (info.host.panelAbove ? popup.y+popup.height+gap+height <= edge.Screen.virtualY+edge.Screen.height
        : popup.y-gap-height >= edge.Screen.virtualY)
    readonly property bool beside: info?.place===2 || !roomAbove
    visualParent: !popup ? null : beside ? edge : popup.mainItem
    popupDirection: beside ? info?.onRight ? Qt.RightEdge : Qt.LeftEdge : info?.host.panelAbove ? Qt.BottomEdge : Qt.TopEdge
    // Plasma centres a drawer on its visualParent, but keeps it 'margin' away from the top of the pop-up. So that the tops are
    // level, the drawer beside it has no margin: this item is as high as the drawer, and wider than the pop-up by the gap.
    Item {
        id: edge
        parent: drawer.popup?.mainItem ?? null
        x: -(drawer.popup?.leftPadding ?? 0) - drawer.gap
        y: -(drawer.popup?.topPadding ?? 0)
        width: (drawer.popup?.width ?? 0) + 2*drawer.gap
        height: drawer.height
    }
    floating: beside // or Plasma takes the width of the pop-up instead of the item's
    property int nudge: 0
    margin: (beside ? 0 : gap) + nudge
    // Without the focus, or the pop-up would close.
    flags: Qt.ToolTip | Qt.WindowDoesNotAcceptFocus
    // Above the pop-up it is as wide as that, beside it only as wide as its text. It gets wider for a long one, but not narrower again.
    property real widest: 0
    readonly property real needed: Math.max(details.implicitWidth, details.item?.steadyWidth ?? 0)
    onNeededChanged: widest = Math.max(widest, needed)
    width: beside ? Math.ceil(widest + 2*K.Units.largeSpacing + leftPadding + rightPadding) : popup?.width ?? 300
    height: Math.max(1, content.implicitHeight + 2*K.Units.largeSpacing + topPadding + bottomPadding)
    // Plasma places it only when something of its own changes, so tell it when the pop-up has moved or grown.
    function follow() { nudge = 1; nudge = 0 }
    onHeightChanged: Qt.callLater(follow)
    onWidthChanged: Qt.callLater(follow)
    Connections {
        target: drawer.popup
        function onHeightChanged() { Qt.callLater(drawer.follow) }
        function onYChanged() { Qt.callLater(drawer.follow) }
        function onXChanged() { Qt.callLater(drawer.follow) }
    }
    // With the pop-up kept open, a full-screen game or video covers it: then the drawer goes away too.
    readonly property bool covered: watch.item?.yes ?? false
    onCoveredChanged: { visible = !covered; if (visible) Qt.callLater(follow) }
    mainItem: Item {
        Loader {
            id: watch
            active: !!drawer.info?.cfg.pin
            source: "Covered.qml"
            onLoaded: item.popup = Qt.binding(() => drawer.popup)
        }
        ColumnLayout {
            id: content
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: K.Units.largeSpacing }
            Loader { id: details; Layout.fillWidth: true; active: !!drawer.info; sourceComponent: SystemDetails { info: drawer.info } }
        }
    }
}
