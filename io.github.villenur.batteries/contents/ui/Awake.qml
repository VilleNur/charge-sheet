pragma Singleton
import QtQml
import "logic.js" as Logic
// Blocks automatic sleep and screen locking until a time, or until told to stop. There is one
// for both panels. The block belongs to Plasma's process, so it ends when Plasma does.
QtObject {
    id: awake
    readonly property string reason: "Keep awake (Batteries and power)"
    readonly property int longest: 24*60 // minutes
    property var control: null
    readonly property bool available: !!control
    readonly property bool active: control?.isManuallyInhibited ?? false
    readonly property bool failed: control?.isManuallyInhibitedError ?? false
    property bool pending: false  // asked for, not answered yet
    property bool cancelled: false // turned off, not answered yet
    property bool again: false     // and turned on again meanwhile
    property bool lost: false      // no answer came; if one still does, it is undone
    readonly property bool on: pending || active && !cancelled
    property double until: 0 // 0: no end
    property double now: Date.now()
    property string note: ""
    readonly property int left: on && until ? Math.max(0, Math.ceil((until-now)/Logic.MINUTE)) : 0
    readonly property var programs: Logic.programs(control?.requestedInhibitions, reason)
    readonly property bool blocked: programs.some(p => p.allowed)
    function allow(program, allowed) { for (const r of program.reasons.length ? program.reasons : [""]) control.setInhibitionAllowed(program.app, r, allowed) }
    function start(end) { // milliseconds, or 0
        if (!available) return
        now = Date.now()
        note = ""
        until = end ? Math.min(end, now+longest*Logic.MINUTE) : 0
        const waiting = !lost && (pending || cancelled) // the last request is still on its way
        cancelled = lost = false
        if (active) { again = waiting; return }
        pending = true
        if (!waiting) ask()
    }
    function ask() {
        if (failed) control.isManuallyInhibitedError = false
        control.inhibit(reason)
    }
    function add(minutes) { const t = Date.now(); start((on && until > t ? until : t) + minutes*Logic.MINUTE) }
    function stop(why) {
        if (!on) return
        cancelled = true
        pending = again = false
        until = 0
        note = why || ""
        if (failed) control.isManuallyInhibitedError = false // or a second failure would go unnoticed
        if (active) control.uninhibit()
    }
    onActiveChanged: {
        pending = lost = false
        if (active && cancelled) control.uninhibit()
        else if (!active && again) { again = false; pending = true; ask() }
        else if (!active) { until = 0; cancelled = false }
    }
    onFailedChanged: if (failed) { if (!active) until = 0; pending = cancelled = lost = false; note = "Plasma couldn't change it" }
    // Compares with the clock, since a timer stands still while the PC sleeps.
    property Timer clock: Timer {
        running: awake.on && awake.until > 0
        interval: Math.max(50, Math.min(5000, awake.until-awake.now))
        repeat: true
        onTriggered: { awake.now = Date.now(); if (awake.now >= awake.until) awake.stop() }
    }
    property Timer unanswered: Timer { running: awake.pending; interval: 5000; onTriggered: { awake.pending = false; awake.cancelled = awake.lost = true; awake.until = 0; awake.note = "Plasma didn't answer" } }
    Component.onCompleted: {
        const c = Qt.createComponent("Inhibition.qml")
        if (c.status === Component.Ready) control = c.createObject(awake)
        else console.warn("battery-widget keep awake:", c.errorString())
    }
}
