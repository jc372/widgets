#!/bin/bash
# Build a release source archive, a submission-ready Arch recipe, or a native binary.
# Usage: scripts/package-native.sh {source|arch|deb|rpm} YYYY.MM.DD [output-directory] [all|shrew]
set -euo pipefail
cd "$(dirname "$0")/.."
format=${1:-}
version=${2:-}
scope=${4:-all}
if [[ ! $format =~ ^(source|arch|deb|rpm)$ || ! $scope =~ ^(all|shrew)$ || ! $version =~ ^[0-9]{4}\.[0-9]{2}\.[0-9]{2}$ ]]; then
    sed -n '3p' "$0" >&2
    exit 2
fi
output=$(realpath -m "${3:-dist}")
mkdir -p "$output"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [[ $scope == shrew ]]; then
    package=jc372-shrew
    other_package=jc372-widgets
    prefix=shrew
    description='Shrew system dashboard for KDE Plasma 6'
    widget_sources=(plasmoids/monitor)
    arch_depends="'plasma5support' 'python'"
    arch_optional="'udisks2: SMART drive health in Shrew'"
    deb_depends='python3'
else
    package=jc372-widgets
    other_package=jc372-shrew
    prefix=widgets
    description='Desktop widgets for KDE Plasma 6'
    widget_sources=(plasmoids)
    arch_depends="'plasma5support' 'jq' 'python' 'libnotify' 'upower'"
    arch_optional="'tailscale: Tailscale controls' 'udisks2: SMART drive health in Shrew'"
    deb_depends='python3, jq, libnotify-bin, upower'
fi
source_name="$prefix-$version.tar.gz"
source_archive="$work/$source_name"

# Normalize archive metadata so the AUR checksum matches the published source
# when both are built from the same checkout.
# Only files git tracks, so nothing untracked in the checkout (caches, scratch files) ships. Where
# git can't be used (a build container without it, or one that won't trust a mounted checkout),
# fall back to the files on disk minus caches and editor leftovers.
package_files() {
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git ls-files -- "$@"
    else
        find "$@" -type f ! -path '*/__pycache__/*' ! -name '*.pyc' ! -name '*~' ! -name '*.swp' \
            ! -name '*.orig' ! -name '*.rej' | sort
    fi
}
package_files LICENSE packaging/install-files.sh "${widget_sources[@]}" |
    tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
        --transform "s,^,$prefix-$version/," -cf - -T - | gzip -n > "$source_archive"

if [[ $format == source || $format == arch ]]; then
    checksum=$(sha256sum "$source_archive" | cut -d' ' -f1)
    sed -e "s/@VERSION@/$version/" -e "s/@SHA256@/$checksum/" \
        -e "s/@PACKAGE@/$package/" -e "s/@CONFLICT@/$other_package/" \
        -e "s/@SOURCE@/$prefix/" -e "s/@SCOPE@/$scope/" \
        -e "s/@DESCRIPTION@/$description/" -e "s/@DEPENDS@/$arch_depends/" \
        -e "s/@OPTIONAL@/$arch_optional/" packaging/PKGBUILD.in > "$work/PKGBUILD"
fi

case $format in
    source)
        cp "$source_archive" "$output/$source_name"
        (cd "$work" && makepkg --printsrcinfo > .SRCINFO)
        tar --owner=0 --group=0 --numeric-owner -czf "$output/$prefix-aur-$version.tar.gz" -C "$work" PKGBUILD .SRCINFO
        printf '%s\n' "$output/$source_name" "$output/$prefix-aur-$version.tar.gz"
        ;;
    arch)
        (cd "$work" && PKGDEST="$output" makepkg --nodeps --noconfirm)
        ;;
    deb)
        # Staged from the source archive, like the Arch and RPM builds, so the .deb holds the same files.
        stage="$work/deb"
        tar -xzf "$source_archive" -C "$work"
        (cd "$work/$prefix-$version" && bash packaging/install-files.sh "$stage" "$scope" &&
            install -Dm644 LICENSE "$stage/usr/share/doc/$package/copyright")
        mkdir -p "$stage/DEBIAN"
        cat > "$stage/DEBIAN/control" <<CONTROL
Package: $package
Version: $version-1
Section: kde
Priority: optional
Architecture: all
Maintainer: jc372 <jc372@users.noreply.github.com>
Depends: plasma-workspace, qml6-module-org-kde-plasma-plasma5support, $deb_depends
Suggests: udisks2
Conflicts: $other_package
Homepage: https://github.com/jc372/widgets
Description: $description
 Includes KDE Plasma widget files for system-wide installation.
CONTROL
        dpkg-deb --root-owner-group --build "$stage" "$output/${package}_${version}-1_all.deb"
        ;;
    rpm)
        mkdir -p "$work/rpm/SOURCES"
        cp "$source_archive" "$work/rpm/SOURCES/"
        rpmbuild -bb --define "_topdir $work/rpm" --define "_rpmdir $work/rpm/RPMS" \
            --define "widgets_version $version" --define "source_prefix $prefix" \
            --define "package_name $package" --define "other_package $other_package" \
            --define "package_description $description" --define "package_scope $scope" \
            packaging/jc372-widgets.spec
        cp "$work"/rpm/RPMS/noarch/*.rpm "$output/"
        ;;
esac
