import QtQuick
import org.kde.ksysguard.sensors as S
// Reads the system info that is chosen, from Plasma's own sensor service. SystemLine.qml loads this only
// while the line can be seen. A value that the computer doesn't tell stays undefined.
Item {
    id: sensors
    property var cfg: ({})
    readonly property var values: ({cpu: cpu.value, cpuTemp: cpuTemp.value, used: used.value, total: total.value,
        gpu: gpu.value, gpuTemp: gpuTemp.value, down: down.value, up: up.value, disk: disk.value})
    component One: S.Sensor {
        property bool on: false
        property string from
        sensorId: on ? from : ""
        enabled: on
        updateRateLimit: 2000
    }
    One { id: cpu; on: !!sensors.cfg.sysCpu; from: "cpu/all/usage" }
    One { id: cpuTemp; on: !!sensors.cfg.sysCpuTemp; from: "cpu/all/averageTemperature" }
    One { id: used; on: !!sensors.cfg.sysMemory; from: "memory/physical/used" }
    One { id: total; on: !!sensors.cfg.sysMemory; from: "memory/physical/total" }
    One { id: down; on: !!sensors.cfg.sysNetwork; from: "network/all/download" }
    One { id: up; on: !!sensors.cfg.sysNetwork; from: "network/all/upload" }
    One { id: disk; on: !!sensors.cfg.sysDisk; from: "disk/all/usedPercent" }

    // Of several graphics cards, the one with the most memory: a mix of a card in use and an idle one says little.
    readonly property bool graphics: !!sensors.cfg.sysGpu || !!sensors.cfg.sysGpuTemp
    property bool waited: false
    Timer { interval: 1500; running: true; onTriggered: sensors.waited = true }
    One { id: card0; on: sensors.graphics; from: "gpu/gpu0/totalVram" }
    One { id: card1; on: sensors.graphics; from: "gpu/gpu1/totalVram" }
    One { id: card2; on: sensors.graphics; from: "gpu/gpu2/totalVram" }
    readonly property int card: {
        const sizes = [card0.value, card1.value, card2.value].map(v => Number(v) || 0), most = Math.max(...sizes)
        return most > 0 ? sizes.indexOf(most) : -1
    }
    // Some don't tell their memory. Then all of them together, which is mostly the only one.
    One { id: gpu; on: !!sensors.cfg.sysGpu && (sensors.card >= 0 || sensors.waited); from: sensors.card >= 0 ? "gpu/gpu"+sensors.card+"/usage" : "gpu/all/usage" }
    One { id: gpuTemp; on: !!sensors.cfg.sysGpuTemp && (sensors.card >= 0 || sensors.waited); from: "gpu/gpu"+Math.max(0, sensors.card)+"/temperature" }
}
