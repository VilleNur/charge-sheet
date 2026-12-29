import QtQml
import org.kde.plasma.workspace.dbus as DBus
// The laptop battery's power use and charge limit, from UPower. Loaded only where there is a
// laptop battery. UPower lets the logged-in user change the limit without a password.
QtObject {
    id: supply
    property string path: ""
    property real watts: 0 // UPower reads it every 30 seconds and tells about changes
    property bool supported: false
    property bool enabled: false
    property int end: 0 // where it stops, or 0: the battery doesn't tell
    property var wanted: null // asked for, not answered yet
    readonly property bool limited: wanted ?? enabled
    property string note: ""
    function call(where, iface, member, args, signature) {
        return DBus.SystemBus.asyncCall({service: "org.freedesktop.UPower", path: where, iface: iface, member: member, arguments: args, signature: signature})
    }
    function read() {
        const p = battery.properties, number = v => Number(v?.value ?? v ?? 0) || 0
        watts = Math.abs(number(p?.EnergyRate))
        supported = p?.ChargeThresholdSupported === true
        const on = p?.ChargeThresholdEnabled === true
        if (on !== enabled) note = "" // changed after all, or elsewhere
        enabled = on
        const stop = number(p?.ChargeEndThreshold)
        end = stop > 0 && stop < 100 ? stop : 0
    }
    function limit(on) {
        if (!path || wanted !== null) return
        wanted = on
        note = ""
        const answer = call(path, "org.freedesktop.UPower.Device", "EnableChargeThreshold", [new DBus.bool(on)], "(b)")
        answer.finished.connect(() => {
            if (answer.isError) { console.warn("battery-widget charge limit:", answer.error.message); note = "Couldn't change it" }
            else enabled = on
            wanted = null
            battery.updateAll()
        })
    }
    property DBus.Properties battery: DBus.Properties {
        busType: DBus.BusType.System
        service: "org.freedesktop.UPower"
        path: supply.path
        iface: "org.freedesktop.UPower.Device"
        onRefreshed: supply.read()
        onPropertiesChanged: Qt.callLater(supply.read)
    }
    Component.onCompleted: {
        const found = call("/org/freedesktop/UPower", "org.freedesktop.UPower", "EnumerateDevices", [], "()")
        found.finished.connect(() => { if (!found.isError) choose(Array.from(found.value).map(String).filter(p => /\/battery_/.test(p))) })
    }
    // The first battery that powers the computer. Its name can be anything, and a tablet or pen can be a "battery" too.
    function choose(paths) {
        if (!paths.length) return
        const answer = call(paths[0], "org.freedesktop.DBus.Properties", "Get", [new DBus.string("org.freedesktop.UPower.Device"), new DBus.string("PowerSupply")], "(ss)")
        answer.finished.connect(() => {
            if (!answer.isError && (answer.value?.value ?? answer.value) === true) path = paths[0]
            else choose(paths.slice(1))
        })
    }
}
