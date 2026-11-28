// Tailscale: modelled on Omarchy's Tailscale bar panel, through the tailscale CLI only, so it
// works on any distro.
//  - Panel: the Tailscale dot mark, dimmed when disconnected. Middle-click connects/disconnects.
//  - Popup (Popup.qml): connection switch, this machine, live traffic, exit node and account,
//    machines with how each is reached (direct or relayed) and its traffic, and details: click one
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
    // Tunnel throughput, [[time, rx bytes/s, tx bytes/s], ...] over the last 15 minutes, from the
    // interface counters in each reading (every 30 s in the panel, every 5 s while open).
    property var traffic: []
    property var lastCounters: null
    readonly property bool showOffline: Plasmoid.configuration.showOffline
    function setShowOffline(value) { Plasmoid.configuration.showOffline = value }
    function sendFiles(name) { sendTo = name; filePicker.open() }
    function addTraffic(next) {
        var iface = next.iface || {}, t = Number(next.time)
        if (iface.rx === undefined || !t) return
        var last = lastCounters
        lastCounters = { t: t, rx: iface.rx, tx: iface.tx, name: iface.name }
        if (!last || last.name !== iface.name || iface.rx < last.rx || iface.tx < last.tx) { traffic = []; return }
        if (t - last.t < 1) return
        var kept = traffic.filter(function(p) { return p[0] >= t - 900 })
        kept.push([t, (iface.rx - last.rx) / (t - last.t), (iface.tx - last.tx) / (t - last.t)])
        traffic = kept
    }

    // In the system tray: icon only (the tray sizes and hides it), and the tray draws the popup's title.
    readonly property bool inTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading) !== 0
    readonly property bool running: ts.backend === "Running"
    // Connecting, disconnecting and changing settings need root or Tailscale's operator role; without
    // it the widget is read-only instead of offering controls that fail.
    readonly property bool canControl: ts.canControl !== false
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
    function toggle() { if (canControl) act(running ? "down" : "up") }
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
            visible: root.canControl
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
                    root.addTraffic(next)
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
    fullRepresentation: Popup { w: root }
}
