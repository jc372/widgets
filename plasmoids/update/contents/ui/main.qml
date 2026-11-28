// Omarchy Update: Omarchy's update indicator for a Plasma panel.
//  - Checks with omarchy-update-available (Omarchy's own check) every few hours.
//  - Shows an icon only while updates are waiting, like Omarchy's bar; it takes no space
//    otherwise (it stays visible in the panel's edit mode so it can be moved).
//  - Updating runs omarchy-update in Omarchy's terminal.
// Omarchy only. Other distros have their own updater (Discover on KDE).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property string checkCmd: "'" + Qt.resolvedUrl("../code/check.sh").toString().replace("file://", "") + "'"
    readonly property string updateCmd: "omarchy-launch-floating-terminal-with-presentation omarchy-update"
    property var state_: ({ omarchy: true, available: false, lines: [] })
    property bool checking: false
    property bool updating: false
    property double lastCheck: 0
    readonly property bool available: state_.available === true
    readonly property bool editMode: Plasmoid.containment && Plasmoid.containment.corona
                                     ? Plasmoid.containment.corona.editMode : false
    // In the system tray: icon only (the tray sizes and hides it), and the tray draws the popup's title.
    readonly property bool inTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading) !== 0
    readonly property bool hasNerdFont: Qt.fontFamilies().indexOf("JetBrainsMono Nerd Font") >= 0

    function check() {
        if (checking) return
        checking = true
        exec.connectSource(checkCmd)
    }
    function runUpdate() {
        if (updating) return
        updating = true
        root.expanded = false
        exec.connectSource(updateCmd)   // finishes when the terminal closes
    }

    Plasmoid.icon: "system-software-update"
    Plasmoid.status: available ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    toolTipMainText: available ? i18n("Omarchy updates available") : i18n("Omarchy is up to date")
    toolTipSubText: available ? (state_.lines.length === 1 ? state_.lines[0] : i18np("%1 update", "%1 updates", state_.lines.length))
                              : (lastCheck > 0 ? i18n("Checked %1", new Date(lastCheck).toLocaleTimeString(Qt.locale(), Locale.ShortFormat)) : "")

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.checkCmd) {
                root.checking = false
                root.lastCheck = Date.now()
                try { root.state_ = JSON.parse(data.stdout) } catch (e) { console.warn("update: bad check", e, data.stderr) }
            } else if (source === root.updateCmd) {
                root.updating = false
                root.check()   // the terminal closed: see what's left
            }
        }
    }

    Timer {   // first check shortly after login (the network may not be up yet), then every few hours
        id: firstCheck
        interval: 30000; running: true
        onTriggered: root.check()
    }
    Timer {
        interval: Math.max(1, Plasmoid.configuration.checkIntervalHours) * 3600 * 1000
        running: true; repeat: true
        onTriggered: root.check()
    }
    onExpandedChanged: if (root.expanded && Date.now() - lastCheck > 10 * 60 * 1000) check()

    compactRepresentation: MouseArea {
        id: compact
        // On a panel it takes no space without updates; in the tray, "Shown when relevant" does that.
        readonly property bool shown: root.inTray || root.available || root.editMode || root.updating
        Layout.minimumWidth: shown ? row.implicitWidth : 0
        Layout.preferredWidth: shown ? row.implicitWidth : 0
        Layout.maximumWidth: shown ? -1 : 0
        visible: shown
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        RowLayout {
            id: row
            anchors.fill: parent
            PlasmaComponents3.Label {   // Omarchy's update glyph
                visible: root.hasNerdFont
                Layout.fillHeight: true
                text: ""
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(Math.min(compact.height, Kirigami.Units.iconSizes.medium) * 0.7)
                verticalAlignment: Text.AlignVCenter
                opacity: root.available ? 1 : 0.5
                color: compact.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            }
            Kirigami.Icon {
                visible: !root.hasNerdFont
                Layout.fillHeight: true
                Layout.preferredWidth: height
                source: root.available ? "system-software-update" : "update-none"
                active: compact.containsMouse
            }
        }
    }

    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: body.implicitHeight + (header ? header.implicitHeight : 0) + Kirigami.Units.largeSpacing * 2
        collapseMarginsHint: true

        header: PlasmaExtras.PlasmoidHeading {
            RowLayout {
                anchors.fill: parent
                Kirigami.Heading { level: 3; text: i18n("Omarchy Update"); visible: !root.inTray }
                Item { Layout.fillWidth: true }
                PlasmaComponents3.BusyIndicator {
                    visible: root.checking
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium; Layout.preferredWidth: Layout.preferredHeight
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "view-refresh"
                    enabled: !root.checking && root.state_.omarchy
                    onClicked: root.check()
                    PlasmaComponents3.ToolTip.text: i18n("Check now"); PlasmaComponents3.ToolTip.visible: hovered
                }
            }
        }

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.largeSpacing }
            spacing: Kirigami.Units.largeSpacing

            PlasmaExtras.PlaceholderMessage {
                visible: !root.state_.omarchy
                Layout.fillWidth: true
                iconName: "system-software-update"
                text: i18n("Not an Omarchy machine")
                explanation: i18n("This widget updates Omarchy. Use your distribution's updater instead (Discover on KDE).")
            }
            PlasmaExtras.PlaceholderMessage {
                visible: root.state_.omarchy && !root.available
                Layout.fillWidth: true
                iconName: "update-none"
                text: root.checking ? i18n("Checking…") : i18n("Omarchy is up to date")
            }
            ColumnLayout {
                visible: root.available
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                PlasmaComponents3.Label { text: i18n("Waiting to install:"); opacity: 0.8 }
                Repeater {
                    model: root.state_.lines || []
                    delegate: PlasmaComponents3.Label {
                        required property string modelData
                        text: modelData
                        font.family: "monospace"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }
            PlasmaComponents3.Button {
                visible: root.available
                Layout.alignment: Qt.AlignRight
                icon.name: "system-software-update"
                text: i18n("Update Omarchy")
                enabled: !root.updating
                onClicked: root.runUpdate()
            }
        }
    }
}
