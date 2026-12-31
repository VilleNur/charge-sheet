.pragma library
// Calculations without any Plasma parts, so that they can be tested alone (test_widget.qml).
var MINUTE = 60000

function modeName(profile) { return ({"power-saver":"Save","balanced":"Balanced","performance":"Performance"})[profile] ?? profile }
function modeIcon(profile) { return "battery-profile-"+profile.replace("power-saver","powersave")+"-symbolic" }
// "4.1 W", "45 W", or "" when nothing flows
function power(watts) { return watts < 0.05 ? "" : (watts < 9.95 ? watts.toFixed(1) : Math.round(watts))+" W" }
// The laptop battery's line in the pop-up. `supply` is Supply.qml, or null without it.
function laptopStatus(d, supply, showWatts) {
    const watts = showWatts ? power(supply?.watts ?? 0) : "", limited = !!supply?.limited
    const time = d.minutes > 0 ? " · About "+span(d.minutes)+" until " : ""
    if (limited && d.plugged && !d.charging) return "Plugged in · Charge limit is on"
    if (d.full) return "Fully charged"
    // With a limit, the time until 100% says nothing.
    if (d.charging) return "Charging"+(watts ? " with "+watts : "")+(limited ? " up to the limit" : time ? time+"full" : "")
    if (d.plugged) return "Plugged in, not charging"+(d.stopsAt > 0 && d.stopsAt < 100 ? " · Stops at "+d.stopsAt+"%" : "")
    return (d.low ? "Low battery" : "On battery")+(watts ? ", using "+watts : "")+(time ? time+"empty" : "")
}
// "5 h 10 min"
function span(minutes) {
    const m = Math.max(1, Math.round(minutes)), h = Math.floor(m/60)
    return !h ? m+" min" : m%60 ? h+" h "+m%60+" min" : h+" h"
}
// "5:10", for the panel
function shortSpan(minutes) {
    const m = Math.max(0, Math.round(minutes))
    return Math.floor(m/60)+":"+String(m%60).padStart(2,"0")
}
// The next time the clock shows `text` ("23:15", "7.05", "0730"), or 0 if it isn't a time.
function nextTime(text, now) {
    const t = /^\s*(\d{1,2})[:.]?(\d{2})\s*$/.exec(text)
    if (!t || +t[1] > 23 || +t[2] > 59) return 0
    const end = new Date(now)
    end.setHours(+t[1], +t[2], 0, 0)
    if (end.getTime() <= now) end.setDate(end.getDate()+1)
    return end.getTime()
}
// "/opt/brave-origin-bin/brave" -> "Brave", "org.kde.haruna" -> "Haruna"
function programName(app) {
    let n = String(app || "").split("/").pop().replace(/\.desktop$/,"")
    if (/^[a-z]+(\.[\w-]+){2,}$/i.test(n)) n = n.split(".").pop()
    n = n.replace(/[-_]+/g," ").trim()
    return n ? n[0].toUpperCase()+n.slice(1) : "Unknown program"
}
// "/opt/brave-origin-bin/brave" -> "brave-origin": what Brave's icon is called
function spareIcon(app) {
    const m = /^\/opt\/([^/]+)\//.exec(app)
    return m ? m[1].replace(/-bin$/,"") : "application-x-executable"
}
// For controls that can't be told to show plain text: Qt would take a "<" for HTML, and fetch a picture named in it.
function plain(name) { return String(name || "").replace(/</g,"‹") }
// An icon's name or a file on this computer. Kirigami would fetch anything with an address, such as "https:".
function localIcon(icon) { return /^\/?[^:\/][^:]*$/.test(icon || "") ? icon : "" }
// One row for each program that blocks sleep or the screen lock, or isn't allowed to.
// Some give no name. Then the reason they give is all that is known, so it becomes the name. Those with different
// reasons can be different programs. 'about' is what the row says under the name, 'reasons' what Plasma knows it by.
function programs(requests, own) {
    const found = new Map()
    for (const r of requests || []) {
        if (r.reason === own || /(^|[/.])plasmashell$/.test(r.appName)) continue
        const given = r.appName || r.prettyName, reason = String(r.reason || "").trim(), id = given || "\n"+reason // no name has a line break
        const file = String(r.appName).split("/").pop()
        // Steam's overlay runs beside each game, and Godot is what many games are made with.
        const steam = file === "gameoverlayui", godot = !given && /\bgodot\b/i.test(reason)
        if (!found.has(id)) {
            const spare = localIcon(spareIcon(r.appName))
            found.set(id, {app: r.appName, name: steam ? "Steam game" : godot ? "Godot game" : given || !reason ? programName(r.prettyName || r.appName) : reason[0].toUpperCase()+reason.slice(1),
                icon: localIcon(r.icon) || (steam ? "steam" : godot ? "godot" : localIcon(file) || spare), spare: spare,
                about: given || godot || !reason ? null : ["Gives no name"], reasons: [], sleep: false, lock: false, allowed: false})
        }
        const p = found.get(id)
        if (r.reason && !p.reasons.includes(r.reason)) p.reasons.push(r.reason)
        const what = Array.from(r.behaviors || [])
        if (what.includes("sleep")) p.sleep = true
        if (what.includes("idle")) p.lock = true
        if (r.allowed) p.allowed = true
    }
    for (const p of found.values()) p.about = p.about || p.reasons
    return Array.from(found.values()).sort((a,b) => a.name.localeCompare(b.name))
}
function blocks(p) {
    return (p.allowed ? "blocks " : "may not block ") + (p.sleep && p.lock ? "sleep and screen lock" : p.lock ? "screen lock" : "sleep")
}
// Batteries only the system knows. Those that read.py reads itself are left out, or they would show
// twice. Nothing else is: what the user doesn't want is hidden in the options.
// Plasma gives only a name and a type, so a "Pebble" mouse must not hide a "Pebble Keys" keyboard.
function same(b, d) {
    const sure = k => k === "mouse" || k === "keyboard"
    return b.name.toLowerCase().includes(d.model.toLowerCase()) && !(sure(b.kind) && sure(d.kind) && b.kind !== d.kind)
}
function plasmas(d) { return String(d.id).startsWith("system:") }
function others(system, all, rules, low) {
    const own = all.filter(d => !plasmas(d))
    return (system || []).filter(b => !own.some(d => same(b, d))).map(b => {
        const id = "system:"+b.name, rule = rules[id] || {}, limit = rule.low || low
        return {id: id, model: b.name, label: (rule.name || "").trim() || b.name, kind: b.kind, order: rule.order || 30, percent: b.percent || -1, // 0: not known yet
            online: true, missing: false, approximate: false, charging: b.charging, full: b.full, hours: -1,
            low: b.percent > 0 && b.percent <= limit && !b.charging && !b.full, hide: !!rule.hide}
    })
}
// What read.py remembers of them. One without a name can't be recognised again.
function toRemember(system, all) {
    return others(system, all, {}, 15).filter(d => !nameless(d.model))
        .map(d => ({id: d.id, model: d.model, kind: d.kind, percent: d.percent, charging: d.charging, full: d.full}))
}
// Those connected now, with the time left that read.py has learned, and the others with their last level.
function withMemory(system, all, rules, low) {
    const own = all.filter(d => !plasmas(d)), old = all.filter(plasmas), live = others(system, all, rules, low)
    for (const d of live) if (d.percent > 0 && !d.charging && !d.full) d.hours = old.find(o => o.id === d.id)?.hours ?? -1
    return live.concat(old.filter(o => o.missing && o.percent >= 0 && !live.some(d => d.id === o.id) && !own.some(d => same({name: o.model, kind: o.kind}, d))))
}
// Plasma calls a battery without a name "Battery", "Battery 2" and so on.
function nameless(name) { return !name || /^((Unknown )?Battery( \d+)?|Device|Unknown)$/i.test(name) }
// All entries for the record of devices (seen.py). No percentages, or each change would count as news.
function entries(system, all) {
    return others(system, all, {}, 15).concat(all.filter(d => !plasmas(d)))
        .map(d => ({id: d.id, name: d.model, kind: d.kind, level: d.percent >= 0})).sort((a,b) => a.id < b.id ? -1 : 1)
}
// "Battery · No level · 27 Dec 18:39:02 to 18:41:10", or "G502 X · First seen 27 Dec 18:39"
function recordTitle(r) {
    const at = (s, f) => Qt.formatDateTime(new Date(s*1000), f), day = "d MMM HH:mm:ss"
    if (r.until === undefined) return r.name+" · First seen "+at(r.since, "d MMM yyyy HH:mm")
    return r.name+" · "+(r.level ? "No name" : "No level")+" · "+(!r.until ? "Since "+at(r.since, day)
        : at(r.since, day)+" to "+at(r.until, at(r.since, "d MMM") === at(r.until, "d MMM") ? "HH:mm:ss" : day))
}
// Everything about it, for Details. Not for the clipboard: see publicText.
function recordText(r) {
    const lines = [recordTitle(r), r.what || ""]
    if (r.kind && r.kind !== "other") lines.push("Icon in the widget: "+r.kind)
    lines.push("UPower running since: "+(r.started || "unknown"))
    lines.push("All in UPower then: "+(!r.upower ? "no answer" : r.upower.map(d => d.path+" ("+[d.type, d.vendor, d.model, d.percent+"%"].filter(x => x).join(", ")+")").join("; ") || "none"))
    lines.push("In the kernel then: "+(Object.entries(r.kernel || {}).map(([k,v]) => k+(v ? " ("+v+")" : "")).join("; ") || "none"))
    if (r.messages?.length) lines.push("Kernel messages just before:", ...r.messages)
    return lines.join("\n")
}
// "Tablet, USB · First seen 27 Dec 2026 19:00", for people. The level then is in the details.
function recordPlain(r) {
    const at = (s, f) => Qt.formatDateTime(new Date(s*1000), f), name = r.name.toLowerCase(), blank = nameless(r.name)
    const d = (r.upower || []).find(d => blank ? !d.model : d.model && (name.includes(d.model.toLowerCase()) || d.model.toLowerCase().includes(name)))
    if (r.until !== undefined) {
        const s = r.until-r.since
        return (r.level ? "No name" : "No battery level")+(d ? "" : ", and the system didn't know it")+" · "
            +(!r.until ? "since "+at(r.since, "d MMM HH:mm:ss") : at(r.since, "d MMM HH:mm:ss")+", for "+(s < 60 ? s+" s" : span(s/60)))
    }
    const type = !d || d.type === "unknown" ? "Unknown type" : d.type === "gaming input" ? "Game controller" : d.type === "bluetooth" ? "Bluetooth device" : d.type[0].toUpperCase()+d.type.slice(1)
    return [type, d?.type === "bluetooth" ? "" : d?.bus].filter(x => x).join(", ")+" · First seen "+at(r.since, "d MMM yyyy HH:mm")+(r.level ? "" : " · Gave no battery level then")
}
// One record for pasting in public. Only what is picked here is copied: kernel messages, serial numbers, and
// paths and names in the system (which have addresses in them) stay in Details. Device names are copied, and
// some devices have their serial number or address as their name, so those are hidden there too.
function publicText(r) {
    const lines = [recordTitle(r), recordPlain(r).split(" · ")[0], "Read by "+(String(r.id).startsWith("system:") ? "the system" : "the widget itself")]
    if (r.kind && r.kind !== "other") lines.push("Icon in the widget: "+r.kind)
    lines.push("In UPower then: "+(!r.upower ? "no answer" : r.upower.map(d => [d.type, d.bus, d.vendor, d.model || "no name", d.percent+"%"].filter(x => x).join(", ")).join("; ") || "none"))
    lines.push("In the kernel then: "+(Object.values(r.kernel || {}).map(v => v || "no name").join("; ") || "none"))
    let text = lines.join("\n")
    for (const d of r.upower || []) if (String(d.serial || "").length > 3) text = text.split(d.serial).join("(hidden)")
    return text.replace(/(?:[0-9a-f]{2}[:_-]){5}[0-9a-f]{2}/gi, "(address)")
}
// Everything for the clipboard, with an end line, so that it is clear nothing is missing.
function copyText(log) {
    const count = (n, one, many) => n+" "+(n === 1 ? one : many)
    const part = (title, list) => [title.toUpperCase()].concat(list.length ? list.map(publicText) : ["None"])
    return part("Devices", log.devices).concat(part("Without a name or level", log.odd),
        "End of list: "+count(log.devices.length, "device", "devices")+", "+count(log.odd.length, "entry", "entries")+" without a name or level. Kernel messages and serial numbers are not copied").join("\n\n")
}
function lowest(list) {
    const known = list.filter(d => d.percent >= 0), online = known.filter(d => d.online)
    return (online.length ? online : known).reduce((a,b) => !a || b.percent < a.percent ? b : a, null) || list[0] || null
}
// What can be chosen as the main battery: [{text, value}]. A hidden one isn't in the panel, so it isn't here either.
function mainChoices(list, rules) {
    const shown = list.filter(b => !rules[b.id]?.hide), laptop = shown.some(b => b.id === "laptop")
    // Without a laptop's battery these three are the same.
    return (laptop ? [{text:"The laptop, else the lowest device",value:"auto"},{text:"The laptop",value:"laptop"},{text:"The lowest device, not the laptop",value:"lowest"}]
                   : [{text:"The lowest device",value:"auto"}])
        .concat(shown.filter(b => b.id !== "laptop").map(b => ({text: plain((rules[b.id]?.name || "").trim() || b.model), value: b.id})))
}
// What the panel shows: the main battery last, next to its place without the others.
function panel(list, main, mode) {
    const laptop = list.find(d => d.kind === "laptop"), devices = list.filter(d => d.kind !== "laptop")
    const first = main === "lowest" ? lowest(devices) || laptop
        : list.find(d => d.id === main) || laptop || lowest(devices)
    if (!first) return []
    return list.filter(d => d !== first && (mode === 1 || mode === 0 && d.low)).concat([first])
}

// Hides Plasma's hover box at once. By itself it stays for 0.2 s after a click and covers the pop-up.
// The box belongs to an item around the widget, in the panel or in the tray.
function hideHoverBox(item) {
    for (let p = item.parent; p; p = p.parent)
        if (typeof p.hideImmediately === "function")
            p.hideImmediately();
}

function systemChosen(cfg) { return !!(cfg.sysCpu || cfg.sysGpu || cfg.sysMemory && cfg.sysLine !== 1) } // memory has no temperature
// "25", "7.4": in GiB, as System Monitor counts it
function gib(bytes) { const g = bytes/2**30; return g < 9.95 ? g.toFixed(1) : String(Math.round(g)) }
// "0 KiB/s", "80 KiB/s", "1.2 MiB/s"
function speed(bytes) {
    const k = Math.max(0, bytes)/1024
    return k < 999.5 ? Math.round(k)+" KiB/s" : (k/1024 < 9.95 ? (k/1024).toFixed(1) : Math.round(k/1024))+" MiB/s"
}
// "25 min", "3 h 5 min", "2 days 4 h"
function upFor(seconds) {
    const h = Math.floor(seconds/3600), d = Math.floor(h/24)
    return !d ? span(Math.floor(seconds/60)) : d+(d === 1 ? " day" : " days")+(h%24 ? " "+h%24+" h" : "")
}
function known(x) { return typeof x === "number" && isFinite(x) }
function percent(x) { return known(x) ? Math.round(x)+"%" : "" }
function part(used, total) { return known(used) && known(total) && total > 0 ? 100*used/total : NaN }
// No sensor gives 0 °C for a part that is in use; some give it when they can't read it.
function degrees(x) { return known(x) && x > 0 ? Math.round(x)+" °C" : "" }
function share(used, total) { return known(used) && known(total) && total > 0 ? gib(used)+" of "+gib(total)+" GiB" : "" }
// The line shows how busy or full things are, ["CPU 12%", "RAM 40%", "GPU 18%", "VRAM 30%"], or with sysLine 1 how hot
// they are, ["CPU 50 °C", "GPU 53 °C"]. Only what is chosen and what the computer tells. Short enough for one row also
// at 100%, so the pop-up keeps its height.
function systemParts(v, cfg) {
    const hot = cfg.sysLine === 1
    return [["CPU", cfg.sysCpu ? hot ? degrees(v.cpuTemp) : percent(v.cpu) : ""],
        ["RAM", cfg.sysMemory && !hot ? percent(part(v.used, v.total)) : ""],
        ["GPU", cfg.sysGpu ? hot ? degrees(v.gpuTemp) : percent(v.gpu) : ""],
        ["VRAM", cfg.sysGpu && !hot ? percent(part(v.video, v.videoTotal)) : ""]].filter(p => p[1]).map(p => p.join(" "))
}
// The details show the rest, [["Processor", "50 °C · 4.3 GHz"], …]: a load or temperature only if it isn't on the line.
// Always every row, with "" for what the computer doesn't tell.
function systemRows(v, cfg) {
    const row = list => list.filter(x => x).join(" · "), hot = cfg.sysLine === 1
    const load = (chosen, x) => chosen && !hot ? "" : percent(x), heat = (chosen, x) => chosen && hot ? "" : degrees(x)
    return [["Processor", row([load(cfg.sysCpu, v.cpu), heat(cfg.sysCpu, v.cpuTemp), known(v.clock) && v.clock > 0 ? (v.clock/1000).toFixed(1)+" GHz" : ""])],
        ["Memory", row([load(cfg.sysMemory, part(v.used, v.total)), share(v.used, v.total)])],
        ["Graphics card", row([load(cfg.sysGpu, v.gpu), heat(cfg.sysGpu, v.gpuTemp)])],
        ["Video memory", row([load(cfg.sysGpu, part(v.video, v.videoTotal)), share(v.video, v.videoTotal)])],
        ["Network", known(v.down) && known(v.up) ? "↓ "+speed(v.down)+"  ↑ "+speed(v.up) : ""],
        ["All disks", known(v.disk) ? Math.round(v.disk)+"% full" : ""],
        ["Running for", known(v.uptime) && v.uptime > 0 ? upFor(v.uptime) : ""]]
}
// {Processor: "50 °C", …} of the rows that have a value, on top of what was there
function rowTexts(rows, before) { const all = Object.assign({}, before); for (const r of rows) if (r[1]) all[r[0]] = r[1]; return all }
// The rows to show. A value that hasn't come yet has its place already, with its last text or "…", so that the box
// doesn't grow while values come. What the computer turned out not to tell is in 'gone' and is left out.
function steadyRows(now, last, gone) {
    return now.filter(r => r[1] || !gone.includes(r[0])).map(r => [r[0], r[1] || last[r[0]] || "…"])
}

// The batteries in the order they have in the widget, for the settings.
function inOrder(list, rules) {
    const at = b => rules[b.id]?.order || b.order, name = b => (rules[b.id]?.name || "").trim() || b.model
    return list.slice().sort((a,b) => at(a)-at(b) || name(a).localeCompare(name(b)))
}
// New rules with this one a step up (-1) or down (1). All get a number, as many have the same one from the start.
function moved(list, rules, id, step) {
    const ids = inOrder(list, rules).map(b => b.id), i = ids.indexOf(id), to = i+step, next = Object.assign({}, rules)
    if (i < 0 || to < 0 || to >= ids.length) return next
    ids.splice(to, 0, ids.splice(i, 1)[0])
    ids.forEach((key, n) => next[key] = Object.assign({}, next[key], {order: n+1}))
    return next
}

// The parts of the pop-up from the top. Each one once, whatever is saved.
function partOrder(text) {
    const all = ["system","batteries","power","awake","programs"], saved = String(text || "").split(",").filter((p, i, l) => all.includes(p) && l.indexOf(p) === i)
    return saved.concat(all.filter(p => !saved.includes(p)))
}
function partMoved(text, part, step) {
    const list = partOrder(text), i = list.indexOf(part), to = i+step
    if (i >= 0 && to >= 0 && to < list.length) list.splice(to, 0, list.splice(i, 1)[0])
    return list.join(",")
}
