# Packaging Widgets for KDE Plasma

The native package version follows the release date. Each widget keeps its own version in Plasma.

The full collection is named **jc372-widgets** in native package managers. **jc372-shrew** installs just Shrew, including its dashboard, tray widget and icon assets. Both are architecture-independent. Choose one of the two native packages because both include the same Shrew files.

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

## Building release files

Use the same release tag and clean source checkout for every build. Run these on the relevant builder with Bash, GNU tar, gzip and `jq`. Arch also needs `makepkg` and `fakeroot`, Debian needs `dpkg-deb`, and Fedora needs `rpmbuild`.

```sh
# Arch builder, including the AUR recipe and .SRCINFO
scripts/package-native.sh source 2026.11.28 dist shrew
scripts/package-native.sh arch   2026.11.28 dist shrew

# Debian builder
scripts/package-native.sh deb    2026.11.28 dist shrew

# Fedora builder
scripts/package-native.sh rpm    2026.11.28 dist shrew

# KDE Store package for Shrew
scripts/package.sh monitor
```

Use `all` in place of `shrew` to build the collection packages. Gather the six native binaries in one directory. Run `scripts/release.sh --native-dir /path/to/binaries 2026.11.28` on an Arch builder to attach them and the matching source and AUR recipe archives to a GitHub prerelease. It will include the individual `.plasmoid` packages and the per-user installer bundle too. Add `--final` when publishing a normal release.

## Store and repository submission

- **KDE Store.** Upload each current `.plasmoid` separately as a Plasma 6 widget. Use the widget description and screenshots from the README. [KDE Plasma widget documentation](https://develop.kde.org/docs/plasma/widget/)
- **AUR.** Each recipe archive contains a `PKGBUILD` and `.SRCINFO`. Its source URL and SHA-256 refer to the matching release archive. After the upstream download is public, test `makepkg` against it on Arch and submit the recipe to the AUR. An AUR listing lets users build the package, including through an AUR helper. [Arch User Repository](https://wiki.archlinux.org/title/Arch_User_Repository)
- **Install by name.** `pacman -S jc372-shrew`, `apt install jc372-shrew` and `dnf install jc372-shrew` require an enabled repository carrying that package. A binary repository needs its own index, signing and hosting. The release downloads support local-file installs while those repositories or distro submissions are pending. [Arch binary repositories](https://wiki.archlinux.org/title/Unofficial_user_repositories)
