// Tailscale: modelled on Omarchy's Tailscale bar panel, through the tailscale CLI only, so it
// works on any distro.
//  - Panel: the Tailscale dot mark, dimmed when disconnected. Middle-click connects/disconnects.
//  - Popup: connection switch, this machine, accounts, exit node, and your machines: click one
//    to copy its IP; its menu copies the name or DNS name, or sends files with Taildrop.
//  - When changing Tailscale needs permission, one button grants this user the operator role.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property string codeDir: Qt.resolvedUrl("../code/").toString().replace("file://", "")
    readonly property string fullCmd: "'" + codeDir + "state.sh' full"
    readonly property string lightCmd: "'" + codeDir + "state.sh' light"
    readonly property string actionSh: "'" + codeDir + "action.sh' "

    property var ts: ({ installed: true, backend: "", peers: [], accounts: [], self: {}, tailnet: {} })
    property bool loaded: false
    property bool busy: false
    property string message: ""          // last action's error, shown in the popup
    property bool needsOperator: false
    property string sendTo: ""           // peer whose files are being picked
    property int runCount: 0

    // In the system tray: icon only (the tray sizes and hides it), and the tray draws the popup's title.
    readonly property bool inTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading) !== 0
    readonly property bool running: ts.backend === "Running"
    readonly property bool needsLogin: ts.backend === "NeedsLogin"
    readonly property var onlinePeers: (ts.peers || []).filter(function(p) { return p.online })
    readonly property var shownPeers: Plasmoid.configuration.showOffline ? (ts.peers || []) : onlinePeers
    readonly property var exitOptions: (ts.peers || []).filter(function(p) { return p.exitNodeOption && p.online })

    function sq(x) { return "'" + String(x).replace(/'/g, "'\\''") + "'" }
    function act(args) {
        if (busy) return
        busy = true; message = ""
        exec.connectSource(actionSh + args + " ; : " + (++runCount))
    }
    function reload(full) { exec.connectSource(full ? fullCmd : lightCmd) }
    function toggle() { act(running ? "down" : "up") }
    function copy(text, what) {
        clipboard.text = text; clipboard.selectAll(); clipboard.copy()
        message = i18n("Copied %1", what)
    }
    function stateText() {
        if (!ts.installed) return i18n("Tailscale isn't installed")
        if (ts.backend === "NoDaemon") return i18n("Tailscale isn't running (tailscaled)")
        if (needsLogin) return i18n("Needs login")
        if (running) return i18n("Connected")
        if (ts.backend === "Starting") return i18n("Connecting…")
        return i18n("Disconnected")
    }
    function osIcon(os) {
        var v = String(os || "").toLowerCase()
        return v === "linux" ? "computer" : v === "windows" ? "computer" : v === "macos" ? "computer-laptop"
             : v === "ios" || v === "android" ? "smartphone" : "network-server"
    }

    Plasmoid.icon: "network-vpn"
    Plasmoid.status: !ts.installed ? PlasmaCore.Types.PassiveStatus
                   : needsLogin ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    toolTipMainText: "Tailscale"
    toolTipSubText: stateText() + (running && ts.self.ip ? " · " + ts.self.ip : "")
                    + (running && ts.exitNode ? "\n" + i18n("Exit node: %1", ts.exitNode) : "")
                    + (running ? "\n" + i18np("%1 machine online", "%1 machines online", onlinePeers.length) : "")

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: root.running ? i18n("Disconnect") : i18n("Connect")
            icon.name: root.running ? "network-disconnect" : "network-connect"
            enabled: root.ts.installed && !root.busy
            onTriggered: root.toggle()
        }
    ]

    TextEdit { id: clipboard; visible: false }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.fullCmd || source === root.lightCmd) {
                try {
                    var next = JSON.parse(data.stdout)
                    if (source === root.lightCmd && root.ts.peers) { next.peers = root.ts.peers; next.accounts = root.ts.accounts }
                    root.ts = next; root.loaded = true
                } catch (e) { console.warn("tailscale: bad state", e, data.stderr) }
            } else {
                root.busy = false
                try {
                    var r = JSON.parse(data.stdout)
                    root.needsOperator = !r.ok && r.needsOperator
                    if (!r.ok) root.message = r.error.split("\n")[0]
                    else if (r.authUrl) root.message = i18n("Finish logging in in your browser")
                    else if (source.indexOf(root.actionSh + "operator") === 0) root.message = i18n("You can now control Tailscale")
                    else if (source.indexOf(root.actionSh + "send") === 0) root.message = i18n("Sent")
                } catch (e) { root.message = String(data.stderr || data.stdout).split("\n")[0] }
                root.reload(true)
            }
        }
    }

    Timer {   // cheap poll in the panel, full one while the popup is open
        interval: root.expanded ? 5000 : 30000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.reload(root.expanded)
    }
    onExpandedChanged: if (root.expanded) { message = ""; reload(true) } else sendTo = ""
    Component.onCompleted: reload(true)

    Dialogs.FileDialog {
        id: filePicker
        title: i18n("Send to %1", root.sendTo)
        fileMode: Dialogs.FileDialog.OpenFiles
        onAccepted: {
            var paths = selectedFiles.map(function(u) { return root.sq(decodeURIComponent(u.toString().replace("file://", ""))) })
            if (paths.length) root.act("send " + root.sq(root.sendTo) + " " + paths.join(" "))
        }
    }

    // ------------------------------------------------------------ panel
    compactRepresentation: MouseArea {
        id: compact
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton) root.toggle()
            else root.expanded = !root.expanded
        }
        // The Tailscale mark: a 3×3 dot grid, middle row and bottom centre lit.
        Grid {
            anchors.centerIn: parent
            readonly property real cell: Math.min(compact.width, compact.height) * 0.7 / 3
            columns: 3; spacing: cell * 0.2
            Repeater {
                model: [0, 0, 0, 1, 1, 1, 0, 1, 0]
                delegate: Rectangle {
                    required property int modelData
                    width: parent.cell * 0.8; height: width; radius: width / 2
                    color: root.needsLogin ? Kirigami.Theme.neutralTextColor
                         : compact.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                    opacity: !root.running ? (modelData ? 0.45 : 0.15) : (modelData ? 1 : 0.3)
                }
            }
        }
    }

    // ------------------------------------------------------------ popup
    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 26
        collapseMarginsHint: true

        header: PlasmaExtras.PlasmoidHeading {
            RowLayout {
                anchors.fill: parent
                ColumnLayout {
                    spacing: 0
                    Layout.fillWidth: true
                    Kirigami.Heading { level: 3; text: "Tailscale"; visible: !root.inTray }
                    PlasmaComponents3.Label {
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        text: root.stateText() + (root.running && root.ts.tailnet.name ? " · " + root.ts.tailnet.name : "")
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
                PlasmaComponents3.BusyIndicator {
                    visible: root.busy
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium; Layout.preferredWidth: Layout.preferredHeight
                }
                PlasmaComponents3.Switch {
                    enabled: root.ts.installed && root.ts.backend !== "NoDaemon" && !root.busy
                    checked: root.running
                    onToggled: root.toggle()
                    PlasmaComponents3.ToolTip.text: root.running ? i18n("Disconnect") : i18n("Connect")
                    PlasmaComponents3.ToolTip.visible: hovered
                }
            }
        }

        PlasmaComponents3.ScrollView {
            id: scroll
            anchors.fill: parent
            contentWidth: availableWidth

            ColumnLayout {
                width: scroll.availableWidth
                spacing: Kirigami.Units.largeSpacing

                PlasmaExtras.PlaceholderMessage {
                    visible: root.loaded && !root.ts.installed
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.gridUnit * 2
                    iconName: "network-vpn"
                    text: i18n("Tailscale isn't installed")
                    explanation: i18n("Install it from tailscale.com/download, then start it: sudo systemctl enable --now tailscaled")
                }

                // Messages: action errors, login, permission.
                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.smallSpacing
                    visible: root.needsOperator
                    type: Kirigami.MessageType.Warning
                    text: i18n("Changing Tailscale needs permission. Allow your user to control it? (asks for your password once)")
                    actions: [ Kirigami.Action { text: i18n("Allow"); icon.name: "security-high"; onTriggered: root.act("operator") } ]
                }
                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.smallSpacing
                    visible: root.needsLogin
                    type: Kirigami.MessageType.Information
                    text: i18n("This machine isn't logged in to Tailscale.")
                    actions: [ Kirigami.Action {
                        text: i18n("Log in"); icon.name: "go-next"
                        onTriggered: root.ts.authUrl ? Qt.openUrlExternally(root.ts.authUrl) : root.act("up")
                    } ]
                }
                PlasmaComponents3.Label {
                    visible: root.message !== "" && !root.needsOperator
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.largeSpacing
                    Layout.rightMargin: Kirigami.Units.largeSpacing
                    text: root.message
                    wrapMode: Text.Wrap
                    font: Kirigami.Theme.smallFont
                    opacity: 0.8
                }

                // This machine.
                RowLayout {
                    visible: root.running
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.largeSpacing
                    Layout.rightMargin: Kirigami.Units.largeSpacing
                    Kirigami.Icon { source: "computer"; Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: Layout.preferredWidth }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        PlasmaComponents3.Label { text: i18n("%1 (this machine)", root.ts.self.name || ""); font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                        PlasmaComponents3.Label { text: root.ts.self.ip || ""; opacity: 0.7; font: Kirigami.Theme.smallFont }
                    }
                    PlasmaComponents3.ToolButton {
                        icon.name: "edit-copy"
                        onClicked: root.copy(root.ts.self.ip, root.ts.self.ip)
                        PlasmaComponents3.ToolTip.text: i18n("Copy IP"); PlasmaComponents3.ToolTip.visible: hovered
                    }
                }

                // Accounts, when there's more than one.
                ColumnLayout {
                    visible: (root.ts.accounts || []).length > 1
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.largeSpacing
                    Layout.rightMargin: Kirigami.Units.largeSpacing
                    spacing: 0
                    Kirigami.Heading { level: 5; text: i18n("Account"); opacity: 0.8 }
                    Repeater {
                        model: root.ts.accounts || []
                        delegate: PlasmaComponents3.RadioDelegate {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData.label + (modelData.tailnet && modelData.tailnet !== modelData.label ? " · " + modelData.tailnet : "")
                            checked: modelData.selected
                            enabled: !root.busy
                            onClicked: if (!modelData.selected) root.act("switch " + root.sq(modelData.id))
                        }
                    }
                }

                // Exit node.
                ColumnLayout {
                    visible: root.running && root.exitOptions.length > 0
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.largeSpacing
                    Layout.rightMargin: Kirigami.Units.largeSpacing
                    spacing: 0
                    Kirigami.Heading { level: 5; text: i18n("Exit node"); opacity: 0.8 }
                    PlasmaComponents3.RadioDelegate {
                        Layout.fillWidth: true
                        text: i18n("None (direct)")
                        checked: !root.ts.exitNode
                        enabled: !root.busy
                        onClicked: if (root.ts.exitNode) root.act("exitnode ''")
                    }
                    Repeater {
                        model: root.exitOptions
                        delegate: PlasmaComponents3.RadioDelegate {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData.name
                            checked: modelData.exitNode
                            enabled: !root.busy
                            onClicked: if (!modelData.exitNode) root.act("exitnode " + root.sq(modelData.ip))
                        }
                    }
                }

                // Machines.
                ColumnLayout {
                    visible: root.running
                    Layout.fillWidth: true
                    spacing: 0
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        Kirigami.Heading { level: 5; text: i18n("Machines"); opacity: 0.8; Layout.fillWidth: true }
                        PlasmaComponents3.CheckBox {
                            text: i18n("Show offline")
                            checked: Plasmoid.configuration.showOffline
                            onToggled: Plasmoid.configuration.showOffline = checked
                        }
                    }
                    Repeater {
                        model: root.shownPeers
                        delegate: PlasmaComponents3.ItemDelegate {
                            id: peerRow
                            required property var modelData
                            Layout.fillWidth: true
                            onClicked: root.copy(modelData.ip, modelData.ip)
                            PlasmaComponents3.ToolTip.text: i18n("Click to copy %1", modelData.ip)
                            PlasmaComponents3.ToolTip.visible: hovered
                            PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                            contentItem: RowLayout {
                                Kirigami.Icon {
                                    source: root.osIcon(peerRow.modelData.os)
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                                    Layout.preferredHeight: Layout.preferredWidth
                                    opacity: peerRow.modelData.online ? 1 : 0.4
                                }
                                ColumnLayout {
                                    spacing: 0
                                    Layout.fillWidth: true
                                    PlasmaComponents3.Label {
                                        text: peerRow.modelData.name + (peerRow.modelData.exitNode ? "  " + i18n("(exit node)") : "")
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        opacity: peerRow.modelData.online ? 1 : 0.6
                                    }
                                    PlasmaComponents3.Label {
                                        text: peerRow.modelData.ip + (peerRow.modelData.online ? "" : " · " + i18n("offline"))
                                        font: Kirigami.Theme.smallFont
                                        opacity: 0.6
                                    }
                                }
                                PlasmaComponents3.ToolButton {
                                    id: peerMore
                                    icon.name: "overflow-menu"
                                    onClicked: peerMenu.popup(peerMore, 0, peerMore.height)
                                    PlasmaComponents3.Menu {
                                        id: peerMenu
                                        PlasmaComponents3.MenuItem { text: i18n("Copy IP"); icon.name: "edit-copy"; onTriggered: root.copy(peerRow.modelData.ip, peerRow.modelData.ip) }
                                        PlasmaComponents3.MenuItem { text: i18n("Copy name"); icon.name: "edit-copy"; onTriggered: root.copy(peerRow.modelData.name, peerRow.modelData.name) }
                                        PlasmaComponents3.MenuItem {
                                            text: i18n("Copy DNS name"); icon.name: "edit-copy"
                                            enabled: peerRow.modelData.dns !== ""
                                            onTriggered: root.copy(peerRow.modelData.dns, peerRow.modelData.dns)
                                        }
                                        PlasmaComponents3.MenuSeparator {}
                                        PlasmaComponents3.MenuItem {
                                            text: i18n("Send files…"); icon.name: "document-send"
                                            enabled: root.ts.self.fileSharing && peerRow.modelData.taildrop && peerRow.modelData.online
                                            onTriggered: { root.sendTo = peerRow.modelData.name; filePicker.open() }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
