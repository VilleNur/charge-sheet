import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as K
import org.kde.plasma.components as C
import "logic.js" as Logic
// Part of the pop-up: keeps the PC awake, also until a set time.
ColumnLayout {
    id: controls
    required property var host
    readonly property var cfg: host.cfg
    readonly property bool wanted: cfg.showAwake && Awake.available
    component Choice: C.Button {
        property bool on: false
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        checkable: false
        down: on || pressed
        Accessible.checked: on
    }
    RowLayout {
        Layout.fillWidth: true
        PartTitle { icon: "kteatime-symbolic"; text: "Keep awake" }
        Item { Layout.fillWidth: true }
        C.ToolButton {
            id: pencil
            visible: !entry.visible
            text: Awake.on && Awake.until ? Qt.formatTime(new Date(Awake.until),"HH:mm") : "Set a time"
            icon.name: "document-edit-symbolic"
            onClicked: { entry.text = Awake.on && Awake.until ? text : ""; entry.visible = true; entry.forceActiveFocus(); entry.selectAll() }
            QQC2.ToolTip.text: "Type when it should end"
            QQC2.ToolTip.visible: hovered
        }
        C.TextField {
            id: entry
            readonly property double typed: Logic.nextTime(text, Date.now()) // 0: not a time
            visible: false
            placeholderText: "hh:mm"
            Layout.preferredWidth: K.Units.gridUnit * 5
            color: !text || typed ? K.Theme.textColor : K.Theme.negativeTextColor
            onAccepted: {
                if (typed) Awake.start(typed)
                if (typed || !text.trim()) visible = false // empty changes nothing
            }
            onActiveFocusChanged: if (!activeFocus) visible = false
            Keys.onEscapePressed: visible = false
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Choice { text: "Off"; on: !Awake.on; onClicked: Awake.stop() }
        Choice { text: "+"+Logic.span(controls.cfg.shortStep); onClicked: Awake.add(controls.cfg.shortStep) }
        Choice { text: "+"+Logic.span(controls.cfg.longStep); onClicked: Awake.add(controls.cfg.longStep) }
        Choice { text: "On"; on: Awake.on && !Awake.until; onClicked: Awake.start(0) }
    }
    C.Label {
        Layout.fillWidth: true
        text: controls.host.awakeText + (Awake.on ? "" : " · Sleep and screen lock as usual")
        opacity: 0.78
        font: K.Theme.smallFont
        wrapMode: Text.WordWrap
    }
}
