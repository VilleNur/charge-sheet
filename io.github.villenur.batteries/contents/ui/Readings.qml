import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.plasma.components as C
ColumnLayout {
    id: panel
    required property var host
    property bool hoverView: false
    spacing: K.Units.largeSpacing
    C.Label {
        visible: panel.hoverView
        text: "Batteries and power"
        font.weight: Font.DemiBold
    }
    Repeater {
        model: panel.host.batteries
        delegate: RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            spacing: K.Units.largeSpacing
            K.Icon {
                source: panel.host.iconFor(row.modelData.kind)
                Layout.preferredWidth: K.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
                opacity: row.modelData.online ? 1 : 0.55
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                RowLayout {
                    C.Label {
                        Layout.fillWidth: true
                        text: row.modelData.label
                        textFormat: Text.PlainText
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    C.Label {
                        text: panel.host.percentText(row.modelData)
                        color: panel.host.colorFor(row.modelData)
                        font.weight: Font.DemiBold
                    }
                }
                Rectangle {
                    id: track
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: 3
                    color: Qt.alpha(K.Theme.textColor,0.14)
                    visible: !panel.hoverView || panel.host.cfg.bars
                    Rectangle {
                        width: parent.width * Math.max(0,panel.host.fill(row.modelData))/100
                        height: parent.height
                        radius: 3
                        color: panel.host.colorFor(row.modelData)
                        opacity: row.modelData.online ? 1 : 0.55
                    }
                }
                C.Label {
                    visible: !panel.hoverView || panel.host.cfg.details
                    Layout.fillWidth: true
                    text: panel.host.statusText(row.modelData)
                    opacity: 0.78
                    font: K.Theme.smallFont
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
    Repeater {
        model: panel.host.uses
        delegate: RowLayout {
            id: use
            required property var modelData
            Layout.fillWidth: true
            spacing: K.Units.largeSpacing
            K.Icon {
                source: use.modelData.icon
                isMask: true
                color: use.modelData.muted ? K.Theme.textColor : K.Theme.negativeTextColor
                Layout.preferredWidth: K.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                C.Label { text: use.modelData.title; font.weight: Font.DemiBold }
                C.Label {
                    Layout.fillWidth: true
                    text: use.modelData.apps
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    opacity: 0.78
                    font: K.Theme.smallFont
                }
            }
        }
    }
    C.Label {
        visible: !panel.host.batteries.length || !!panel.host.dataStore.error
        text: panel.host.dataStore.error || (panel.host.dataStore.updated ? "No batteries found" : "Reading batteries…")
    }
    C.Label {
        visible: panel.hoverView && Awake.on
        text: "Keep awake: "+panel.host.awakeText
        font: K.Theme.smallFont
    }
    C.Label {
        visible: panel.hoverView && panel.host.cfg.details
        text: panel.host.lastUpdate
        opacity: 0.65
        font: K.Theme.smallFont
    }
}
