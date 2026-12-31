import QtQuick
import "io.github.villenur.batteries/contents/ui"
import "io.github.villenur.batteries/contents/ui/logic.js" as Logic
// Tests for logic.js and Awake.qml, with a stand-in for Plasma, so nothing is really blocked.
// Run: QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen qml6 test_widget.qml ; it ends with "all passed".
Item {
    id: t
    property int bad: 0
    property int done: 0
    function eq(got, want, what) { done++; const a = JSON.stringify(got), b = JSON.stringify(want); if (a !== b) { bad++; console.log("FAILED", what, "\n  got ", a, "\n  want", b) } }
    component Plasma: QtObject {
        id: plasma
        property bool isManuallyInhibited: false
        property bool isManuallyInhibitedError: false
        property var requestedInhibitions: []
        property var calls: []
        property bool broken: false
        property bool silent: false
        property var queue: []
        function inhibit(reason) { calls.push("on"); if (!silent) { queue.push(true); later.start() } }
        function uninhibit() { calls.push("off"); queue.push(false); later.start() }
        function setInhibitionAllowed(app, reason, allowed) { calls.push([app,reason,allowed]) }
        property Timer later: Timer { interval: 40; onTriggered: { const v = plasma.queue.shift(); if (v && plasma.broken) plasma.isManuallyInhibitedError = true; else plasma.isManuallyInhibited = v; if (plasma.queue.length) start() } }
    }
    Plasma { id: plasma }
    property var steps: []
    function next() { if (!steps.length) { console.log(bad ? bad+" of "+done+" failed" : "all passed: "+done); Qt.exit(bad ? 1 : 0); return } const s = steps.shift(); wait.interval = s[0]; wait.start(); run = s[1] }
    property var run
    Timer { id: wait; onTriggered: { t.run(); t.next() } }
    function calculations() {
        const G = 2**30, every = {sysCpu:true,sysMemory:true,sysGpu:true}, sysAll = {cpu:12.4,cpuTemp:49.6,clock:4308.3,used:24.9*G,total:61.9*G,gpu:18,gpuTemp:53,video:4.83*G,videoTotal:16*G,down:1.25*2**20,up:80*1024,disk:40.6,uptime:91593}
        eq(Logic.systemParts(sysAll,every), ["CPU 12%","RAM 40%","GPU 18%","VRAM 30%"], "system info")
        eq(Logic.systemParts(sysAll,{sysGpu:true}), ["GPU 18%","VRAM 30%"], "only what is chosen")
        eq(Logic.systemParts({cpu:0,used:G,total:0,gpu:undefined,video:null,videoTotal:G},every), ["CPU 0%"], "what isn't known is left out")
        const more = ["Memory: 25 of 62 GiB","Graphics card: 53 °C","Video memory: 4.8 of 16 GiB","Network: ↓ 1.3 MiB/s  ↑ 80 KiB/s","All disks: 41% full","Running for: 1 day 1 h"], sysText = cfg => Logic.systemRows(sysAll,cfg).map(r => r.join(": "))
        eq(sysText(every), ["Processor: 50 °C · 4.3 GHz"].concat(more), "the details, without what the line shows")
        eq(sysText({sysGpu:true}).slice(0,2), ["Processor: 12% · 50 °C · 4.3 GHz","Memory: 40% · 25 of 62 GiB"], "loads that aren't on the line")
        const heat = Object.assign({sysLine:1},every)
        eq(Logic.systemParts(sysAll,heat), ["CPU 50 °C","GPU 53 °C"], "temperatures on the line")
        eq(sysText(heat).slice(0,4), ["Processor: 12% · 4.3 GHz","Memory: 40% · 25 of 62 GiB","Graphics card: 18%","Video memory: 30% · 4.8 of 16 GiB"], "then the loads are in the details")
        eq([every,{sysMemory:true},{sysLine:1,sysMemory:true},{sysLine:1,sysGpu:true},{}].map(Logic.systemChosen), [true,true,false,true,false], "memory has no temperature")
        eq(Logic.systemRows({cpu:3,cpuTemp:0,clock:0,gpuTemp:null,down:"",up:NaN,video:G,uptime:0},{}), [["Processor","3%"],["Memory",""],["Graphics card",""],["Video memory",""],["Network",""],["All disks",""],["Running for",""]], "every row, also what isn't known")
        const come = [["Processor","3%"],["Memory",""],["Network",""],["All disks","41% full"]]
        eq(Logic.steadyRows(come, {Memory:"19 of 62 GiB"}, []), [["Processor","3%"],["Memory","19 of 62 GiB"],["Network","…"],["All disks","41% full"]], "a row has its place before its value")
        eq(Logic.steadyRows(come, {Memory:"19 of 62 GiB"}, ["Memory","Network","All disks"]), [["Processor","3%"],["All disks","41% full"]], "what isn't told is left out")
        eq([59,1500,11100,172800,187200].map(Logic.upFor), ["1 min","25 min","3 h 5 min","2 days","2 days 4 h"], "running for")
        eq([Logic.systemChosen({}),Logic.systemChosen({showSystem:true}),Logic.systemChosen({sysGpu:true})], [false,false,true], "nothing chosen")
        const usual = "system,batteries,power,awake,programs"
        eq(["","awake,system,awake,nonsense"].map(Logic.partOrder).map(String), [usual,"awake,system,batteries,power,programs"], "parts of the pop-up, each once")
        eq([Logic.partMoved("","batteries",-1),Logic.partMoved("","system",-1),Logic.partMoved("","programs",1),Logic.partMoved("","gone",1)], ["batteries,system,power,awake,programs",usual,usual,usual], "moving a part")
        const four = [{id:"laptop",model:"Laptop",order:1},{id:"m",model:"Mouse",order:10},{id:"b",model:"Tablet",order:30},{id:"a",model:"Pen",order:30}], places = r => Logic.inOrder(four,r).map(b => b.id).join(" ")
        eq([places({}),places({a:{name:"Zed"}}),places({b:{order:5}})], ["laptop m a b","laptop m b a","laptop b m a"], "order in the settings")
        const choose = r => Logic.mainChoices(four,r).map(m => m.value+": "+m.text)
        eq(choose({m:{name:" <b>Zip "},a:{hide:true}}), ["auto: The laptop, else the lowest device","laptop: The laptop","lowest: The lowest device, not the laptop","m: ‹b>Zip","b: Tablet"], "choices for the main battery: own names, nothing hidden")
        eq(choose({laptop:{hide:true},m:{hide:true}}), ["auto: The lowest device","b: Tablet","a: Pen"], "a hidden laptop is no choice either")
        const higher = Logic.moved(four,{b:{name:"Pad",hide:true}},"b",-1)
        eq([places(higher),higher.b,places(Logic.moved(four,higher,"laptop",1))], ["laptop b m a",{name:"Pad",hide:true,order:2},"b laptop m a"], "one step up or down")
        eq([places(Logic.moved(four,{},"laptop",-1)),places(Logic.moved(four,{},"b",1)),places(Logic.moved(four,{},"gone",1))], ["laptop m a b","laptop m a b","laptop m a b"], "not past the ends")
        eq([0,999*1024,1000*1024,20*2**20].map(Logic.speed).concat([7.44*G,9.96*G].map(Logic.gib)), ["0 KiB/s","999 KiB/s","1.0 MiB/s","20 MiB/s","7.4","10"], "sizes")
        let hidden = 0
        const box = parent => ({parent, hideImmediately: () => hidden++})
        Logic.hideHoverBox({parent:{parent:box({parent:box(null)})}}); Logic.hideHoverBox({parent:null})
        eq(hidden, 2, "hover boxes around the widget")
        const at = (h,m,d=27) => new Date(2026,11,d,h,m).getTime(), now = at(20,30)
        eq(["23:15","7.05","0730","20:30","24:00","9:7","x",""].map(s => Logic.nextTime(s,now)), [at(23,15),at(7,5,28),at(7,30,28),at(20,30,28),0,0,0,0], "typed times")
        eq(["power-saver","balanced","performance"].map(m => [Logic.modeName(m),Logic.modeIcon(m)]), [["Save","battery-profile-powersave-symbolic"],["Balanced","battery-profile-balanced-symbolic"],["Performance","battery-profile-performance-symbolic"]], "power modes")
        eq([0,0.04,0.5,4.113,9.94,9.96,45.4].map(Logic.power), ["","","0.5 W","4.1 W","9.9 W","10 W","45 W"], "watts")
        const lt = (more, supply, show=true) => Logic.laptopStatus(Object.assign({percent:80,minutes:130,plugged:false,charging:false,full:false,low:false,stopsAt:100}, more), supply, show), use = {watts:4.113,limited:false}, lim = {watts:45,limited:true}
        eq([lt({},use),lt({},use,false),lt({low:true},null),lt({minutes:0},{watts:0})], ["On battery, using 4.1 W · About 2 h 10 min until empty","On battery · About 2 h 10 min until empty","Low battery · About 2 h 10 min until empty","On battery"], "on battery")
        eq([lt({plugged:true,charging:true},{watts:45}),lt({plugged:true,charging:true},lim),lt({plugged:true},lim),lt({plugged:true,full:true},lim),lt({plugged:true,full:true},use),lt({plugged:true,stopsAt:80},use)],
            ["Charging with 45 W · About 2 h 10 min until full","Charging with 45 W up to the limit","Plugged in · Charge limit is on","Plugged in · Charge limit is on","Fully charged","Plugged in, not charging · Stops at 80%"], "on the charger")
        eq([1,59,60,130,0].map(Logic.span), ["1 min","59 min","1 h","2 h 10 min","1 min"], "span")
        eq([80,5,600].map(Logic.shortSpan), ["1:20","0:05","10:00"], "short span")
        eq(["/opt/brave-origin-bin/brave","/usr/lib/claude-desktop/claude-desktop","org.kde.haruna","firefox.desktop",""].map(Logic.programName), ["Brave","Claude desktop","Haruna","Firefox","Unknown program"], "names")
        eq(["/opt/brave-origin-bin/brave","/usr/bin/x"].map(Logic.spareIcon), ["brave-origin","application-x-executable"], "icons")
        const req = (appName,reason,behaviors,allowed=true) => ({appName,prettyName:appName,icon:"",reason,behaviors,active:allowed,allowed})
        const p = Logic.programs([req("/o/brave","Video",["idle"]),req("/o/brave","Audio",["sleep"]),req("/o/brave","Audio",["sleep"]),req("","own",["sleep"]),req("/usr/bin/plasmashell","x",["sleep"]),req("zoom","Call",["sleep"],false)],"own")
        const nameless = Logic.programs([req("","Running Godot Engine Project",["idle"]),req("","playing audio",["sleep"]),req("","",["sleep"]),req("gameoverlayui","Playing a game",["idle"])],"own")
        eq(nameless.map(x => [x.name,x.about,x.reasons,x.icon]), [["Godot game",["Running Godot Engine Project"],["Running Godot Engine Project"],"godot"],["Playing audio",["Gives no name"],["playing audio"],"application-x-executable"],
            ["Steam game",["Playing a game"],["Playing a game"],"steam"],["Unknown program",[],[],"application-x-executable"]], "programs without a name")
        eq(p.map(x => [x.name,x.reasons,Logic.blocks(x)]), [["Brave",["Video","Audio"],"blocks sleep and screen lock"],["Zoom",["Call"],"may not block sleep"]], "programs")
        const sys = [["Logitech G502 X LS","mouse",77],["Wacom Intuos Pro M Pen","other",100],["Microsoft Number Pad","keyboard",12],["Logi Pebble","mouse",100]].map(([name,kind,percent]) => ({name,kind,percent,charging:false,full:false}))
        const own = [{model:"G502 X"},{model:"Pebble",hide:true}]
        const kept = (name,more) => Object.assign({id:"system:"+name,model:name,label:name,kind:"other",percent:40,hours:-1,online:false,missing:true},more)
        const all = own.concat([kept("Wacom Intuos Pro M Pen",{hours:7,missing:false,online:true}),kept("Pad"),kept("Never read",{percent:-1}),kept("Logitech G502 X LS",{kind:"mouse"})])
        eq(Logic.withMemory(sys,all,{},15).map(d => [d.label,d.percent,d.hours,!!d.missing]), [["Wacom Intuos Pro M Pen",100,7,false],["Microsoft Number Pad",12,-1,false],["Pad",40,-1,true]], "remembered devices")
        eq(Logic.withMemory([Object.assign({},sys[1],{charging:true})],all,{},15)[0].hours, -1, "no time left while charging")
        eq(Logic.toRemember(sys.concat([{name:"Battery 2",kind:"other",percent:5}]),all).map(d => d.model), ["Wacom Intuos Pro M Pen","Microsoft Number Pad"], "what to remember")
        eq(Logic.entries([],all.concat([{id:"a",model:"G5",kind:"mouse",percent:1}])).map(d => d.id).filter(i => i), ["a"], "a remembered device isn't seen again")
        eq(Logic.others(sys,own,{},15).map(d => [d.label,d.low]), [["Wacom Intuos Pro M Pen",false],["Microsoft Number Pad",true]], "other brands")
        eq(Logic.others(sys,own,{"system:Wacom Intuos Pro M Pen":{hide:true}},15).map(d => d.hide), [true,false], "hidden in the options")
        eq(Logic.others([{name:"Pad",kind:"other",percent:0,charging:false,full:false}],[],{},15).map(d => [d.percent,d.low]), [[-1,false]], "0% means unknown")
        eq(Logic.entries([{name:"Battery",kind:"other",percent:0},{name:"Pad",kind:"other",percent:60},{name:"Wacom Pen",kind:"other",percent:9}],[{id:"a",model:"G502 X",kind:"mouse",percent:76}]).map(d => [d.id,d.level]), [["a",true],["system:Battery",false],["system:Pad",true],["system:Wacom Pen",true]], "entries for the record")
        eq([Logic.recordTitle({name:"Pad",since:at(18,39)/1000}),Logic.recordTitle({name:"Battery",level:false,since:at(18,39)/1000,until:at(18,41)/1000})], ["Pad · First seen 27 Dec 2026 18:39","Battery · No level · 27 Dec 18:39:00 to 18:41:00"], "record titles")
        eq(Logic.copyText({devices:[{name:"Pad",since:at(18,39)/1000,what:"x"}],odd:[]}).split("\n\n").map(s => s.split("\n")[0]), ["DEVICES","Pad · First seen 27 Dec 2026 18:39","WITHOUT A NAME OR LEVEL","None","End of list: 1 device, 0 entries without a name or level. Kernel messages and serial numbers are not copied"], "copied text")
        const secret = {name:"Phone",since:at(18,39)/1000,what:"In UPower: phone_dev_AA_BB_CC_DD_EE_FF, type phone, Phone, serial aa:bb:cc:dd:ee:ff, from /org/bluez/hci0/dev_AA_BB_CC_DD_EE_FF, level 5%",
            upower:[{path:"mouse_1A2B-3C",type:"mouse",vendor:"",model:"M",serial:"1A2B-3C",percent:5},{path:"p7",type:"pen",vendor:"",model:"Pen 7",serial:"7",percent:7}], kernel:{"hid-aa:bb:cc:dd:ee:ff-battery":"Phone"},
            messages:["Dec 27 18:39:00 my-pc kernel: usb 1-2: SerialNumber: XYZ 9","Serial Number: DEMO-9461","BT=0212345678AB","hostname=sample-host"]}
        const told = Logic.copyText({devices:[secret],odd:[Object.assign({},secret,{name:"aa:bb:cc:dd:ee:ff",level:false,until:0})]})
        eq(["AA_BB","aa:bb","1A2B-3C","my-pc","XYZ","DEMO","0212","sample-host","kernel:","dev_","hci0"].filter(s => told.includes(s)), [], "nothing private is copied")
        eq(["Phone · First seen","mouse, M, 5%","pen, Pen 7, 7%","In the kernel then: Phone","(address) · No level"].filter(s => !told.includes(s)), [], "the rest is")
        eq(Logic.recordText(secret).includes("DEMO-9461"), true, "Details has it all")
        eq(["<img src=\"http://x/y\">Pad","Pad",undefined].map(Logic.plain), ["‹img src=\"http://x/y\">Pad","Pad",""], "names are no HTML")
        eq(["firefox","org.kde.haruna","/opt/x/icon.png","https://x/y.png","//x/y.png","file:///x","image://x/y","",undefined].map(Logic.localIcon), ["firefox","org.kde.haruna","/opt/x/icon.png","","","","","",""], "icons only from this computer")
        eq(Logic.programs([Object.assign(req("/usr/bin/vlc","Video",["sleep"]),{icon:"http://x/y.png"})],"own").map(x => x.icon), ["vlc"], "a program's icon")
        eq(Logic.others([{name:"Pebble Keys 2 K380s",kind:"keyboard",percent:50},{name:"Logi Pebble",kind:"mouse",percent:50}],[{model:"Pebble",kind:"mouse"}],{},15).map(d => d.model), ["Pebble Keys 2 K380s"], "a mouse doesn't hide a keyboard")
        const up = [{type:"tablet",model:"Wacom Pen",bus:"USB",percent:100},{type:"bluetooth",model:"LE Pad",bus:"Bluetooth",percent:0},{type:"mouse",model:"Logitech G502 X LS",percent:76.4}], seen = (name,level,more) => Logic.recordPlain(Object.assign({name,level,since:at(19,0)/1000,upower:up},more))
        eq([seen("Wacom Pen",true),seen("LE Pad",false),seen("G502 X",true),seen("LE Pad",false,{until:at(19,0)/1000+20}),seen("Battery",false,{until:at(19,5)/1000})],
            ["Tablet, USB · First seen 27 Dec 2026 19:00","Bluetooth device · First seen 27 Dec 2026 19:00 · Gave no battery level then","Mouse · First seen 27 Dec 2026 19:00","No battery level · 27 Dec 19:00:00, for 20 s","No battery level, and the system didn't know it · 27 Dec 19:00:00, for 5 min"], "plain words")
        eq(Logic.others(sys,own,{"system:Microsoft Number Pad":{name:"Pad",low:5}},15).map(d => [d.label,d.low]), [["Wacom Intuos Pro M Pen",false],["Pad",false]], "rules")
        const d = (id,percent,more) => Object.assign({id,kind:"mouse",percent,online:true,low:false},more), lap = d("laptop",64,{kind:"laptop"}), m = d("m",10,{low:true}), k = d("k",50), off = d("o",3,{online:false})
        const ids = (...a) => Logic.panel(...a).map(x => x.id)
        eq([ids([lap,m,k],"auto",0),ids([lap,m,k],"auto",1),ids([lap,m,k],"auto",2),ids([lap,k],"auto",0)], [["m","laptop"],["m","k","laptop"],["laptop"],["laptop"]], "laptop panel")
        eq([ids([m,k,off],"auto",0),ids([m,k],"k",0),ids([m,k],"gone",2),ids([lap,m,k],"lowest",2),ids([off],"auto",0),ids([],"auto",0)], [["m"],["m","k"],["m"],["m"],["o"],[]], "desktop panel")
    }
    Component.onCompleted: {
        calculations()
        eq(Awake.available, true, "Plasma's real module loads")
        Awake.control = plasma
        const near = (want, what) => eq(Math.abs((Awake.until-Date.now())/60000-want) < 0.05, true, what+" "+(Awake.until-Date.now())/60000)
        const start = () => plasma.calls = []
        steps = [
            [1, () => { start(); Awake.add(60); Awake.add(60); Awake.add(10); eq([Awake.on,plasma.calls], [true,["on"]], "three quick presses, one request"); near(130, "2 h 10 min") }],
            [150, () => { eq([Awake.active,Awake.left], [true,130], "blocked"); Awake.add(60); near(190, "one more"); Awake.start(0); eq([Awake.on,Awake.until,Awake.left], [true,0,0], "without end"); Awake.add(60); near(60, "from no end to one hour") }],
            [1, () => { Awake.add(5000); near(1440, "24 h at most"); Awake.stop(); eq([Awake.on,Awake.until], [false,0], "off at once") }],
            [150, () => { eq([Awake.active,plasma.calls], [false,["on","off"]], "released"); start(); Awake.start(0); Awake.stop() }],
            [250, () => { eq([Awake.active,Awake.on,plasma.calls], [false,false,["on","off"]], "off before the answer"); start(); Awake.start(0) }],
            [150, () => { Awake.stop(); Awake.add(10); eq(Awake.on, true, "on again at once") }],
            [250, () => { eq([Awake.active,Awake.on,plasma.calls], [true,true,["on","off","on"]], "really on again"); near(10, "with its time"); Awake.start(Date.now()+300) }],
            [700, () => { eq([Awake.on,Awake.active], [false,false], "ends by itself"); start(); plasma.isManuallyInhibited = true; eq([Awake.on,Awake.until], [true,0], "turned on by Plasma's own icon"); Awake.add(10); plasma.isManuallyInhibited = false; eq([Awake.on,Awake.until], [false,0], "and off there") }],
            [1, () => { plasma.broken = true; Awake.add(10) }],
            [150, () => { eq([Awake.on,Awake.until,Awake.note], [false,0,"Plasma couldn't change it"], "refused"); plasma.broken = false; Awake.add(10); eq(Awake.note, "", "tried again") }],
            [150, () => { eq([Awake.on,Awake.active], [true,true], "works after a failure"); Awake.stop("Ended, as the battery is at 20%"); eq(Awake.note, "Ended, as the battery is at 20%", "why") }],
            [150, () => { eq(Awake.active, false, "ended"); plasma.silent = true; Awake.add(10) }],
            [5300, () => { eq([Awake.on,Awake.until,Awake.note], [false,0,"Plasma didn't answer"], "no answer"); start(); Awake.allow({app:"a",reasons:["x","y"]}, false); eq(plasma.calls, [["a","x",false],["a","y",false]], "don't allow")
                start(); plasma.silent = false; plasma.isManuallyInhibited = true }], // the answer comes after all
            [150, () => { eq([Awake.on,Awake.active,plasma.calls], [false,false,["off"]], "a late answer is not kept"); plasma.silent = true; Awake.add(10) }],
            [5300, () => { start(); plasma.silent = false; Awake.add(10); eq(plasma.calls, ["on"], "asks again after no answer") }],
            [150, () => { eq([Awake.on,Awake.active], [true,true], "and works"); near(10, "with its time") }]
        ]
        next()
    }
}
