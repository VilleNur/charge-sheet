import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as K
import org.kde.plasma.components as C
import "logic.js" as Logic
// Part of the pop-up: the programs that block sleep or the screen lock.
ColumnLayout {
    id: controls
    required property var host
    readonly property var cfg: host.cfg
    readonly property bool wanted: cfg.showPrograms && Awake.programs.length>0
    PartTitle { icon: "system-suspend-inhibited-symbolic"; text: "Programs keeping the PC awake"; Layout.fillWidth: true }
    Repeater {
        model: Awake.programs
        delegate: RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            spacing: K.Units.largeSpacing
            K.Icon {
                source: row.modelData.icon
                fallback: row.modelData.spare
                opacity: row.modelData.allowed ? 1 : 0.55
                Layout.preferredWidth: K.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                C.Label { Layout.fillWidth: true; text: row.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight }
                C.Label {
                    Layout.fillWidth: true
                    text: row.modelData.reasons.concat([Logic.blocks(row.modelData)]).join(" · ")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    opacity: 0.78
                    font: K.Theme.smallFont
                }
            }
            C.Button {
                text: row.modelData.allowed ? "Don't allow" : "Allow"
                onClicked: Awake.allow(row.modelData, !row.modelData.allowed)
                QQC2.ToolTip.text: row.modelData.allowed ? "Plasma remembers this, also after a restart, until you allow it again" : "Let it keep the PC awake again"
                QQC2.ToolTip.visible: hovered
            }
        }
    }
}
