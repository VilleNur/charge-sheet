import QtQuick
import "logic.js" as Logic
// Every battery there is, for the settings pages.
Item {
    id: choices
    readonly property alias store: devices
    readonly property var batteries: {
        const b = power.item?.laptop, laptop = b ? [Object.assign({}, b, {order: 1})] : []
        return laptop.concat(devices.all, devices.updated ? Logic.others(power.item?.system, devices.all, {}, 0) : [])
    }
    Devices { id: devices }
    Loader { id: power; source: "Power.qml" }
}
