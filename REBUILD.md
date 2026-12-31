# Rebuilding Charge Sheet, the battery widget

What it is for and why it is made this way, so it can be written again. `README.md` says how to install and use it. Version 4 is the first one meant for others.

## Goal

A panel widget that says which battery needs attention and nothing else until asked.

## What was asked for

- The panel stays small: one main battery (the laptop's own, else the lowest device), others only when low, and icons only while something is in use. The rest is in the pop-up.
- Level and time left for Logitech keyboards and mice, also right while charging.
- It shows when a program uses the microphone or camera.
- Keep awake, power mode, system info, and on a laptop the power use and charge limit, in the same pop-up.
- Other brands too, as far as Plasma knows them, without code for each.

## Decisions

| Decision | Why |
|---|---|
| One widget for a desktop PC and a laptop (3.1.0, 2026-12-26) | One copy to keep right. Options that make sense only on a laptop show only there |
| The camera icon follows which programs have `/dev/video*` open (inotify wakes `camera.py`), not Plasma's Camera Indicator | Plasma's sees only cameras used through PipeWire; Firefox, Brave and Zoom can open them directly. A camera that is open without a picture also counts |
| The microphone icon uses Plasma's volume module, in its own file behind a `Loader` | It reports changes itself, so nothing is polled. It isn't a public module: if an update breaks it, the batteries still show |
| The Pebble's battery is asked through HID++ feature 0x1000, at most every 2 hours, also across reconnects and restarts | Bluetooth reports 100% while the mouse itself says 50. Each question is a radio message, and a step probably lasts weeks. The limits between steps are those of the kernel driver |
| One udev rule file, `udev/70-battery-widget.rules`, that the user installs (4.0.0, 2026-12-28; until then only for the Pebble) | Without permission for a device's hidraw node the widget can't ask it: a Pebble shows `?` or its last saved level, and a G915 TKL or G502 X stands still while charging. Before 4.0.0 nothing said so, as Solaar's rule hid it on the computers it was made on. The rule matches the driver `logitech-hidpp-device`, so all that driver's devices, also a few without a battery, but not the receivers. A list of IDs would leave out devices nobody here has. `install.sh` doesn't install it: it needs root, and it lets every program of the user talk to the device |
| The widget says when it has no permission (`barred` in `read.py`), only while the device is on the cable (4.0.0) | Off the cable the kernel's level is right, so there is nothing to tell |
| *Copy all* takes only chosen fields: names, types, levels and times (4.0.1; 4.0.0 removed serial numbers and addresses from the full text) | People paste it into public bug reports, and kernel messages can have anything in them. *Details* still shows all. Device names stay, as a report is useless without them |
| Names from devices go through `Logic.plain` in controls without a plain text setting, and icons through `localIcon` (4.0.1) | Qt shows a name with HTML in it as HTML and fetches its pictures, and Kirigami fetches an icon with a web address. Tested with a local server |
| An old level, when a mouse doesn't answer, sends no notification (`asof`, 4.0.1) | The battery may have been changed meanwhile |
| A Logitech mouse and a system keyboard are never the same device, whatever their names (4.0.1) | "Pebble" is also in "Pebble Keys 2 K380s". Plasma gives no better ID than the name, so two devices with the same name share their options |
| The ID is `io.github.villenur.batteries` and the files are in `~/.local/state/battery-widget` (4.0.0) | The old ID, `local.lightspeed.hover`, used a Logitech product name and could have clashed with someone else's widget. Don't change it again: Plasma would drop the widget from every panel |
| Keep awake uses Plasma's own switch (`InhibitionControl`), and `Awake.qml` is a singleton (3.2.0, 2026-12-27) | It blocks sleep and screen lock together and reports changes itself. Plasma runs all widgets in one QML engine, so both panels share one block and one end time. Plasma's modules for this aren't public, so each is loaded separately and the batteries still show if one breaks |
| Power mode is one small line of icons, whose tooltips only name the mode (3.2.2, 2026-12-27) | On the laptop it was tested on (Core Ultra X7 358H) the modes change only the firmware's profile and the processor's energy preference. Top speed, turbo and the visible power limits (40 W, 55 W short) are the same in all three, so there is little to explain |
| While the laptop charges, a big bolt replaces its icon, a plug when it isn't charging (3.2.2) | The small mark over the icon was hard to see. Mouse and keyboard keep theirs, as it tells which device it is |
| In Save or Performance a leaf or rocket replaces the laptop's icon in the panel (3.2.3, 2026-12-27) | The laptop picture says nothing. Balanced is the normal state, so it shows no sign. While charging, the bolt stays and the leaf or rocket shows beside it. Option `modeIcon` |
| Charge limit through UPower's `EnableChargeThreshold` (3.3.0, 2026-12-27) | UPower lets the logged-in user switch it; Plasma's own settings page asks for the password. On a Lenovo it is the `Long_Life` charge type, which doesn't tell where it stops, so the widget says "Stops before 100%" |
| The laptop's battery is the first one in UPower with `PowerSupply` (4.0.1), not one named `BAT` or `CMB` | Some laptops use other names. The type alone isn't enough: a drawing tablet can be a "battery" too |
| Watts come from UPower's 30-second readings (3.3.0) | UPower 1.91 has no `Refresh` call any more. While charging it is the power into the battery, not what the laptop uses |
| New devices and entries without a name or level are recorded, not hidden (3.4.0, 2026-12-27) | A nameless `?` entry once came and went without a trace, and the user should be able to decide about new devices from their details. Simulated causes: a device that has no name yet, or one that Plasma keeps after UPower restarts (`Battery`, `Battery 2`). Entries shorter than a second are not recorded |
| No built-in exceptions for devices (3.4.1, 2026-12-27): Wacom tablets and a UPS show like any other, and the option for other Logitech devices is gone | The user hides what isn't wanted under *Devices* or *Device history*. Two filters stay, against duplicates: devices `read.py` reads itself, matched by name, and the laptop's own battery |
| A hidden device sends no notifications, laptop-only options show only on a laptop, *Device history* can forget a device, and "less often while they sleep" is gone (3.5.0, 2026-12-27) | The slower reading only worked below 120 s, the default. In `configDevices.qml`, don't bind `enabled` to a device's rule: `Kirigami.FormLayout` evaluates it too early and the whole card loses its values (`visible` works) |
| The box when the mouse is over the widget can be turned off (`showTooltip`, 2026-12-31) | Asked for: only its contents could be chosen. The two texts are empty and `toolTipItem` is null then, and Plasma shows no box |
| Settings pages put in order (2026-12-31): *Panel* in three groups with the hover box, *Colour by level* under *Colours*, one row for each colour | Asked for. The hover box belongs to the panel, and the colours are used everywhere. A device's notification box shows only while that notification is on: a tick for one that is off was misleading. *Always show* offers the laptop only on a laptop; a saved choice is kept |
| The settings name no brand, and have no choice for other brands (2026-12-31) | Asked for, also for the reading time: the brand doesn't matter to the user. Single devices can be hidden. What differs is who reads the device, the widget itself or Plasma, so the pages say that. The README names Logitech, as the permission rule and the driver are for it |
| Devices that Plasma reads also get a last level and time left, but no notifications (2026-12-31) | Asked for as the simple way to support other brands: `update` in `read.py` was never tied to one. `main.qml` sends it Plasma's list, only after the first reading, which tells which devices are its own. Plasma warns about these itself. One without a name isn't remembered, as it can't be recognised again. Turned down for now: HeadsetControl for more headsets, as there is none to test with. Code for each brand: no |
| A click hides the hover box at once (`hideHoverBox`, 2026-12-31) | Asked for: Plasma keeps it for 0.2 s and fades it, over the pop-up that just opened. `hideImmediately` belongs to an item of Plasma's around the widget, so the parents are searched for it; if a later Plasma lacks it, the box only stays as before |
| System info in the pop-up: one line that opens with a click (`SystemLine.qml`, 2026-12-31) | Asked for, for a clean setup where no other widget fits it. The first version opened System Monitor instead; the user didn't like that, so it is now only a button in the open view, off by default. Three choices for the line, not seven: the rest shows when it is open. Small bars were turned down, as they look like battery levels. Never in the panel or the hover box, where it would have to be read all the time |
| The pop-up's parts can be ordered (`popupOrder`, 2026-12-31), with system info on top | Asked for. One list on the *Pop-up* page has a tick and arrows for each part, and replaced four other options, so the page got shorter. Each part is its own file with a `wanted` property; `main.qml` draws the lines between those that show. The power mode's tick keeps "only on a laptop" until it is clicked |
| The pop-up is always exactly as high as its content (2026-12-31) | Asked for: a pop-up with an empty space has no purpose. Its height can't be dragged any more. |
| System info can open in a drawer above or beside the pop-up (`SystemDrawer.qml`, `sysPlace`, 2026-12-31) | Asked for: the pop-up then keeps its size. It is a `PopupPlasmaWindow` that never takes the focus, or the pop-up would close. Plasma doesn't move it when the pop-up grows, so `follow` nudges its margin. Nor does it look for another side when there is no room (`popupRect` in libplasma's `transientplacementhint.cpp`), so the drawer chooses one itself. On the desktop, where there is no pop-up, the details open inside |
| The system info line stays where it was clicked (`growsUp`, 2026-12-31) | Asked for: the pop-up grows upwards on a panel at the bottom, so the line moved away from the mouse. Its details then open above it, otherwise below. The line itself doesn't change when it is open |
| The system info line has loads in percent or temperatures (`sysLine`), and the details the rest (2026-12-31) | Asked for: with the details open, the same numbers showed twice. What is not on the line shows in the details. Not both on the line: it would be too long for one row, and the pop-up would change its height. Memory has no temperature here, so its tick is off limits then |
| The pop-up's top row can be hidden (`showHeader`, 2026-12-31) | Asked for. One tick for title, time and refresh button. The batteries are read when the pop-up opens anyway, and a middle-click on the widget does the same as the button. `preferredWidth` is needed then, or Plasma makes the pop-up wider |
| A drawer beside the pop-up is level with its top (2026-12-31) | Asked for. Plasma centres a drawer on its `visualParent` and keeps it `margin` inside the height of the pop-up, so it has no margin there: the `edge` item makes the gap |
| Every row of the details has its place from the start, with `…` until its value comes (`steadyRows`, 2026-12-31) | The box grew while values came: disks after 0.6 s, the graphics card after 1.1 s. What the computer hasn't told after 3 s is left out |
| `settle` in `main.qml` checks the pop-up's height, and the system info line keeps its old values until all new ones are there (2026-12-31) | Values come one by one. The height then changed several times quickly, and Plasma could miss the last one and cut off the content |
| Five settings pages, not seven (2026-12-31): Keep awake is under *Pop-up*, notifications are under *Devices* beside what counts as low, and *Device history* was *Devices seen* before | Asked for: the pages were messy. Two pages had two options each and a long text that pointed to another page. Labels stay short and hints at most 22 grid units wide, or `FormLayout` puts the labels above the options in a window as wide as Plasma's |
| Devices are short rows with a tick, arrows and *Options* (2026-12-31) | Each took five lines or more before. The arrows give every listed device a number, as many have the same one from the start. The rows are made again only when a device comes, goes or moves: otherwise typing a name would stop after each letter |
| `Sensors.qml` is loaded only while the line can be seen, also not while the tray shows another widget (2026-12-31) | Plasma's sensor service, `ksystemstats`, starts by itself. Measured open: about 0.3% of one core and 13 MB in all; closed: no processor time. It is in its own file, so if an update breaks the sensors, only the line says "No system info available" |
| Of several graphics cards, the one with the most memory (2026-12-31) | `gpu/all` mixes the card in use with the processor's idle one. Power isn't offered: it showed 0 W |
| The device icon is the default, not the battery symbol | The symbol is hard to read and says nothing the number doesn't |
| GitHub runs only `test_read.py`, the shell scripts' syntax and Gitleaks (2026-12-28) | The QML tests need Plasma 6, which GitHub's Ubuntu 24.04 doesn't have. Actions are fixed to a commit, and the workflow can only read |
| Logitech readings every 2 minutes, not 30 seconds (3.2.0) | A change of cable is noticed at once through UPower, so only the level is later |
| Both panels' battery widgets read at whole multiples of the interval | They give Plasma the same command at the same moment, so it runs once for both |
| Settings and keep open buttons in the pop-up's corner (`Corner.qml`, `showButtons`, `pin`, 2026-12-31) | Asked for, the same as in Turku Classes. Without the title row they are on the system info line when it is the first part, so the pop-up gets no higher; else on a small row of their own. Not in the tray, which has the same two, nor on the desktop. The pop-up is a little over 19 grid units wide with them, not 17, which has room for four values at 100%: at 17 the line with VRAM went on to a second row. Hiding the buttons also turns the pin off, or nothing would show why the pop-up stays |
| New defaults: system info on, its details in a drawer beside the pop-up, no title row (2026-12-31) | Asked for: the user's own setup looked best. Plasma saves only options that differ from the default, so a widget where these were never changed gets the new look with the update |
| The drawer has no title, and beside the pop-up it is only as wide as its text (`steadyWidth`, 2026-12-31) | Asked for: the title said nothing new, and names and values were far apart. It has room for the longest network speeds from the start, or its width would change all the time. Above the pop-up it keeps the pop-up's width |
| The drawer goes away while a full-screen window covers a pop-up that is kept open (`Covered.qml`, 2026-12-31) | KWin puts such a window over the pop-up but under the drawer, which then stood alone over a game. It stays covered while a window on another screen, or none, is in use, and not when another window on the same screen is. Loaded only with the pin on; without it the pop-up closes by itself |
| The list of programs shows five and then scrolls (2026-12-31) | Asked for. With 14 programs the pop-up was higher than a small screen, over the panel, and the last ones were out of reach. The rows are made for a number, not for the list, or it would jump to the top at each change |
| A program that gives no name gets its reason as its name; Steam's overlay is "Steam game" and Godot's message "Godot game" (2026-12-31) | Asked for: "Unknown program" and "Gameoverlayui" say nothing. The reason is all Plasma has then. Programs without a name have a row for each reason, as they can be different ones. One game can still have two rows: nothing tells that they belong together |
| The name is Charge Sheet, before 4.2.0 "Batteries and power" (2026-12-31) | Asked for: a name with some wit that still suits a published program. It lists charges, and the programs that keep the PC awake, with their reasons. The ID, the `battery-widget` folder, the log name and the udev rule keep their names, or settings, history and permission would be lost. "Batteries and power" stays in the first line of the readme, as the name doesn't say what it is |
| *Always show* offers no hidden devices, and uses the user's own names (`mainChoices`, after 4.2.0, 2026-12-31) | A hidden device could be chosen, and the panel then showed another one. One that was chosen before it was hidden stays chosen, as "A hidden device" |
| On an upright panel the level and the times are under their icons, in small text (`Words` in `main.qml`, after 4.2.0, 2026-12-31) | They were left out there, although the settings offered them. The text gets smaller on a narrow panel |
| Only the laptop's low battery asks for attention (`Plasmoid.status`, after 4.2.0, 2026-12-31) | Plasma keeps a panel that hides itself on the screen for as long as a widget asks. A mouse can be low for days, and has its notification |

## What did not work

- **Taking the first entry of a Logitech mouse:** on the cable the kernel can list it twice, and the receiver's empty entry hid the charge of an unused mouse (until 4.0.1).
- **Removing private details from a text with search and replace:** a serial number or computer's name can be written in too many ways. Pick what to copy instead.
- **Trusting the test's exit code in `test_supply.py` before 4.0.1:** it was 0 also after a failure.
- **An `id` and a property with the same name in QML:** the id wins without a warning. So in 3.2.0 any Enter in the time field turned keep awake on without an end. The tests had skipped the field; `test_controls.qml` now really clicks and types.
- **`flash-symbolic` as the charging mark:** in Breeze it is a video symbol. `Mark.qml` draws the bolt and the plug; `K.Icon` doesn't colour an own SVG file.
- **Expecting "Don't allow" to be temporary:** Plasma saves it in `~/.config/powerdevilrc`, until it is allowed again.
- **Battery levels from the Linux driver while charging:** they freeze when the cable goes in. Ask the devices directly. But an unused G502 X on a charger counts as disconnected and answers nothing, while the driver's level does rise (seen 2026-12-26). Then use the driver's level, as long as it moves at least every 30 minutes (`IDLE`).
- **Turning the G915 TKL's voltage straight into percent while charging:** it read over 10 points too high, since the charger lifts the voltage. `CHARGER` (60 mV) is subtracted now. Recorded on 2026-12-26: 3816 mV (51%) before the cable and about 3872 mV 25 seconds after; a charge from 54% at 14:39 rose evenly to 4157 mV at 15:55, stood there, and the keyboard said full at 16:36. So expect about 93% for the last 40 minutes, then 100%. Off the cable it still said 4157 mV 40 minutes later (99%); the table's own 100% is 4186 mV, which is close enough. One charge only: measure again before fine-tuning.
- **Estimating right after charging:** the level sinks by itself for about 15 minutes. Don't count that as use.
- **Dropping the measured time when a device sleeps:** the hours left came out at half or less. The time before the sleep must be kept; only a drop of 3 % or more during a gap is left out.
- **Looking for a fault behind "Created graphical object was not placed in the graphics scene":** Plasma logs it when an options page opens, also for its own *Shortcuts* page. The pages work, so ignore it.
- **A unit inside a number field ("15%"):** typing 20 over it saved 2. The unit is in the label now.
- **Testing the closed pop-up with `plasmawindowed`:** it quits when its window closes. Put `SystemLine` in a window of your own, with a second one that stays open.
- **Only a minimum height for the pop-up, or also a `preferredHeight`:** Plasma saves the pop-up's size and never goes below it after a restart, so an open system info left an empty space. `maximumHeight` must be the same as the minimum. A test must start with a larger `popupHeight` already saved, or it misses this.
- **Reading a bound property in the handler of the property it depends on:** `rules` still had the old value in `onCfg_deviceRulesChanged`, so the arrows showed the order one step late.

## Testing in a separate desktop

`kwin_wayland --virtual` can run a real `plasmashell` with one panel, without touching the desktop in use: with its own `HOME`, `XDG_RUNTIME_DIR` (mode 700) and
`dbus-run-session`, an environment cleared with `env -i`, and a panel written into `plasma-org.kde.plasma.desktop-appletsrc`. `LIBGL_ALWAYS_SOFTWARE=1` and
`KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1` let `spectacle -b -n -f -o` take pictures. Use it for windows, sizes and places: `plasmawindowed` has no panel and no real pop-up.
Replace `Power.qml` with made-up devices, and let `read.py` look in a folder that doesn't exist.

## How to check a rebuild

1. Run the tests in `README.md`.
2. Install, restart Plasma and look at every panel that has the widget.
3. Compare with the device while charging, then unplug. The estimate must not jump.
4. Use the microphone and camera in a browser: both icons appear, and go again.
5. Turn keep awake on in one panel: the other must show it too. `systemd-inhibit --list` doesn't show it, but Plasma's `PolicyAgent RequestedInhibitions` does, after about 5 seconds.
6. With a Logitech device on the cable and without the udev rule or Solaar, the widget must say that it has no permission.

## The file for a release

Since 2026-12-30 a release has a `.plasmoid` file, for people without Git. It comes from the release's tag, with `metadata.json` at the top of the
archive. The permission rule isn't in it, because Plasma can't install that. `*.plasmoid` files are not in Git.

`git archive --format=zip --add-file=LICENSE -o charge-sheet-<VERSION>.plasmoid v<VERSION>:io.github.villenur.batteries`
