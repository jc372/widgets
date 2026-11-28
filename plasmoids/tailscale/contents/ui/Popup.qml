// The Tailscale popup, laid out like the Power and Agents popups: heading, a hero row, a graph,
// compact pickers, the machine list and a details grid. `w` is the widget (main.qml's root), so
// this file can also be rendered offscreen with sample data.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: popup
    required property var w

    readonly property var ts: w.ts
    readonly property var iface: ts.iface || {}
    readonly property var traffic: w.traffic || []
    readonly property var now: traffic.length ? traffic[traffic.length - 1] : null

    function bytes(value) {
        if (value === undefined || value === null) return "—"
        var units = ["B", "kB", "MB", "GB", "TB"], i = 0
        while (value >= 1000 && i < units.length - 1) { value /= 1000; i++ }
        return (i && value < 100 ? value.toFixed(1) : Math.round(value)) + " " + units[i]
    }
    function rate(value) { return value === undefined || value === null ? "—" : bytes(value) + "/s" }
    function ago(iso) {
        var t = Date.parse(iso)
        if (!iso || isNaN(t) || t < 0) return ""
        var s = Math.max(0, (Date.now() - t) / 1000)
        return s < 90 ? i18n("just now") : s < 5400 ? i18n("%1 min ago", Math.round(s / 60))
             : s < 129600 ? i18n("%1 h ago", Math.round(s / 3600)) : i18n("%1 days ago", Math.round(s / 86400))
    }
    function expiry(iso) {
        var t = Date.parse(iso)
        if (!iso || isNaN(t)) return i18n("doesn't expire")
        var days = Math.round((t - Date.now()) / 86400000)
        return days < 0 ? i18n("expired") : days === 0 ? i18n("today") : i18np("in %1 day", "in %1 days", days)
    }
    // How a peer is reached: a direct path, a peer relay, a DERP relay, or not in use right now.
    function link(p) {
        if (!p.online) return { text: i18n("offline") + (p.lastSeen ? " · " + i18n("seen %1", ago(p.lastSeen)) : ""), color: Kirigami.Theme.disabledTextColor }
        if (p.direct) return { text: i18n("direct"), color: Kirigami.Theme.positiveTextColor }
        if (p.peerRelay) return { text: i18n("peer relay"), color: Kirigami.Theme.neutralTextColor }
        if (p.active) return { text: i18n("relay %1", String(p.relay || "").toUpperCase()), color: Kirigami.Theme.neutralTextColor }
        return { text: i18n("idle"), color: Kirigami.Theme.disabledTextColor }
    }

    // A choice as a flat button showing the current option; clicking opens a menu of the others.
    component Picker: PlasmaComponents3.ToolButton {
        id: picker
        property var labels: []
        property int current: 0
        signal picked(int index)
        Layout.fillWidth: true
        enabled: !popup.w.busy
        text: (labels[current] || "") + "  ▾"
        onClicked: menu.popup(picker, 0, picker.height)
        contentItem: PlasmaComponents3.Label {
            text: picker.text
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignLeft
            verticalAlignment: Text.AlignVCenter
        }
        PlasmaComponents3.Menu {
            id: menu
            Repeater {
                model: picker.labels
                PlasmaComponents3.MenuItem {
                    required property string modelData
                    required property int index
                    text: modelData
                    checkable: true
                    checked: index === picker.current
                    onTriggered: picker.picked(index)
                }
            }
        }
    }

    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    Layout.preferredHeight: Math.min(page.implicitHeight + (header ? header.implicitHeight : 0) + Kirigami.Units.smallSpacing,
                                     Kirigami.Units.gridUnit * 34)
    Layout.minimumHeight: Kirigami.Units.gridUnit * 18
    collapseMarginsHint: true

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Kirigami.Heading { level: 3; text: "Tailscale"; visible: !popup.w.inTray }
                PlasmaComponents3.Label {
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                    text: popup.w.stateText() + (popup.w.running && popup.ts.tailnet.name ? " · " + popup.ts.tailnet.name : "")
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
            PlasmaComponents3.BusyIndicator {
                visible: popup.w.busy
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium; Layout.preferredWidth: Layout.preferredHeight
            }
            PlasmaComponents3.ToolButton {
                visible: popup.ts.installed
                icon.name: "internet-services"
                onClicked: Qt.openUrlExternally("https://login.tailscale.com/admin/machines")
                PlasmaComponents3.ToolTip.text: i18n("Admin console"); PlasmaComponents3.ToolTip.visible: hovered
            }
            PlasmaComponents3.Switch {
                visible: popup.w.canControl
                enabled: popup.ts.installed && popup.ts.backend !== "NoDaemon" && !popup.w.busy
                checked: popup.w.running
                onToggled: popup.w.toggle()
                PlasmaComponents3.ToolTip.text: popup.w.running ? i18n("Disconnect") : i18n("Connect")
                PlasmaComponents3.ToolTip.visible: hovered
            }
        }
    }

    PlasmaComponents3.ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
    Item {
        id: page
        width: scroll.availableWidth
        implicitHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2
    ColumnLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.largeSpacing }
        spacing: Kirigami.Units.largeSpacing

        PlasmaExtras.PlaceholderMessage {
            visible: popup.w.loaded && !popup.ts.installed
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.gridUnit * 2
            iconName: "network-vpn"
            text: i18n("Tailscale isn't installed")
            explanation: i18n("Install it from tailscale.com/download, then start it: sudo systemctl enable --now tailscaled")
        }
        PlasmaExtras.PlaceholderMessage {
            visible: popup.w.loaded && popup.ts.installed && !popup.w.running && !popup.w.needsLogin
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.gridUnit
            iconName: "network-vpn"
            text: popup.w.stateText()
            explanation: popup.ts.backend === "NoDaemon" ? i18n("Start it with: sudo systemctl enable --now tailscaled")
                       : popup.w.canControl ? i18n("Turn the switch on to connect.")
                       : i18n("Connect with: sudo tailscale up")
        }

        // Messages: permission, login, the last action's result.
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: popup.w.needsOperator
            type: Kirigami.MessageType.Warning
            text: i18n("Changing Tailscale needs permission. Allow your user to control it? (asks for your password once)")
            actions: [ Kirigami.Action { text: i18n("Allow"); icon.name: "security-high"; onTriggered: popup.w.act("operator") } ]
        }
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: popup.w.needsLogin
            type: Kirigami.MessageType.Information
            text: i18n("This machine isn't logged in to Tailscale.")
            actions: [ Kirigami.Action {
                text: i18n("Log in"); icon.name: "go-next"
                onTriggered: popup.ts.authUrl ? Qt.openUrlExternally(popup.ts.authUrl) : popup.w.act("up")
            } ]
        }
        PlasmaComponents3.Label {
            visible: popup.ts.installed && popup.ts.backend !== "NoDaemon" && !popup.w.canControl
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: i18n("Read-only: changing Tailscale needs root. To control it from here, run once: sudo tailscale set --operator=%1",
                       popup.ts.user || "$USER")
        }
        PlasmaComponents3.Label {
            visible: popup.w.message !== "" && !popup.w.needsOperator
            Layout.fillWidth: true
            text: popup.w.message
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.8
        }

        // Hero: the mark, this machine, and how many machines are online.
        RowLayout {
            visible: popup.w.running
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            Grid {
                readonly property real cell: Kirigami.Units.iconSizes.large / 3
                columns: 3; spacing: cell * 0.2
                Repeater {
                    model: [0, 0, 0, 1, 1, 1, 0, 1, 0]
                    delegate: Rectangle {
                        required property int modelData
                        width: parent.cell * 0.8; height: width; radius: width / 2
                        color: Kirigami.Theme.textColor
                        opacity: modelData ? 1 : 0.25
                    }
                }
            }
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                PlasmaComponents3.Label {
                    text: popup.ts.self.name || ""
                    font.pixelSize: Kirigami.Units.gridUnit * 1.3; font.bold: true
                    elide: Text.ElideRight; Layout.fillWidth: true
                }
                RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    PlasmaComponents3.Label { text: popup.ts.self.ip || ""; opacity: 0.7 }
                    PlasmaComponents3.ToolButton {
                        icon.name: "edit-copy"
                        implicitWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
                        implicitHeight: implicitWidth
                        onClicked: popup.w.copy(popup.ts.self.ip, popup.ts.self.ip)
                        PlasmaComponents3.ToolTip.text: i18n("Copy IP"); PlasmaComponents3.ToolTip.visible: hovered
                    }
                }
            }
            ColumnLayout {
                spacing: 0
                PlasmaComponents3.Label {
                    Layout.alignment: Qt.AlignRight
                    text: popup.w.onlinePeers.length + " / " + (popup.ts.peers || []).length
                    font.pixelSize: Kirigami.Units.gridUnit * 1.6; font.bold: true
                }
                PlasmaComponents3.Label { Layout.alignment: Qt.AlignRight; text: i18n("machines online"); opacity: 0.7 }
            }
        }

        // Traffic through the tunnel: live rates and a graph of the last 15 minutes.
        ColumnLayout {
            visible: Boolean(popup.w.running && popup.iface.name)
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            RowLayout {
                Layout.fillWidth: true
                Kirigami.Heading { level: 5; text: i18n("Traffic"); opacity: 0.8; Layout.fillWidth: true }
                Rectangle { width: Kirigami.Units.smallSpacing * 2; height: width; radius: width / 2; color: Kirigami.Theme.highlightColor }
                PlasmaComponents3.Label { text: "↓ " + popup.rate(popup.now ? popup.now[1] : null); font: Kirigami.Theme.smallFont }
                Item { width: Kirigami.Units.smallSpacing }
                Rectangle { width: Kirigami.Units.smallSpacing * 2; height: width; radius: width / 2; color: Kirigami.Theme.positiveTextColor }
                PlasmaComponents3.Label { text: "↑ " + popup.rate(popup.now ? popup.now[2] : null); font: Kirigami.Theme.smallFont }
            }
            Canvas {
                id: graph
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 5
                readonly property var points: popup.traffic
                readonly property real span: 900
                readonly property real topValue: {
                    var m = 1000
                    for (var i = 0; i < points.length; i++) m = Math.max(m, points[i][1], points[i][2])
                    var step = Math.pow(10, Math.floor(Math.log(m) / Math.LN10))
                    return Math.ceil(m / step) * step
                }
                onPointsChanged: requestPaint()
                onWidthChanged: requestPaint()
                property color down: Kirigami.Theme.highlightColor
                property color up: Kirigami.Theme.positiveTextColor
                property color grid: Kirigami.Theme.disabledTextColor
                property color text: Kirigami.Theme.textColor
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    var w = width, h = height, pad = Kirigami.Units.gridUnit * 2.4, gw = w - pad
                    var end = points.length ? points[points.length - 1][0] : Date.now() / 1000
                    ctx.strokeStyle = grid; ctx.globalAlpha = 0.35; ctx.lineWidth = 1
                    ctx.fillStyle = text; ctx.font = Math.round(Kirigami.Theme.smallFont.pixelSize || 10) + "px sans-serif"
                    for (var g = 0; g <= 2; g++) {
                        var y = Math.round(h - 1 - (h - 2) * g / 2) + 0.5
                        ctx.beginPath(); ctx.moveTo(pad, y); ctx.lineTo(w, y); ctx.stroke()
                        ctx.globalAlpha = 0.7
                        ctx.fillText(g ? popup.bytes(topValue * g / 2).replace(" ", "") : "0", 0, Math.max(10, y + 3))
                        ctx.globalAlpha = 0.35
                    }
                    ctx.globalAlpha = 1
                    function X(t) { return pad + gw * Math.max(0, t - (end - span)) / span }
                    function Y(v) { return h - 1 - (h - 2) * Math.min(1, v / topValue) }
                    function series(index, color, fill) {
                        var shown = points.filter(function(p) { return p[0] >= end - span })
                        if (shown.length < 2) return
                        ctx.beginPath()
                        ctx.moveTo(X(shown[0][0]), Y(shown[0][index]))
                        for (var i = 1; i < shown.length; i++) ctx.lineTo(X(shown[i][0]), Y(shown[i][index]))
                        if (fill) {
                            ctx.lineTo(X(shown[shown.length - 1][0]), h - 1); ctx.lineTo(X(shown[0][0]), h - 1); ctx.closePath()
                            ctx.fillStyle = color; ctx.globalAlpha = 0.2; ctx.fill(); ctx.globalAlpha = 1
                            ctx.beginPath()
                            ctx.moveTo(X(shown[0][0]), Y(shown[0][index]))
                            for (var j = 1; j < shown.length; j++) ctx.lineTo(X(shown[j][0]), Y(shown[j][index]))
                        }
                        ctx.strokeStyle = color; ctx.lineWidth = 1.5; ctx.stroke()
                    }
                    series(1, down, true)
                    series(2, up, false)
                }
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                text: i18n("Last 15 minutes · since %1 came up: %2 received, %3 sent", popup.iface.name || "",
                           popup.bytes(popup.iface.rx), popup.bytes(popup.iface.tx))
                elide: Text.ElideRight
            }
        }

        // Exit node and account: compact pickers.
        GridLayout {
            visible: popup.w.running && (popup.w.exitOptions.length > 0 || (popup.ts.accounts || []).length > 1)
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            PlasmaComponents3.Label { visible: popup.w.exitOptions.length > 0; text: i18n("Exit node"); opacity: 0.7 }
            PlasmaComponents3.Label {
                visible: popup.w.exitOptions.length > 0 && !popup.w.canControl
                Layout.fillWidth: true
                text: popup.ts.exitNode || i18n("None (direct)")
            }
            Picker {
                visible: popup.w.exitOptions.length > 0 && popup.w.canControl
                readonly property var options: [{ name: i18n("None (direct)"), ip: "" }].concat(popup.w.exitOptions)
                labels: options.map(function(o) { return o.name })
                current: Math.max(0, options.findIndex(function(o) { return o.ip && o.name === popup.ts.exitNode }))
                onPicked: (index) => {
                    var target = options[index]
                    if ((target.ip || "") !== "" ? target.name !== popup.ts.exitNode : popup.ts.exitNode)
                        popup.w.act("exitnode " + popup.w.sq(target.ip || ""))
                }
            }
            PlasmaComponents3.Label { visible: (popup.ts.accounts || []).length > 1; text: i18n("Account"); opacity: 0.7 }
            PlasmaComponents3.Label {
                visible: (popup.ts.accounts || []).length > 1 && !popup.w.canControl
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: ((popup.ts.accounts || []).find(function(a) { return a.selected }) || {}).label || ""
            }
            Picker {
                visible: (popup.ts.accounts || []).length > 1 && popup.w.canControl
                readonly property var accounts: popup.ts.accounts || []
                labels: accounts.map(function(a) { return a.label + (a.tailnet && a.tailnet !== a.label ? " · " + a.tailnet : "") })
                current: Math.max(0, accounts.findIndex(function(a) { return a.selected }))
                onPicked: (index) => { if (!accounts[index].selected) popup.w.act("switch " + popup.w.sq(accounts[index].id)) }
            }
        }

        // Machines.
        ColumnLayout {
            visible: popup.w.running
            Layout.fillWidth: true
            spacing: 0
            RowLayout {
                Layout.fillWidth: true
                Kirigami.Heading { level: 5; text: i18n("Machines"); opacity: 0.8; Layout.fillWidth: true }
                PlasmaComponents3.CheckBox {
                    text: i18n("Show offline")
                    checked: popup.w.showOffline
                    onToggled: popup.w.setShowOffline(checked)
                }
            }
            PlasmaComponents3.Label {
                visible: !popup.w.shownPeers.length
                text: i18n("No other machines online")
                opacity: 0.7
                font: Kirigami.Theme.smallFont
            }
            Repeater {
                model: popup.w.shownPeers
                delegate: PlasmaComponents3.ItemDelegate {
                    id: peerRow
                    required property var modelData
                    readonly property var linkInfo: popup.link(modelData)
                    Layout.fillWidth: true
                    leftPadding: 0
                    rightPadding: 0
                    onClicked: popup.w.copy(modelData.ip, modelData.ip)
                    PlasmaComponents3.ToolTip.text: i18n("Click to copy %1", modelData.ip)
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Icon {
                            source: popup.w.osIcon(peerRow.modelData.os)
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
                            RowLayout {
                                spacing: Kirigami.Units.smallSpacing
                                Rectangle {
                                    width: Kirigami.Units.smallSpacing * 1.6; height: width; radius: width / 2
                                    color: peerRow.linkInfo.color
                                }
                                PlasmaComponents3.Label {
                                    text: peerRow.modelData.ip + " · " + peerRow.linkInfo.text
                                    font: Kirigami.Theme.smallFont
                                    opacity: 0.7
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }
                        PlasmaComponents3.Label {
                            visible: (peerRow.modelData.rx || 0) + (peerRow.modelData.tx || 0) > 0
                            text: "↓ " + popup.bytes(peerRow.modelData.rx) + "\n↑ " + popup.bytes(peerRow.modelData.tx)
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                            horizontalAlignment: Text.AlignRight
                        }
                        PlasmaComponents3.ToolButton {
                            id: peerMore
                            icon.name: "overflow-menu"
                            onClicked: peerMenu.popup(peerMore, 0, peerMore.height)
                            PlasmaComponents3.Menu {
                                id: peerMenu
                                PlasmaComponents3.MenuItem { text: i18n("Copy IP"); icon.name: "edit-copy"; onTriggered: popup.w.copy(peerRow.modelData.ip, peerRow.modelData.ip) }
                                PlasmaComponents3.MenuItem { text: i18n("Copy name"); icon.name: "edit-copy"; onTriggered: popup.w.copy(peerRow.modelData.name, peerRow.modelData.name) }
                                PlasmaComponents3.MenuItem {
                                    text: i18n("Copy DNS name"); icon.name: "edit-copy"
                                    enabled: peerRow.modelData.dns !== ""
                                    onTriggered: popup.w.copy(peerRow.modelData.dns, peerRow.modelData.dns)
                                }
                                PlasmaComponents3.MenuSeparator {}
                                PlasmaComponents3.MenuItem {
                                    text: i18n("Send files…"); icon.name: "document-send"
                                    enabled: Boolean(popup.ts.self.fileSharing && peerRow.modelData.taildrop && peerRow.modelData.online)
                                    onTriggered: popup.w.sendFiles(peerRow.modelData.name)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Details, laid out like the Power popup's.
        GridLayout {
            visible: popup.w.running
            Layout.fillWidth: true
            columns: 4
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            Repeater {
                model: [
                    [i18n("Tailnet"), popup.ts.tailnet.name || "—"],
                    [i18n("Home relay"), popup.ts.self.relay ? String(popup.ts.self.relay).toUpperCase() : "—"],
                    [i18n("DNS name"), popup.ts.self.dns || "—"],
                    [i18n("Version"), popup.ts.version || "—"],
                    [i18n("IPv6"), popup.ts.self.ipv6 || "—"],
                    [i18n("Key expiry"), popup.expiry(popup.ts.self.keyExpiry)]
                ].reduce(function(cells, pair) { return cells.concat([{ text: pair[0], label: true }, { text: pair[1], label: false }]) }, [])
                delegate: PlasmaComponents3.Label {
                    required property var modelData
                    text: modelData.text
                    opacity: modelData.label ? 0.7 : 1
                    elide: Text.ElideMiddle
                    Layout.fillWidth: !modelData.label
                    Layout.maximumWidth: modelData.label ? implicitWidth : Kirigami.Units.gridUnit * 7
                }
            }
        }
    }
    }
    }
}
