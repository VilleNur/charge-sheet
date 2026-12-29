import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "io.github.villenur.batteries/contents/ui"
// Started by test_supply.py, against its invented UPower.
Item {
    id: t; property int i: 0; property int bad: 0
    function eq(w, got, want) { const a=JSON.stringify(got), b=JSON.stringify(want); console.log(a===b?"ok":"FAILED", w, a, a===b?"":b); if(a!==b) bad++ }
    function tell(w) { DBus.SystemBus.asyncCall({service:"org.freedesktop.UPower",path:s.path,iface:"test.Fake",member:"Do",arguments:[new DBus.string(w)],signature:"(s)"}) }
    Supply { id: s }
    readonly property var steps: [
        () => { eq("found and read", [s.path.split("/").pop(),s.watts,s.supported,s.limited,s.end], ["battery_macsmc_battery",4.113,true,false,0]); s.limit(true); s.limit(false); eq("shown at once, second press waits", s.limited, true) },
        () => { eq("on", [s.enabled,s.wanted,s.note], [true,null,""]); tell("off") },
        () => { eq("changed elsewhere", s.limited, false); tell("refuse") },
        () => { s.limit(true) },
        () => { eq("refused", [s.limited,s.enabled,s.note], [false,false,"Couldn't change it"]); tell("on") },
        () => { eq("the message goes when it changes", [s.limited,s.note], [true,""]); tell("watts") },
        () => { eq("new watts", s.watts, 5.113); console.log(bad?bad+" failed":"all passed"); Qt.exit(bad?1:0) }]
    Timer { running: true; interval: 500; repeat: true; onTriggered: t.steps[t.i++]() }
}
