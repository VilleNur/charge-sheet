import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import org.kde.kirigami as Kirigami
// Explains options on a settings page.
C.Label {
    Layout.fillWidth: true
    Layout.maximumWidth: Kirigami.Units.gridUnit * 26
    wrapMode: Text.WordWrap
    opacity: 0.75
}
