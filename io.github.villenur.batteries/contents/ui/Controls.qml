import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as K
import org.kde.plasma.components as C
import "logic.js" as Logic
// The pop-up's lower part: power mode, keep awake and the programs that block sleep.
ColumnLayout {
    id: controls
    required property var host
    readonly property var cfg: host.cfg
    readonly property var profile: host.profileControl
    spacing: K.Units.largeSpacing
    component Title: RowLayout {
        property alias icon: symbol.source
        property alias text: words.text
        spacing: K.Units.largeSpacing
        K.Icon {
            id: symbol
            isMask: true
            color: K.Theme.textColor
            Layout.preferredWidth: K.Units.iconSizes.smallMedium
            Layout.preferredHeight: Layout.preferredWidth
        }
        C.Label { id: words; font.weight: Font.DemiBold }
    }
    component Choice: C.Button {
        property bool on: false
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        checkable: false
        down: on || pressed
        Accessible.checked: on
    }

    K.Separator { visible: modes.visible; Layout.fillWidth: true }
    RowLayout {
        id: modes
        readonly property string current: controls.profile?.activeProfile ?? ""
        readonly property string limited: current === "performance" ? (controls.profile?.degradationReason ?? "") : ""
        visible: controls.host.showProfiles && (controls.profile?.profiles.length ?? 0)>0
        Layout.fillWidth: true
        spacing: K.Units.smallSpacing
        Title { icon: "speedometer-symbolic"; text: "Power mode" }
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

    K.Separator { visible: limit.visible; Layout.fillWidth: true }
    RowLayout {
        id: limit
        readonly property var supply: controls.host.supply ?? null
        visible: controls.cfg.showLimit && !!supply?.supported
        Layout.fillWidth: true
        spacing: K.Units.smallSpacing
        Title { icon: "battery-080-symbolic"; text: "Charge limit" }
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

    K.Separator { visible: keep.visible; Layout.fillWidth: true }
    ColumnLayout {
        id: keep
        visible: controls.cfg.showAwake && Awake.available
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            Title { icon: "kteatime-symbolic"; text: "Keep awake" }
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

    K.Separator { visible: list.visible; Layout.fillWidth: true }
    ColumnLayout {
        id: list
        visible: controls.cfg.showPrograms && Awake.programs.length>0
        Layout.fillWidth: true
        Title { icon: "system-suspend-inhibited-symbolic"; text: "Programs keeping the PC awake"; Layout.fillWidth: true }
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
}
