# Charge Sheet

**Batteries and power for KDE Plasma 6: a panel widget that shows which battery needs attention, and little else until you ask.** It covers wireless mice and
keyboards, other devices Plasma knows, and a laptop's own battery.

A charge sheet is the police's list of what somebody is accused of. This one lists the charge of your devices, and names the programs that
keep your computer awake. Up to version 4.1.0 it was called *Batteries and power*.

> ## 🤖 Made with AI
> **The code, tests, texts and icons here were written by an AI assistant**, Claude by Anthropic, in Claude Code. Ville decided what to make, uses it on two computers and asked for changes.
>
> Don't assume that a person has checked every line. Look through the code before you run it, and expect mistakes. The widget itself has no AI in it and sends nothing to one.

| Light | Dark |
|---|---|
| ![The panel and the pop-up in light colours](docs/light.png) | ![The same in dark colours](docs/dark.png) |

*The part in the panel, and the pop-up under it, with made-up devices.*

## What it does

- **A small panel.** One main battery: the laptop's, or else the lowest device. Others appear only when they are low.
- **Right levels while charging.** The Linux kernel doesn't update the levels of some Logitech devices on the cable, such as the G915 TKL
  and G502 X. The widget asks the devices themselves. Some [need permission](#permission-for-logitech-devices) for that.
- **Time left,** learned from how you use the device, and the **last level** of a device that is disconnected. Both work for every brand that
  Plasma knows. The time is rougher for a device that tells its level only in big steps.
- **Hover** over the widget for a box with all the levels. It can be made smaller or turned off under *Panel* in the options.
- **Microphone and camera.** A red icon shows while a program uses one, with the program's name on hover. Both can be switched off. The camera
  icon is a help, not a guarantee: it can miss a camera used in an unusual way, or show when a program only keeps the camera open.
- **Keep awake,** also until a set time, and a list of the programs that block sleep.
- **Power mode,** and on a laptop the power use and the charge limit, if the laptop has one.
- **System info:** one line in the pop-up with how busy the processor, memory and graphics card are, or their
  temperatures. A click on it shows more, such as network speed and disk space, in a drawer beside the pop-up, or above or inside it. It is read only while the pop-up is open, and can be turned off under *Pop-up* in the options.
- **Notifications** when a Logitech device is low, or full if you want.
- **The pop-up in your order:** choose its parts and move them up or down, under *Pop-up* in the options. A row with the title and a refresh button can be added too.
- **Settings and keep open** are buttons in the pop-up's top right corner. With the pin on, the pop-up stays open when you click elsewhere.
- **Your devices, your way:** name them, put them in order and hide the ones you don't want. *Device history* lists every device the widget has met.

## What to expect

- It is **tested on two computers**, a desktop PC and a Lenovo laptop, both with Arch Linux (CachyOS), Plasma 6.8 and UPower 1.91.
  Other versions may work, but nobody has tried.
- Logitech devices really tested: **G915 TKL, G502 X** and **Pebble**. Others show the level the kernel gives.
- `~` means approximate: the G915 TKL tells only its voltage. The Pebble over Bluetooth knows four steps, shown as `3/4`.
- It uses some parts of Plasma that aren't meant for others. A Plasma update can break keep awake or the microphone icon. The batteries of
  Logitech devices should then still show.
- Two devices with exactly the same name share their options, as Plasma tells only the name.
- The laptop's power use and charge limit are for one battery, even if the laptop has two.
- It is in **English only**.
- This is a hobby project, not connected to Logitech, KDE or Lenovo.

## Install or update

You need KDE Plasma 6 with its `plasma5support` module, Python 3.9 or newer, and systemd. The camera icon also uses `pw-dump` from PipeWire,
and notifications use `notify-send` (package `libnotify`). Most Plasma systems have all of these already.
Then install it in one of these ways. No root is needed.

**Ready-made file:** download `charge-sheet-<version>.plasmoid` from the [latest release](https://github.com/VilleNur/charge-sheet/releases/latest), and in
the folder where it is:

```bash
kpackagetool6 -t Plasma/Applet -i charge-sheet-*.plasmoid
```

To update, use a newer file and `-u` instead of `-i`. The [permission rule](#permission-for-logitech-devices) isn't in the file.

**From source:**

```bash
git clone https://github.com/VilleNur/charge-sheet.git
cd charge-sheet
./install.sh
```

The first time, right-click the panel and choose *Add or Manage Widgets* > *Charge Sheet*.

To update, run `git pull` and `./install.sh` in the folder.

**After an update,** restart Plasma. Your options are kept.

```bash
systemctl --user restart plasma-plasmashell
```

If that doesn't work on your system, log out and in again.

## Permission for Logitech devices

You need this only if the widget says that it has **no permission** to ask a device. If [Solaar](https://pwr-solaar.github.io/Solaar/) is
installed from your distribution's package, you probably have the permission already.

Without it, the level of a G915 TKL or G502 X can stand still while it charges. A Pebble over Bluetooth shows `?`, or an old level such as `3/4`
if the widget could ask it before. The time beside *No permission to ask it* tells how old that level is.

If you installed the ready-made file, download
[70-battery-widget.rules](https://github.com/VilleNur/charge-sheet/blob/main/udev/70-battery-widget.rules) into a folder named `udev` first.

```bash
sudo install -Dm644 udev/70-battery-widget.rules /etc/udev/rules.d/70-battery-widget.rules
sudo udevadm control --reload
```

Then reconnect the device, and press refresh in the widget. The message about permission should go away.

- **With a receiver or on a cable:** unplug the receiver or the cable, and plug it back in. Switching the device off and on isn't enough.
- **With Bluetooth:** switch the device off and on.

**Which devices:** all that the kernel's Logitech driver (`hid-logitech-hidpp`) handles, not only those in this README, and also ones you
connect later. They are mostly wireless mice and keyboards, but also some wired devices, such as racing wheels. The Pebble is added by its own ID.

**What this allows:** every program you run can then talk to these devices directly. It could change their settings, or read what a keyboard
sends. Solaar's rule allows the same, for more devices. How to undo it is under [Uninstall](#uninstall).

## Privacy

The widget makes no network connections and sends nothing anywhere. It keeps these on your computer, in `~/.local/state/battery-widget/`:

- `devices.json` and `steps.json`: each device's name and last level, and how fast its battery has emptied.
- `seen.json`: each device from the first time it was seen, with its name, **serial number or Bluetooth address**, and what the system said then.
  With it are the other battery devices connected at that moment, and the last few messages of the kernel, which can be about other hardware.
  *Forget* on the options page removes the device from all three files, but not from what was saved with other devices, or from the system log.

New devices are also written to the system log, with the serial number: `journalctl -t battery-widget`.

The programs that use your microphone or camera are only shown, never saved. If others are logged in to the same computer, they may see those
programs' and your devices' names in its list of running processes.

## Uninstall

Remove the widget from the panel, and then:

```bash
kpackagetool6 -t Plasma/Applet -r io.github.villenur.batteries
rm -r ~/.local/state/battery-widget
```

If you have set `XDG_STATE_HOME`, `battery-widget` is in that folder instead.

If you installed the permission rule, remove it too. The permission ends when the device is reconnected in the same way as above, unless
another program's rule, such as Solaar's, also gives it.

```bash
sudo rm /etc/udev/rules.d/70-battery-widget.rules
sudo udevadm control --reload
```

## Found a bug?

**Bug reports are welcome, code contributions are not:** this is a one-person project. See [CONTRIBUTING.md](CONTRIBUTING.md). You are free to
make your own version.

*Copy all* on the *Device history* page gives the names, types and levels of your devices for a report. It doesn't take serial numbers or kernel
messages, but look it through before you post it: a device's name can have your own name in it.

## Files

| Path | What it is |
|---|---|
| `io.github.villenur.batteries/` | The widget. The name is also its ID in Plasma: changing it would remove the widget from everyone's panel |
| `.../contents/code/` | `read.py` reads the levels, `camera.py` watches the cameras, `seen.py` records devices |
| `.../contents/ui/` | The panel, the pop-up and the options pages |
| `udev/` | The permission rule for Logitech devices |
| `docs/` | The pictures above, and `make-picture.sh`, which makes them |
| `test_*` | Tests |
| `REBUILD.md` | What was decided and why, and what didn't work |

## Tests

They use stand-ins, so no real battery or sleep setting is touched. They need `qml6` and `qmltestrunner` (package `qt6-declarative` on Arch),
`python-dbus`, `python-gobject` and Python 3.11 or newer.

```bash
export QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1
python3 test_read.py
qml6 test_widget.qml
/usr/lib/qt6/bin/qmltestrunner -input test_controls.qml
python3 test_supply.py       # starts test_supply.qml itself
```

GitHub runs `test_read.py` after every change, and looks for passwords and keys. The others need Plasma, so they are run by hand.

## Licence

[MIT](LICENSE)
