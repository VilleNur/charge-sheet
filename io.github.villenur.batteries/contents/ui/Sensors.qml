import QtQuick
import org.kde.ksysguard.sensors as S
// Reads system info from Plasma's own sensor service: what is chosen for the line, or everything while its details
// are open. SystemLine.qml loads this only while it can be seen. What the computer doesn't tell stays undefined.
Item {
    id: sensors
    property var cfg: ({})
    property bool all: false
    readonly property var values: ({cpu: cpu.value, cpuTemp: cpuTemp.value, clock: clock.value, used: used.value, total: total.value,
        gpu: gpu.value, gpuTemp: gpuTemp.value, video: video.value, videoTotal: videoTotal.value,
        down: down.value, up: up.value, disk: disk.value, uptime: uptime.value})
    readonly property bool hot: cfg.sysLine === 1 // the line shows temperatures instead of loads
    component One: S.Sensor {
        property bool on: sensors.all
        property string from
        sensorId: on ? from : ""
        enabled: on
        updateRateLimit: 2000
    }
    One { id: cpu; on: sensors.all || !!sensors.cfg.sysCpu && !sensors.hot; from: "cpu/all/usage" }
    One { id: cpuTemp; on: sensors.all || !!sensors.cfg.sysCpu && sensors.hot; from: "cpu/all/averageTemperature" }
    One { id: clock; from: "cpu/all/averageFrequency" }
    One { id: used; on: sensors.all || !!sensors.cfg.sysMemory && !sensors.hot; from: "memory/physical/used" }
    One { id: total; on: used.on; from: "memory/physical/total" }
    One { id: down; from: "network/all/download" }
    One { id: up; from: "network/all/upload" }
    One { id: disk; from: "disk/all/usedPercent" }
    One { id: uptime; from: "os/system/uptime" }

    // Of several graphics cards, the one with the most memory: a mix of a card in use and an idle one says little.
    readonly property bool graphics: sensors.all || !!sensors.cfg.sysGpu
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
    readonly property bool found: graphics && (card >= 0 || waited)
    One { id: gpu; on: sensors.found && (sensors.all || !sensors.hot); from: sensors.card >= 0 ? "gpu/gpu"+sensors.card+"/usage" : "gpu/all/usage" }
    One { id: gpuTemp; on: sensors.found && (sensors.all || sensors.hot); from: "gpu/gpu"+Math.max(0, sensors.card)+"/temperature" }
    One { id: video; on: sensors.graphics && sensors.card >= 0 && (sensors.all || !sensors.hot); from: "gpu/gpu"+Math.max(0, sensors.card)+"/usedVram" }
    One { id: videoTotal; on: video.on; from: "gpu/gpu"+Math.max(0, sensors.card)+"/totalVram" }
}
