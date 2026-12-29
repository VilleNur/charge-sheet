# Reporting a security problem

If the problem could put someone's computer, devices or privacy at risk, report it privately:
[**Report a vulnerability**](https://github.com/VilleNur/plasma-battery-widget/security/advisories/new). Only you and the owner of this
project can read it. Tell which version you use, what happens and how to repeat it. For other bugs, open an
[ordinary issue](CONTRIBUTING.md).

Leave out serial numbers, Bluetooth addresses and names, also from a private report.

This is a one-person hobby project, so there is no promised time for an answer. Only the newest version gets fixes.

## What to know about the widget

- **Network:** it makes no network connections and sends nothing anywhere. A device's name is never shown as HTML, and icons come only from
  your computer, because Plasma's own parts could otherwise fetch a picture from an address.
- **Rights:** it runs as your own user and never asks for a password. `install.sh` doesn't need root either.
- **The permission rule** in `udev/` is optional, and you install it yourself. It lets every program you run talk to most Logitech devices, so
  a harmful program could change their settings or read what a keyboard sends. See
  [the README](README.md#permission-for-logitech-devices).
- **What it saves,** and how to remove it, is under [Privacy](README.md#privacy) and [Uninstall](README.md#uninstall) in the README.
