import QtQml
import org.kde.plasma.private.battery
// The laptop's battery and other batteries the system knows. Plasma reports every change,
// so nothing is polled. Loaded separately, because the module isn't a public one.
QtObject {
    id: power
    signal changed() // a cable was connected or removed, or a device came or went
    property var system: [] // [{name, kind, percent, charging, full}]
    readonly property var laptop: !model.hasInternalBatteries ? null : ({
        id: "laptop", model: "Laptop", kind: "laptop", percent: model.percent, online: true, missing: false, approximate: false, hours: -1,
        // A weak charger can be connected while the battery still empties: that counts as on battery.
        plugged: model.pluggedIn && model.state !== BatteryControlModel.Discharging, charging: model.state === BatteryControlModel.Charging,
        full: model.state === BatteryControlModel.FullyCharged || model.pluggedIn && model.percent >= 100,
        minutes: Math.round(Number(model.smoothedRemainingMsec || model.remainingMsec || 0)/60000), stopsAt: model.chargeStopThreshold})
    property BatteryControlModel model: BatteryControlModel {}
    function collect() {
        const list = []
        for (let i = 0; i < rows.count; i++) {
            const m = rows.objectAt(i)?.model
            if (!m) continue
            const type = String(m.Type).toLowerCase()
            if (m.IsPowerSupply && type === "battery") continue // the laptop's own, which has its own entry
            list.push({name: String(m.PrettyName || m.Type || "Device"), percent: m.Percent ?? -1,
                kind: /keyboard|keypad|number pad/.test(type+" "+String(m.PrettyName).toLowerCase()) ? "keyboard" : /mouse|touchpad/.test(type) ? "mouse" : /head|audio|speaker/.test(type) ? "headset" : /phone/.test(type) ? "phone" : "other",
                charging: m.ChargeState === BatteryControlModel.Charging, full: m.ChargeState === BatteryControlModel.FullyCharged})
        }
        if (JSON.stringify(list) === JSON.stringify(system)) return
        const state = l => JSON.stringify(l.map(b => [b.name,b.charging,b.full]))
        const other = state(list) !== state(system)
        system = list
        if (other) changed()
    }
    property Instantiator rows: Instantiator {
        model: power.model
        delegate: QtObject {
            required property var model
            readonly property string all: [model.PrettyName,model.Percent,model.ChargeState,model.Type].join("|")
            onAllChanged: Qt.callLater(power.collect)
        }
        onObjectAdded: Qt.callLater(power.collect)
        onObjectRemoved: Qt.callLater(power.collect)
    }
}
