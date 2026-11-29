# GNOME Shell extensions

These preview extensions target GNOME Shell 51. The release ZIPs passed installation and
loading on GNOME Shell 51.1 (Fedora 45 ARM64, Wayland).

Choose the [GNOME extension ZIPs](../README.md#gnome-extension-zips) and follow
the [GNOME install instructions](../README.md#install-on-gnome-shell). From a complete Widgets checkout,
`./scripts/package-gnome.sh` builds the same ZIPs in `dist/`.

For development, install from the checkout:

```sh
./gnome/install.sh
./gnome/install.sh agents monitor   # install only selected widgets
```

Start a new GNOME Shell session after the first installation, then enable the
widgets in the Extensions app. Their UUIDs use the keys `agents`, `power`,
`tailscale`, `update`, and `monitor` followed by `@jc372.github.io`.
Restart the Shell session after installing JavaScript changes. On Wayland,
logging out and back in starts a new Shell.

The installer copies the existing backends into the user extension directories.
They use Bash, jq, Python 3, and coreutils. Agents supports `xdg-terminal-exec`,
GNOME Console, and the terminals in the existing fallback. Power uses UPower and
the power-profiles D-Bus interface. Tailscale shows its indicator when the CLI is
installed. Omarchy Update shows an indicator only when its backend reports
updates.

Shrew opens the shared Qt Quick dashboard in a standalone window with GNOME's
font and color preference. It needs PySide6 with Qt Quick Controls and the Qt
Wayland platform plugin. On Fedora install `python3-pyside6` and `qt6-qtwayland`.
The panel preview works without PySide6.

Still open are Agents account management, local models, and preferences, Power
automatic profile switching and display preferences, and Tailscale Taildrop
and peer-menu parity. The Plasma installer and packages remain independent.
