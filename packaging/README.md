# Maintainer packaging reference

The distro build instructions below are for maintainers. For desktop downloads, see the [Plasma installer and GNOME ZIPs](../README.md#downloads).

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
