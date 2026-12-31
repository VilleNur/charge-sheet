import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as K
import org.kde.plasma.plasmoid
import org.kde.plasma.core as Core
import org.kde.plasma.components as C
import org.kde.plasma.extras as Extras
import org.kde.plasma.plasma5support as P5
import "logic.js" as Logic

PlasmoidItem {
    id: root
    readonly property var cfg: Plasmoid.configuration
    readonly property bool vertical: Plasmoid.formFactor === Core.Types.Vertical
    readonly property alias dataStore: store
    readonly property string lastUpdate: store.updated ? "Updated " + Qt.formatTime(new Date(store.updated),"HH:mm:ss") : "Reading batteries…"
    Devices {
        id: store
        options: ({interval:root.cfg.interval, history:root.cfg.history, offline:root.cfg.offline,
                   notify:root.cfg.notifyLow, full:root.cfg.notifyFull,
                   low:root.cfg.lowThreshold, rules:root.rules,
                   system:root.toRemember ? JSON.parse(root.toRemember) : null})
    }
    // As text, so that it changes only when something in it does. Only after the first reading, which
    // tells which devices the widget reads itself.
    readonly property bool hasRead: store.updated>0
    readonly property string toRemember: hasRead ? JSON.stringify(Logic.toRemember(power.item?.system, store.all)) : ""
    Loader { id: microphone; active: root.cfg.showMicrophone; source: "Microphone.qml" }
    Loader { id: camera; active: root.cfg.showCamera; source: "Camera.qml" }
    Loader { id: power; source: "Power.qml" }
    Loader { id: profiles; active: root.showProfiles; source: "Profiles.qml" }
    Loader { id: supplyLoader; active: !!power.item?.laptop; source: "Supply.qml" }
    readonly property var supply: supplyLoader.item
    Recorder { ready: root.hasRead; system: power.item?.system ?? []; all: store.all }
    Connections { target: power.item; function onChanged() { store.refresh() } }
    readonly property bool showProfiles: cfg.powerMode===1 || cfg.powerMode===0 && !!laptop
    readonly property var profileControl: profiles.item
    // A power mode worth showing in the panel: any but Balanced
    readonly property string mode: { const p = cfg.modeIcon && profileControl?.activeProfile || ""; return p==="balanced" ? "" : p }
    // It takes the place of the laptop's picture, but not of a charging mark: then both show.
    function modeInstead(d) { return !!mode && d.kind==="laptop" && cfg.iconStyle!==0 && !(cfg.bolt && (d.charging || d.plugged)) }
    readonly property var rules: parsed(cfg.deviceRules)
    readonly property var laptop: {
        const b = power.item?.laptop
        return !b || rules.laptop?.hide ? null : Object.assign({}, b, {label: (rules.laptop?.name || "").trim() || b.model, order: rules.laptop?.order || 1,
            low: b.percent>=0 && b.percent<=(rules.laptop?.low || cfg.lowThreshold) && !b.plugged})
    }
    readonly property var batteries: (laptop ? [laptop] : []).concat(store.devices.filter(d => !Logic.plasmas(d)),
        hasRead ? Logic.withMemory(power.item?.system, store.all, rules, cfg.lowThreshold).filter(d => !d.hide) : [])
        .sort((a,b) => a.order-b.order || a.label.localeCompare(b.label))
    readonly property var shown: Logic.panel(batteries, cfg.mainBattery, cfg.panelMode)
    // A forgotten block must not empty the laptop. Only on the way down, so it can still be turned on below the limit.
    readonly property bool drained: cfg.endAwakeAt>0 && !!power.item?.laptop && !power.item.laptop.plugged && power.item.laptop.percent>=0 && power.item.laptop.percent<=cfg.endAwakeAt
    onDrainedChanged: if (drained && Awake.on) {
        Awake.stop("Ended, as the battery is at "+power.item.laptop.percent+"%")
        messages.connectSource("exec notify-send -a 'Charge Sheet' -i kteatime 'Keep awake ended' 'The battery is at "+Number(power.item.laptop.percent)+"%.'")
    }
    // Started by KDE as its own program, so that it stays open if Plasma restarts.
    function openMonitor() {
        root.expanded = false
        messages.connectSource("kstart --application org.kde.plasma-systemmonitor >/dev/null 2>&1 || notify-send -a 'Charge Sheet' -i utilities-system-monitor 'System Monitor could not be opened' 'It may not be installed.'")
    }
    P5.DataSource { id: messages; engine: "executable"; onNewData: source => disconnectSource(source) }
    readonly property string awakeText: !Awake.on ? (Awake.note || "Off") : !Awake.until ? "On until you turn it off"+(Awake.note ? " · "+Awake.note : "")
        : "Until "+Qt.formatTime(new Date(Awake.until),"HH:mm")+" · "+Logic.span(Awake.left)+" left"
    function parsed(text) { try { const o = JSON.parse(text || "{}"); return o && typeof o==="object" ? o : {} } catch (e) { return {} } }
    // What is being used now, by which programs
    readonly property var uses: {
        const list = []
        const mic = microphone.item?.apps ?? [], cam = camera.item?.apps ?? []
        const muted = mic.length>0 && mic.every(a => a.muted)
        if (mic.length) list.push({title: muted ? "Microphone in use (muted)" : "Microphone in use", muted: muted,
            icon: muted ? "microphone-sensitivity-muted-symbolic" : "audio-input-microphone-symbolic", apps: mic.map(a => a.name).join(", ")})
        if (cam.length) list.push({title: "Camera in use", muted: false, icon: "camera-on-symbolic", apps: cam.join(", ")})
        return list
    }
    function iconFor(kind) {
        return ({laptop:"computer-laptop-symbolic", keyboard:"input-keyboard-symbolic", mouse:"input-mouse-symbolic",
                 headset:"audio-headphones-symbolic", phone:"smartphone-symbolic"})[kind] ?? "battery-symbolic"
    }
    function colorFor(d) {
        if (!d || d.percent<0 || !cfg.useColors) return K.Theme.textColor
        if (d.charging || d.full) return cfg.green
        if (d.steps) return d.step===1 ? cfg.red : d.step/d.steps<=0.5 ? cfg.orange : cfg.green
        return d.percent<=cfg.redAt ? cfg.red : d.percent<=cfg.orangeAt ? cfg.orange : d.percent<=cfg.yellowAt ? cfg.yellow : cfg.green
    }
    // Some mice know only a step, such as 3 of 4
    function fill(d) { return d.steps ? 100*d.step/d.steps : d.percent }
    function percentText(d) { return d.steps ? d.step+"/"+d.steps : d.percent<0 ? "?" : (d.approximate ? "~" : "") + d.percent + "%" }
    // Time until empty or full, for the panel
    function timeText(d) {
        if (d.kind==="laptop") return d.minutes>0 && !d.full && !(d.charging && supply?.limited) && (d.charging || !d.plugged) ? Logic.shortSpan(d.minutes) : ""
        return d.online && !d.charging && !d.full && d.hours>0 ? (d.hours<1 ? Logic.shortSpan(d.hours*60) : Math.round(d.hours)+" h") : ""
    }
    function statusText(d) {
        if (d.kind==="laptop") return Logic.laptopStatus(d, supply, cfg.watts)
        if (!d.online) return (d.missing ? "Disconnected" : "Asleep or off") +
            (d.last ? " · Last seen " + Qt.formatDateTime(new Date(d.last*1000),"d MMM HH:mm") : "")
        if (d.note) return d.note + (d.asof ? " · Level from "+Qt.formatDateTime(new Date(d.asof*1000),"d MMM HH:mm") : "")
        // Without access the kernel's level stands still on the cable, and so may its "Full".
        const barred = d.barred ? " · Level may be old: no permission to ask the device, see the README" : ""
        if (d.full) return "Fully charged"+barred
        if (d.charging) return "Charging"+barred
        let text = d.low ? "Low battery" : "On battery"
        if (cfg.history && !d.approximate && d.percent>0 && (d.hours>0 || !Logic.plasmas(d))) {
            if (d.hours<0) text+=" · Learning usage"
            else text+=" · About " + (d.hours<1 ? Math.max(1,Math.round(d.hours*60))+" min" : Math.round(d.hours)+" h") + " of use until empty"
        }
        if (d.steps) text+=" · Mouse says "+d.percent+", next step "+d.next
        return text
    }
    // This keeps a panel that hides itself on the screen. Only for the laptop: a mouse can be low for days.
    Plasmoid.status: laptop?.low ? Core.Types.NeedsAttentionStatus : Core.Types.ActiveStatus
    Plasmoid.icon: "input-mouse-battery"
    // Plasma shows no box when there is nothing to put in it.
    toolTipMainText: !cfg.showTooltip ? "" : uses.length ? uses.map(u => u.title).join(" · ") : "Charge Sheet"
    toolTipSubText: !cfg.showTooltip ? "" : uses.map(u => u.title+": "+u.apps).concat(batteries.map(d => d.label+" "+percentText(d)), mode ? ["Power mode: "+Logic.modeName(mode)] : [], Awake.on ? ["Keep awake: "+awakeText] : []).join("\n")
    toolTipTextFormat: Text.PlainText
    toolTipItem: cfg.showTooltip ? hoverBox : null
    readonly property Item hoverBox: Readings {
        host: root
        hoverView: true
        implicitWidth: K.Units.gridUnit * 16
    }
    onExpandedChanged: if (root.expanded) store.refresh()
    compactRepresentation: MouseArea {
        id: compact
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onPressed: mouse => { if (mouse.button!==Qt.MiddleButton) Logic.hideHoverBox(compact) }
        onClicked: mouse => { if (mouse.button!==Qt.MiddleButton) root.expanded=!root.expanded
            else if (root.cfg.middleClick!==1) store.refresh(true)
            else if (Awake.on) Awake.stop(); else Awake.start(0) }
        Layout.minimumWidth: root.vertical ? 0 : grid.implicitWidth + 8
        Layout.preferredWidth: Layout.minimumWidth
        Layout.minimumHeight: root.vertical ? grid.implicitHeight + 8 : 0
        Layout.preferredHeight: Layout.minimumHeight
        GridLayout {
            id: grid
            anchors.centerIn: parent
            columns: root.vertical ? 1 : Math.max(1,icons.count+useIcons.count+3)
            columnSpacing: K.Units.largeSpacing
            // On an upright panel a text is under its icon, small, and smaller still if the panel is narrow.
            component Words: C.Label {
                Layout.alignment: Qt.AlignCenter
                Layout.maximumWidth: root.vertical && compact.width > 0 ? compact.width : -1
                horizontalAlignment: Text.AlignHCenter
                font.pointSize: root.vertical ? K.Theme.smallFont.pointSize : K.Theme.defaultFont.pointSize
                font.features: ({"tnum":1})
                fontSizeMode: root.vertical ? Text.HorizontalFit : Text.FixedSize
                minimumPointSize: 5
            }
            Repeater {
                id: useIcons
                model: root.uses
                delegate: K.Icon {
                    required property var modelData
                    source: modelData.icon
                    isMask: true
                    color: modelData.muted ? K.Theme.textColor : K.Theme.negativeTextColor
                    Layout.alignment: Qt.AlignCenter
                    Layout.preferredWidth: K.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Layout.preferredWidth
                }
            }
            K.Icon {
                visible: root.cfg.programsIcon && Awake.blocked && !Awake.on
                source: "system-suspend-inhibited"
                Layout.alignment: Qt.AlignCenter
                Layout.preferredWidth: K.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
            }
            GridLayout {
                visible: root.cfg.awakeIcon>0 && Awake.on
                Layout.alignment: Qt.AlignCenter
                columns: root.vertical ? 1 : 2
                columnSpacing: 4
                rowSpacing: 0
                K.Icon {
                    source: "kteatime-symbolic"
                    isMask: true
                    color: K.Theme.textColor
                    Layout.alignment: Qt.AlignCenter
                    Layout.preferredWidth: K.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Layout.preferredWidth
                }
                Words {
                    visible: root.cfg.awakeIcon===2 && Awake.until>0
                    text: Logic.shortSpan(Awake.left)
                }
            }
            K.Icon {
                visible: !root.shown.length
                source: "battery-missing-symbolic"
                Layout.alignment: Qt.AlignCenter
                Layout.preferredWidth: K.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
            }
            K.Icon {
                visible: !!root.mode && !root.shown.some(root.modeInstead)
                source: root.mode ? Logic.modeIcon(root.mode) : ""
                isMask: true
                color: K.Theme.textColor
                Layout.alignment: Qt.AlignCenter
                Layout.preferredWidth: K.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
            }
            Repeater {
                id: icons
                model: root.shown
                delegate: GridLayout {
                    id: unit
                    required property var modelData
                    readonly property string time: root.cfg.showTime ? root.timeText(modelData) : ""
                    Layout.alignment: Qt.AlignCenter
                    columns: root.vertical ? 1 : 4
                    columnSpacing: 4
                    rowSpacing: 0
                    opacity: modelData.online ? 1 : 0.6
                    MiniBattery {
                        visible: root.cfg.iconStyle===0
                        Layout.alignment: Qt.AlignCenter
                        percent: root.fill(unit.modelData)
                        charging: unit.modelData.charging
                        showBolt: root.cfg.bolt
                        fillColor: root.colorFor(unit.modelData)
                        outlineColor: root.colorFor(unit.modelData)
                    }
                    // The laptop's icon gives way to a big bolt or plug: there it says nothing the user doesn't know.
                    readonly property bool marked: root.cfg.bolt && (modelData.charging || !!modelData.plugged)
                    readonly property bool replaced: marked && modelData.kind==="laptop" && root.cfg.iconStyle!==0
                    Mark {
                        visible: unit.replaced
                        Layout.alignment: Qt.AlignCenter
                        plug: !unit.modelData.charging
                        edge: false
                        color: root.colorFor(unit.modelData)
                        implicitWidth: K.Units.iconSizes.smallMedium - 2
                    }
                    K.Icon {
                        visible: root.cfg.iconStyle!==0 && !unit.replaced
                        source: root.modeInstead(unit.modelData) ? Logic.modeIcon(root.mode) : root.iconFor(unit.modelData.kind==="laptop" ? "laptop" : root.cfg.iconStyle===2 ? "mouse" : root.cfg.iconStyle===3 ? "keyboard" : unit.modelData.kind)
                        isMask: true
                        color: root.colorFor(unit.modelData)
                        Layout.alignment: Qt.AlignCenter
                        Layout.preferredWidth: K.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Layout.preferredWidth
                        Mark {
                            visible: unit.marked
                            plug: !unit.modelData.charging
                            anchors { right: parent.right; bottom: parent.bottom; rightMargin: -3; bottomMargin: -2 }
                        }
                    }
                    Words {
                        visible: root.cfg.showPercent
                        text: root.percentText(unit.modelData) + (unit.time ? (root.vertical ? "\n" : " · ")+unit.time : "")
                        color: root.colorFor(unit.modelData)
                    }
                }
            }
        }
    }
    // The window of the pop-up, in a panel or the tray, for the drawer beside it
    property var popup: null
    readonly property bool panelAbove: Plasmoid.location === Core.Types.TopEdge
    // On a panel at the bottom the pop-up grows upwards. In the tray it has a fixed size.
    readonly property bool ownPopup: !!popup && popup.appletInterface === root
    readonly property bool growsUp: Plasmoid.location === Core.Types.BottomEdge && ownPopup
    // The tray has the same two buttons of its own, and on the desktop nothing closes.
    readonly property bool corner: ownPopup && cfg.showButtons
    hideOnWindowDeactivate: !(corner && cfg.pin)
    function openSettings() { Plasmoid.internalAction("configure").trigger() }
    fullRepresentation: Extras.Representation {
        id: full
        readonly property var win: Window.window
        // If the height changes several times quickly, Plasma can miss the last one. Not in the tray: that has its own size.
        Layout.onMinimumHeightChanged: settle.restart()
        Timer {
            id: settle
            interval: 250
            onTriggered: {
                const p = root.popup
                if (!p?.visible || p.appletInterface !== root) return
                const right = Math.ceil(full.Layout.minimumHeight + p.topPadding + p.bottomPadding)
                if (Math.abs(p.height - right) > 1) p.height = right
            }
        }
        Connections { target: root.popup; function onVisibleChanged() { settle.restart() } }
        onWinChanged: root.popup = Plasmoid.formFactor !== Core.Types.Planar && win?.mainItem ? win : null
        Layout.minimumWidth: (root.corner ? K.Units.gridUnit * 19 + K.Units.smallSpacing : K.Units.gridUnit * 17) // room for the buttons beside a full system info line
        Layout.preferredWidth: Layout.minimumWidth // without the top row Plasma would take a wider one of its own
        Layout.minimumHeight: content.implicitHeight + (root.cfg.showHeader ? header.implicitHeight : 0) + 2 * K.Units.largeSpacing
        // Always as high as the content. Plasma remembers the highest it has been, which would leave an empty space.
        Layout.preferredHeight: Layout.minimumHeight
        Layout.maximumHeight: Plasmoid.formFactor === Core.Types.Planar ? -1 : Layout.minimumHeight
        collapseMarginsHint: true
        header: Extras.PlasmoidHeading {
            visible: root.cfg.showHeader
            RowLayout {
                id: top
                anchors.fill: parent
                K.Heading { id: title; text: "Charge Sheet"; level: 3; elide: Text.ElideRight; Layout.fillWidth: true }
                // Never at the cost of the title: without room it is in the refresh button's hover text.
                C.Label { id: updated; visible: title.implicitWidth + implicitWidth + topButtons.implicitWidth + 2*top.spacing <= top.width; text: root.lastUpdate; opacity: 0.7; font: K.Theme.smallFont }
                RowLayout {
                    id: topButtons
                    spacing: 0
                    C.ToolButton { icon.name: "view-refresh-symbolic"; onClicked: store.refresh(true); QQC2.ToolTip.text: updated.visible ? "Refresh" : "Refresh\n"+root.lastUpdate; QQC2.ToolTip.visible: hovered }
                    Loader { active: root.corner; visible: active; sourceComponent: Corner { host: root } }
                }
            }
        }
        ColumnLayout {
            id: content
            spacing: K.Units.largeSpacing
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: K.Units.largeSpacing }
            // The first part that shows has no line above it.
            property int first: 0
            property string firstKind: ""
            function mark() { for (let i = 0; i < parts.count; i++) if (parts.itemAt(i)?.wanted) { first = i; firstKind = parts.itemAt(i).modelData; return } }
            readonly property var kinds: ({system: systemPart, batteries: batteriesPart, power: powerPart, awake: awakePart, programs: programsPart})
            // Without the title, the buttons are on the system info line if it is the first, or else on a row of their own.
            readonly property bool bare: root.corner && !root.cfg.showHeader
            Component { id: smallCorner; Corner { host: root; small: true } }
            Loader { active: content.bare && content.firstKind !== "" && content.firstKind !== "system"; visible: active; Layout.alignment: Qt.AlignRight; sourceComponent: smallCorner }
            Component { id: systemPart; SystemLine { host: root; corner: content.bare && content.firstKind === "system" ? smallCorner : null } }
            Component { id: batteriesPart; Readings { host: root; readonly property bool wanted: true } }
            Component { id: powerPart; PowerPart { host: root } }
            Component { id: awakePart; AwakePart { host: root } }
            Component { id: programsPart; ProgramsPart { host: root } }
            Repeater {
                id: parts
                model: Logic.partOrder(root.cfg.popupOrder)
                delegate: ColumnLayout {
                    id: part
                    required property string modelData
                    required property int index
                    readonly property bool wanted: loader.item?.wanted ?? false
                    onWantedChanged: Qt.callLater(content.mark)
                    visible: wanted
                    spacing: content.spacing
                    K.Separator { visible: part.index > content.first; Layout.fillWidth: true }
                    Loader { id: loader; Layout.fillWidth: true; sourceComponent: content.kinds[part.modelData] }
                }
            }
        }
    }
}
