import QtQuick
import QtTest
import QtQuick.Layouts
import "io.github.villenur.batteries/contents/ui"
// Clicks and types in the lower part of the pop-up, with a stand-in for Plasma, so nothing is really blocked.
// Run: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input test_controls.qml
Item {
    width: 360; height: 700
    QtObject {
        id: plasma
        property bool isManuallyInhibited: false
        property bool isManuallyInhibitedError: false
        property var requestedInhibitions: [{appName:"/usr/bin/zoom",prettyName:"/usr/bin/zoom",icon:"",reason:"Call",behaviors:["sleep"],active:true,allowed:true}]
        property var refused: []
        function inhibit(reason) { isManuallyInhibited = true }
        function uninhibit() { isManuallyInhibited = false }
        function setInhibitionAllowed(app, reason, allowed) { refused.push([app,reason,allowed]) }
    }
    QtObject { id: modes; property var profiles: ["power-saver","balanced","performance"]; property string activeProfile: "balanced"; property string degradationReason: ""; function setProfile(p) { activeProfile = p } }
    QtObject { id: battery; property bool supported: true; property bool enabled: false; property var wanted: null; readonly property bool limited: wanted ?? enabled; property int end: 0; property string note: ""; property var asked: []; function limit(on) { asked.push(on); wanted = on } }
    ColumnLayout {
        id: controls
        width: 330
        PowerPart { host: stand; visible: wanted; Layout.fillWidth: true }
        AwakePart { host: stand; visible: wanted; Layout.fillWidth: true }
        ProgramsPart { host: stand; visible: wanted; Layout.fillWidth: true }
    }
    QtObject {
        id: stand
        property var cfg: ({showAwake:true, showPrograms:true, showLimit:true, shortStep:10, longStep:60}); property bool showProfiles: true; property var supply: battery; property var profileControl: modes; property string awakeText: ""
    }
    SystemLine {
        id: system
        visible: wanted
        y: 400; width: 330
        reader: "" // no real sensors
        values: ({cpu:12, cpuTemp:50, used:25*2**30, total:62*2**30, gpu:18, disk:41})
        host: QtObject { property var popup: null; property bool growsUp: false; property int opened: 0; property var cfg: ({showSystem:true, sysCpu:true, sysMemory:true, sysGpu:true}); function openMonitor() { opened++ } }
    }
    QtObject { id: cornerHost; property int opened: 0; property QtObject cfg: QtObject { property bool pin: false } function openSettings() { opened++ } }
    Component { id: buttons; Corner { host: cornerHost; small: true } }
    TestCase {
        name: "PopUp"
        when: windowShown
        function find(item, test) { if (item.visible && test(item)) return item; for (const c of item.children) { const f = find(c, test); if (f) return f } return null }
        function press(text) { const b = find(controls, i => i.clicked && i.text === text); verify(b, "button "+text); mouseClick(b); wait(20) }
        function test_systemLine() {
            const b = find(system, i => i.clicked && i.Accessible.name.includes("system info"))
            const shows = text => !!find(system, i => i.text === text)
            compare(b.Accessible.name, "Show more system info: CPU 12%, RAM 40%, GPU 18%")
            const low = system.implicitHeight
            mouseClick(b); verify(system.open); verify(shows("Processor") && shows("50 °C") && shows("25 of 62 GiB") && shows("41% full")); verify(shows("Network") && shows("…"), "waits for its value"); wait(30)
            const high = system.implicitHeight; system.values = Object.assign({down:2048, up:1024}, system.values); tryVerify(() => shows("↓ 2 KiB/s  ↑ 1 KiB/s")); compare(system.implicitHeight, high, "a value that comes later")
            verify(shows("Running for")); system.settled = true; tryVerify(() => !shows("Running for"), 1000, "not known")
            tryVerify(() => system.implicitHeight > low, 1000, "grows"); verify(!shows("Open System Monitor")); compare(system.host.opened, 0)
            system.host.cfg = Object.assign({sysMonitor:true}, system.host.cfg)
            const m = find(system, i => i.text === "Open System Monitor" && i.clicked); verify(m); wait(50); mouseClick(m); compare(system.host.opened, 1)
            const row = () => find(system, i => i.text === "Processor").mapToItem(system, 0, 0).y, bar = () => b.mapToItem(system, 0, 0).y
            verify(row() > bar(), "below the line"); system.host.growsUp = true; tryVerify(() => row() < bar(), 1000, "above it"); system.host.growsUp = false; wait(50)
            mouseClick(b); verify(!system.open); verify(!shows("Processor")); tryCompare(system, "implicitHeight", low)
            const cfg = system.host.cfg; system.host.cfg = Object.assign({}, cfg, {sysLine:1})
            tryCompare(b.Accessible, "name", "Show more system info: CPU 50 °C"); verify(!shows("CPU 12%"), "the loads are gone at once"); system.host.cfg = cfg; tryVerify(() => shows("RAM 40%"))
            system.width = 120; tryVerify(() => system.implicitHeight > low, 1000, "goes on to a second line"); system.width = 330
            system.host.cfg = {showSystem:true}; verify(system.visible); verify(shows("System info"), "nothing chosen for the line")
            system.host.cfg = {showSystem:false, sysCpu:true}; verify(!system.visible)
        }
        function test_corner() {
            const cfg = system.host.cfg, values = system.values; system.host.cfg = {showSystem:true, sysCpu:true, sysMemory:true, sysGpu:true}
            system.width = 370; system.values = {cpu:100, used:62*2**30, total:62*2**30, gpu:100, video:16*2**30, videoTotal:16*2**30}; wait(50)
            verify(find(system, i => i.text === "VRAM 100%"))
            const low = system.implicitHeight; system.corner = buttons; wait(50)
            const pin = find(system, i => i.text === "Keep open" && i.toggled), set = find(system, i => i.text === "Settings" && i.clicked)
            verify(pin && set); verify(low < 34 && system.implicitHeight <= low + 4, "still one line: "+low+", "+system.implicitHeight)
            compare(Math.round(pin.mapToItem(system, pin.width, 0).x), 370, "in the corner")
            mouseClick(set); compare(cornerHost.opened, 1); verify(!system.open)
            mouseClick(pin); compare([cornerHost.cfg.pin,pin.checked], [true,true]); mouseClick(pin); compare([cornerHost.cfg.pin,pin.checked], [false,false])
            cornerHost.cfg.pin = true; compare(pin.checked, true, "follows the other setting"); cornerHost.cfg.pin = false
            system.corner = null; system.width = 330; system.values = values
            system.host.cfg = {showSystem:true}; wait(20); system.host.cfg = cfg; wait(20) // or it keeps the four values for the next test
        }
        function field() { return find(controls, i => i.placeholderText !== undefined && i.accepted) }
        function type(text) {
            press(Awake.on && Awake.until ? Qt.formatTime(new Date(Awake.until),"HH:mm") : "Set a time")
            verify(field(), "the field opens"); verify(field().activeFocus, "ready to type")
            if (text) for (const c of text) keyClick(c); else if (field().text) keyClick(Qt.Key_Delete)
            keyClick(Qt.Key_Return); wait(20)
        }
        function minutes() { return Math.round((Awake.until-Date.now())/60000) }
        function init() { Awake.control = plasma; Awake.stop(); keyClick(Qt.Key_Escape); wait(20) }
        function test_buttons() {
            press("+1 h"); compare(minutes(), 60); press("+10 min"); compare(minutes(), 70); verify(plasma.isManuallyInhibited)
            press("On"); compare([Awake.on,Awake.until], [true,0]); press("Off"); compare([Awake.on,plasma.isManuallyInhibited], [false,false])
        }
        function test_empty_time() {
            type(""); compare([Awake.on,!!field()], [false,false], "while off")
            Awake.start(0); type(""); compare([Awake.on,Awake.until], [true,0], "while on")
            Awake.stop(); Awake.add(60); type(""); compare(minutes(), 60, "keeps its time")
        }
        function test_time() {
            const soon = Qt.formatTime(new Date(Date.now()+90*60000),"HH:mm")
            type(soon); verify(Awake.on && minutes() >= 89 && minutes() <= 90, minutes()+" min"); verify(!field())
        }
        function test_not_a_time() {
            type("2599"); compare(Awake.on, false); verify(field(), "stays open"); keyClick(Qt.Key_Escape); wait(20); verify(!field(), "Esc closes it")
        }
        function test_modes() {
            for (const m of ["performance","power-saver","balanced"]) { const b = find(controls, i => i.modelData === m && i.clicked); mouseClick(b); compare(modes.activeProfile, m) }
        }
        function test_charge_limit() {
            const s = find(controls, i => i.Accessible.name === "Charge limit" && i.toggled), says = t => !!find(controls, i => i.text === t && !i.clicked)
            verify(s); compare(s.checked, false)
            mouseClick(s); compare([battery.asked,s.checked], [[true],true]); battery.enabled = true; battery.wanted = null; compare(s.checked, true); verify(says("Stops before 100%"))
            battery.end = 80; verify(says("Stops at 80%"))
            mouseClick(s); compare([battery.asked,s.checked], [[true,false],false]); battery.wanted = null; battery.note = "Couldn't change it"
            compare(s.checked, true, "goes back when refused"); verify(says("Couldn't change it"))
            battery.enabled = false; compare(s.checked, false, "follows a change made elsewhere")
            battery.supported = false; verify(!s.visible, "hidden without a limit"); battery.supported = true
        }
        function test_long_list() {
            const before = plasma.requestedInhibitions, make = n => Array.from({length:n}, (x,i) => ({appName:"/usr/bin/p"+i,prettyName:"",icon:"",reason:"Playing audio",behaviors:["sleep"],active:true,allowed:true}))
            const area = () => find(controls, i => i.contentItem?.contentY !== undefined && i.availableWidth !== undefined)
            const at = n => { plasma.requestedInhibitions = make(n); wait(100); return area().height }
            const three = at(3), five = at(5); verify(five > three, "grows up to five"); compare(at(6), five, "not more"); compare(at(9), five)
            const flick = area().contentItem; verify(flick.contentHeight > five); flick.contentY = 60
            const changed = make(9); changed[8].allowed = false; plasma.requestedInhibitions = changed; wait(100); compare(flick.contentY, 60, "stays where it was scrolled to")
            verify(!!find(controls, i => i.clicked && i.text === "Allow"), "and shows the change")
            compare(at(5), five); compare(flick.contentY, 0, "nothing left to scroll"); plasma.requestedInhibitions = before; wait(100)
        }
        function test_dont_allow() { press("Don't allow"); compare(plasma.refused, [["/usr/bin/zoom","Call",false]]) }
    }
}
