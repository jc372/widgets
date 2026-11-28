# Installing native Widgets packages

The native package version follows the release date. Each widget keeps its own version in Plasma.

The native collection is named **jc372-widgets** in native package managers. **jc372-shrew** installs just Shrew, including its dashboard, tray widget and icon assets. Both are architecture-independent. Choose one of the two native packages because both include the same Shrew files.

## Installing a downloaded package

These commands take a local package from a [Widgets release](https://github.com/jc372/widgets/releases) that includes native downloads. Substitute the exact filename you downloaded.

| System | Format | Local install |
| --- | --- | --- |
| Arch, CachyOS, Omarchy with KDE Plasma | `.pkg.tar.zst` or `.pkg.tar.xz` | `sudo pacman -U ./<package-file>` |
| Debian-based KDE Plasma 6 systems | `.deb` | `sudo apt install ./<package-file>.deb` |
| Fedora KDE Plasma | `.rpm` | `sudo dnf install ./<package-file>.rpm` |
| Bazzite KDE | `.plasmoid` or the per-user bundle | Install from Plasma or run the bundle installer. Fedora RPMs can be layered with `rpm-ostree` where compatible. [Bazzite package layering](https://docs.bazzite.gg/Installing_and_Managing_Software/rpm-ostree/) |

Native packages put the widget files under `/usr/share/plasma/plasmoids`. Open **Add Widgets** or **Configure System Tray → Entries** to place a widget. New installations may need a fresh Plasma session for the picker to refresh. Native packages leave personal Plasma and KWin settings to the user. Use the per-user installer if you want automatic tray placement and Shrew's custom KWin taskbar rule. An existing per-user widget copy may take precedence over a system-wide package.

The full collection includes Tailscale, which needs the `tailscale` command to do anything. It leaves out Omarchy Update: a package can't tell whether it lands on Omarchy (Debian and Fedora never do), so Omarchy users install that widget with the per-user installer, which offers it only where Omarchy is installed.
