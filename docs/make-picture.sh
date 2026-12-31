#!/usr/bin/env bash
# Makes docs/light.png and docs/dark.png: the real widget with made-up devices.
# It runs in a copy with its own settings and message bus, so the widget in use isn't touched. Needs plasmawindowed and Breeze.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."
id=io.github.villenur.batteries work=$(mktemp -d); trap 'rm -rf "$work" 2>/dev/null || { sleep 1; rm -rf "$work"; }' EXIT # a program may still be closing
cp -R $id "$work/pkg"; ui=$work/pkg/contents/ui code=$work/pkg/contents/code
cat > "$code/read.py" <<'E'
import json
d=lambda i,m,k,p,o,**x: dict(dict(id=i,model=m,label=m,kind=k,percent=p,approximate=False,online=True,charging=False,full=False,missing=False,barred=False,low=False,hours=-1,order=o,last=0,hide=False),**x)
print(json.dumps([d('m','G502 X','mouse',12,10,low=True,hours=9),d('k','G915 TKL','keyboard',82,20,charging=True,approximate=True)]))
E
cat > "$code/seen.py" <<'E'
print("{\"devices\":[],\"odd\":[]}")
E
cat > "$ui/Power.qml" <<'E'
import QtQml
QtObject { signal changed()
 property var laptop: ({id:"laptop",model:"Laptop",kind:"laptop",percent:64,online:true,missing:false,approximate:false,hours:-1,plugged:false,charging:false,full:false,minutes:310,stopsAt:100})
 property var system: [{name:"Headphones",kind:"headset",percent:55,charging:false,full:false}] }
E
cat > "$ui/Supply.qml" <<'E'
import QtQml
QtObject { property real watts: 6.2; property bool supported: true; property bool limited: true; property int end: 80; property string note: ""; function limit(on) {} }
E
cat > "$ui/Profiles.qml" <<'E'
import QtQml
QtObject { property var profiles: ["power-saver","balanced","performance"]; property string activeProfile: "balanced"; property string degradationReason: ""; function setProfile(p) {} }
E
cat > "$ui/Inhibition.qml" <<'E'
import QtQml
QtObject { property bool isManuallyInhibited: false; property bool isManuallyInhibitedError: false; property var requestedInhibitions: []; function inhibit(r) { isManuallyInhibited = true } function uninhibit() { isManuallyInhibited = false } }
E
cat > "$ui/Microphone.qml" <<'E'
import QtQml
QtObject { property var apps: [{name:"Firefox",muted:false}] }
E
cat > "$ui/Sensors.qml" <<'E'
import QtQuick
Item { property var cfg; property bool all; property var values: ({cpu:12, used:40, total:100, gpu:18, video:30, videoTotal:100}) }
E
# There is no panel here, so the line and its buttons are told to look as they do on one.
swap() { grep -qF "$2" "$ui/$1" || { echo "Not in $1: $2"; exit 1; }; sed -i "s/$2/$3/" "$ui/$1"; }
swap main.qml 'corner: ownPopup && cfg.showButtons' 'corner: true'
swap SystemLine.qml 'place: host.popup ?' 'place: true ?'
swap SystemLine.qml 'onRight: place>0 &&' 'onRight: false \&\&'
cat > "$ui/Camera.qml" <<'E'
import QtQml
QtObject { property var apps: [] }
E
# A window with the panel's part and the pop-up, saved as a picture.
sed -i '0,/^import QtQuick.Layouts$/s//&\nimport QtQuick.Window/; $ d' "$ui/main.qml"
cat >> "$ui/main.qml" <<'E'
    property QtObject shotWindow: Window {
        visible: true; width: shot.width; height: shot.height; color: "transparent"
        Item {
            id: shot
            width: 400; height: col.height+40
            Rectangle { anchors.fill: parent; color: Qt.tint(K.Theme.backgroundColor, "#553daee9") } // or the corners would be black
            Column {
                id: col; x: 20; y: 20; spacing: 14
                Rectangle { width: 360; height: 44; radius: 10; color: K.Theme.backgroundColor; border.color: Qt.alpha(K.Theme.textColor,.2)
                    Loader { id: strip; height: 44; width: item ? item.Layout.minimumWidth : 0; anchors.centerIn: parent; sourceComponent: root.compactRepresentation } }
                Rectangle { width: 360; height: (full.item?.Layout.minimumHeight ?? 300)+16; radius: 10; color: K.Theme.backgroundColor; border.color: Qt.alpha(K.Theme.textColor,.2)
                    Loader { id: full; anchors { fill: parent; margins: 8 } sourceComponent: root.fullRepresentation } }
            }
        }
        Timer { interval: 3500; running: true; onTriggered: { Awake.add(60); later.start() } }
        Timer { id: later; interval: 800; onTriggered: shot.grabToImage(r => { console.warn("SHOT", r.saveToFile(OUT)); Qt.quit() }, Qt.size(shot.width*2, shot.height*2)) }
    }
}
E
shoot() { # name, colours, Plasma style, icons
    local d=$work/$1; mkdir -p "$d"/{config,data/plasma/plasmoids,state,cache}; cp -R "$work/pkg" "$d/data/plasma/plasmoids/$id"
    sed -i "s#OUT)#\"$work/$1.png\")#" "$d/data/plasma/plasmoids/$id/contents/ui/main.qml"
    { cat "/usr/share/color-schemes/$2.colors"; printf '[Icons]\nTheme=%s\n' "$4"; } > "$d/config/kdeglobals"; printf '[Theme]\nname=%s\n' "$3" > "$d/config/plasmarc"
    env -u WAYLAND_DISPLAY -u DISPLAY XDG_CONFIG_HOME="$d/config" XDG_DATA_HOME="$d/data" XDG_STATE_HOME="$d/state" XDG_CACHE_HOME="$d/cache" \
        QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME=kde QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
        timeout 25 dbus-run-session -- plasmawindowed $id > "$d/log" 2>&1 &
    local pid=$!
    for _ in {1..100}; do grep -q 'SHOT true' "$d/log" 2>/dev/null && break; sleep .2; done
    kill $pid 2>/dev/null || true; wait $pid 2>/dev/null || true
    [[ -s $work/$1.png ]] || { echo "No picture ($1):"; tail "$d/log"; return 1; }
}
shoot light BreezeLight breeze-light breeze & a=$!
shoot dark BreezeDark breeze-dark breeze-dark & b=$!
wait $a; wait $b
mv "$work/light.png" "$work/dark.png" docs/
echo "docs/light.png docs/dark.png"
