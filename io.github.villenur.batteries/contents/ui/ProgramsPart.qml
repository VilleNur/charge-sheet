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
    // Five programs at most, and then it scrolls: a long list would make the pop-up higher than the screen.
    readonly property int most: 5
    C.ScrollView {
        id: scroll
        readonly property Item lastSeen: { rows.made; return rows.count > controls.most ? rows.itemAt(controls.most-1) : null }
        Layout.fillWidth: true
        Layout.preferredHeight: lastSeen ? lastSeen.y+lastSeen.height : list.implicitHeight
        contentWidth: availableWidth
        contentHeight: list.implicitHeight
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
        ColumnLayout {
            id: list
            width: scroll.availableWidth
            spacing: K.Units.smallSpacing
            Repeater {
                id: rows
                property int made: 0
                onItemAdded: made++
                // Only the number of rows, so that the list stays where it was scrolled to while a row changes.
                model: Awake.programs.length
                delegate: RowLayout {
                    id: row
                    required property int index
                    readonly property var what: Awake.programs[index] ?? none
                    property var none: ({name:"", icon:"", spare:"", about:[], reasons:[], allowed:false})
                    Layout.fillWidth: true
                    spacing: K.Units.largeSpacing
                    K.Icon {
                        source: row.what.icon
                        fallback: row.what.spare
                        opacity: row.what.allowed ? 1 : 0.55
                        Layout.preferredWidth: K.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Layout.preferredWidth
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        C.Label { Layout.fillWidth: true; text: row.what.name; textFormat: Text.PlainText; elide: Text.ElideRight }
                        C.Label {
                            Layout.fillWidth: true
                            text: row.what.about.concat([Logic.blocks(row.what)]).join(" · ")
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            opacity: 0.78
                            font: K.Theme.smallFont
                        }
                    }
                    C.Button {
                        text: row.what.allowed ? "Don't allow" : "Allow"
                        onClicked: Awake.allow(row.what, !row.what.allowed)
                        QQC2.ToolTip.text: row.what.allowed ? "Plasma remembers this, also after a restart, until you allow it again" : "Let it keep the PC awake again"
                        QQC2.ToolTip.visible: hovered
                    }
                }
            }
        }
    }
}
