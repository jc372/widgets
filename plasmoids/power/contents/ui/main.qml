import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    readonly property bool inTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading) !== 0

    PowerPanel {
        id: power
        settings: Plasmoid.configuration
        inTray: root.inTray
        opened: root.expanded
        watchPowerSource: true
        onDismiss: root.expanded = false
    }

    Plasmoid.icon: "battery-profile-balanced"
    Plasmoid.status: power.present && power.s.onBattery && power.fraction <= 0.1 ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    toolTipMainText: power.present ? i18n("Battery %1", power.b.percentage) + " · " + power.mode : i18n("Power")
    toolTipSubText: power.present
        ? (power.b.rate ? (power.s.onBattery ? i18n("Drawing %1", power.b.rate) : i18n("Charging at %1", power.b.rate)) : "")
          + (power.b.time ? " · " + (power.s.onBattery ? i18n("%1 left", power.b.time) : i18n("%1 to full", power.b.time)) : "")
          + "\n" + i18n("Power profile: %1", power.profileLabel(power.activeProfile))
        : ""


    compactRepresentation: MouseArea {
        id: compact
        Layout.minimumWidth: row.implicitWidth
        Layout.preferredWidth: row.implicitWidth
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        RowLayout {
            id: row
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                visible: !power.hasNerdFont
                Layout.fillHeight: true
                Layout.preferredWidth: height
                source: power.breezeIcon()
                active: compact.containsMouse
                // Tint the monochrome Breeze battery like the glyph: green while plugged in.
                isMask: true
                color: compact.containsMouse ? Kirigami.Theme.highlightColor : power.iconColor()
            }
            PlasmaComponents3.Label {
                visible: power.hasNerdFont
                Layout.fillHeight: true
                text: power.glyph()
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(Math.min(compact.height, Kirigami.Units.iconSizes.medium) * 0.8)
                verticalAlignment: Text.AlignVCenter
                color: compact.containsMouse ? Kirigami.Theme.highlightColor : power.iconColor()
            }
            PlasmaComponents3.Label {
                visible: !root.inTray && power.present && Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                         && (Plasmoid.configuration.showPercentage || Plasmoid.configuration.showRate)
                text: [Plasmoid.configuration.showPercentage ? power.b.percentage : "",
                       Plasmoid.configuration.showRate && power.b.rate && power.s.onBattery ? power.b.rate : ""]
                      .filter(function(x) { return x }).join(" · ")
                color: root.lowColor()
            }
        }
    }

    // A Loader creates the page in PowerPanel's own scope, so its `root` is the panel and not this
    // PlasmoidItem (assigning power.page directly makes Plasma create it here). Same as Agents.
    fullRepresentation: Loader {
        sourceComponent: power.page
        Layout.preferredWidth: item ? item.Layout.preferredWidth : 0
        Layout.preferredHeight: item ? item.Layout.preferredHeight : 0
        Layout.minimumHeight: item ? item.Layout.minimumHeight : 0
    }
}
