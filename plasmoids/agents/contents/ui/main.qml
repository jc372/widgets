import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    readonly property bool inTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading) !== 0

    AgentsPanel {
        id: agents
        settings: Plasmoid.configuration
        inTray: root.inTray
        opened: root.expanded
        keepUpdated: true
        onDismiss: root.expanded = false
    }

    Plasmoid.status: agents.nearLimit ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    Plasmoid.icon: "code-context"
    toolTipMainText: i18n("Agents")
    toolTipSubText: agents.worst
        ? i18n("%1 %2: %3% used, resets in %4", agents.worst.agent, agents.worst.label, Math.round(agents.worst.percent * 100), agents.resetText(agents.worst.resetsAt))
          + "\n" + i18n("Today: %1 tokens, %2 prompts", agents.fmtTokens(agents.todayTokens), agents.todayPrompts)
        : i18n("No signed-in agents")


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
            PlasmaComponents3.Label {   // the robot glyph Omarchy's bar uses (nf-md robot)
                visible: agents.hasNerdFont
                Layout.fillHeight: true
                text: "\u{F16A3}"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(Math.min(compact.height, Kirigami.Units.iconSizes.medium) * 0.8)
                verticalAlignment: Text.AlignVCenter
                color: agents.nearLimit ? Kirigami.Theme.negativeTextColor
                     : compact.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            }
            Kirigami.Icon {             // without the Nerd Font: the widget's own robot, tinted
                visible: !agents.hasNerdFont
                Layout.fillHeight: true
                Layout.preferredWidth: height
                source: Qt.resolvedUrl("../images/robot.svg")
                isMask: true
                color: agents.nearLimit ? Kirigami.Theme.negativeTextColor
                     : compact.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            }
            PlasmaComponents3.Label {
                visible: !root.inTray && agents.worst !== null && Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                text: agents.worst ? Math.round(agents.worst.percent * 100) + "%" : ""
                color: agents.nearLimit ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
        }
    }

    fullRepresentation: Loader {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 24
        sourceComponent: agents.page
    }
}
