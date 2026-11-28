// Agents: a Plasma 6 panel widget for AI coding agents, built on Omarchy's own scripts.
//  - Usage: omarchy-agent-usage-update writes one JSON record per agent into
//    ~/.local/state/omarchy/agents/usage/; this widget runs it on a timer and draws them.
//  - Every action is an Omarchy command: omarchy-agent (open), omarchy-agent-make,
//    omarchy-default-agent --select (star), omarchy-agent-account-{add,use,rename,remove}.
//  - Sign-ins run omarchy-agent-account-add in Omarchy's terminal, where the CLI
//    handles the browser, codes and keys itself.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

Item {
    id: agentsController
    required property var settings
    property bool opened: false
    property bool inTray: false
    property bool keepUpdated: false
    property bool arcade: false
    signal dismiss()
    property bool ready: false

    Component.onCompleted: {
        ready = true
        if (opened) openPage()
    }

    // ------------------------------------------------------------ constants
    readonly property string codeDir: decodeURIComponent(Qt.resolvedUrl("../code/").toString().replace(/^file:\/\//, ""))
    readonly property string stateCmd: sq(codeDir + "state.sh")
    // Every Omarchy command goes through run.sh, which picks the machine's Omarchy
    // or the bundled copies (see code/env.sh).
    readonly property string runSh: sq(codeDir + "run.sh") + " "
    readonly property string updateCmd: runSh + "omarchy-agent-usage-update"
    readonly property string forceCmd: runSh + "'omarchy-agent-usage-update --force'"
    readonly property string assets: assetsDir
        ? "file://" + assetsDir + "/"
        : Qt.resolvedUrl("../vendor/omarchy/shell/plugins/agents/assets/").toString()
    property string assetsDir: ""
    property string mode: ""   // omarchy | kde
    readonly property bool onOmarchy: mode === "omarchy"
    readonly property bool hasNerdFont: Qt.fontFamilies().indexOf("JetBrainsMono Nerd Font") >= 0

    // Coding agent made for each subscription (Omarchy's harness map).
    readonly property var harnesses: ({ agy: "agy", claude: "claude", codex: "codex", copilot: "copilot",
        cursor: "cursor-agent", deepseek: "dsh", devin: "devin", grok: "grok", hermes: "hermes",
        kimi: "kimi", muse: "muse", opencode: "opencode", qwen: "qwen" })
    // Providers whose key lives in OpenCode open there.
    readonly property var keyProviders: ["fireworks", "openrouter", "deepseek", "minimax", "synthetic", "zai"]
    readonly property var signOutProviders: ["agy", "claude", "codex", "copilot", "cursor", "deepseek", "fireworks",
        "grok", "minimax", "muse", "opencode", "openrouter", "synthetic", "zai"]
    readonly property var multiAccount: ["claude", "codex", "grok"]
    // The add screen, as Omarchy's: subscriptions, then pay as you go.
    readonly property var addSections: [
        { title: i18n("Use a subscription"), tiles: [
            { id: "claude", name: "Claude" }, { id: "codex", name: "Codex" }, { id: "grok", name: "Grok" },
            { id: "agy", name: "Gemini" }, { id: "muse", name: "Muse" }, { id: "cursor", name: "Cursor" },
            { id: "copilot", name: "Copilot" }, { id: "opencode-go", name: "OpenCode Go", icon: "opencode", as: "opencode" },
            { id: "minimax", name: "MiniMax" }, { id: "synthetic", name: "Synthetic" }, { id: "zai", name: "Z.ai" } ] },
        { title: i18n("Use pay as you go"), tiles: [
            { id: "fireworks", name: "Fireworks" }, { id: "opencode", name: "OpenCode" },
            { id: "openrouter", name: "OpenRouter" }, { id: "deepseek", name: "DeepSeek" },
            { id: "opencode-other", name: i18n("Other…"), icon: "opencode", other: true } ] }
    ]

    // ---------------------------------------------------------------- state
    property var records: []
    property string defaultAgent: ""
    property var checks: ({})
    property var apps: ({})
    property bool updating: false
    property double now: Date.now()
    property string view: "list"          // list | add
    property var addTile: null            // tile waiting for an account name
    property string confirmKey: ""        // line whose removal is being confirmed
    property string renameKey: ""         // line being renamed
    // Local model servers (code/local.sh): saved ones, and ones found on the usual ports.
    property var localServers: []
    property var detected: []
    property var probeResult: null        // {url, online, models} from the Other server form
    property bool probing: false
    readonly property string localSh: sq(codeDir + "local.sh") + " "

    readonly property var hidden: agentsController.settings.hiddenAgents || []

    // One line per agent, or per account when an agent has several.
    readonly property var lines: {
        var out = []
        for (var i = 0; i < records.length; i++) {
            var r = records[i]
            if (hidden.indexOf(r.id) >= 0) continue
            var accts = r.accounts || []
            if (accts.length > 1) {
                for (var j = 0; j < accts.length; j++)
                    out.push({ key: r.id + "/" + accts[j].id, rec: r, account: accts[j],
                               limits: accts[j].limits || [], status: accts[j].usageStatusText || "",
                               help: accts[j].authHelpText || "", tier: accts[j].plan || "",
                               stale: accts[j].stale === true })
            } else {
                out.push({ key: r.id, rec: r, account: null, limits: r.limits || [], status: r.usageStatusText || "",
                           help: r.authHelpText || "", tier: r.tierLabel || "", stale: r.limitsStale === true })
            }
        }
        return out
    }

    readonly property var worst: {
        var best = null
        for (var i = 0; i < lines.length; i++) {
            if (lines[i].account && !lines[i].account.active) continue
            var lim = lines[i].limits
            for (var j = 0; j < lim.length; j++)
                if (!best || lim[j].percent > best.percent)
                    best = { percent: lim[j].percent, label: lim[j].label, agent: lineName(lines[i]), resetsAt: lim[j].resetsAt }
        }
        return best
    }
    readonly property bool nearLimit: worst !== null && worst.percent >= 0.9
    readonly property int todayTokens: sum("todayTotalTokens")
    readonly property int todayPrompts: sum("todayPrompts")

    // -------------------------------------------------------------- helpers
    function sum(key) {
        var t = 0
        for (var i = 0; i < records.length; i++) if (hidden.indexOf(records[i].id) < 0) t += Number(records[i][key] || 0)
        return t
    }
    function sq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function fmtTokens(n) {
        if (n >= 1e9) return (n / 1e9).toFixed(1) + "B"
        if (n >= 1e6) return (n / 1e6).toFixed(1) + "M"
        if (n >= 1e3) return (n / 1e3).toFixed(1) + "k"
        return String(n)
    }
    function resetText(iso) {
        if (!iso) return "–"
        var s = Math.max(0, (Date.parse(iso) - now) / 1000)
        var d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        if (d > 0) return d + "d " + h + "h"
        if (h > 0) return h + "h " + m + "m"
        return m + "m"
    }
    function meterColor(p) {
        if (p >= 0.9) return Kirigami.Theme.negativeTextColor
        if (p >= 0.7) return Kirigami.Theme.neutralTextColor
        return Kirigami.Theme.highlightColor
    }
    function iconFor(id) {
        var bg = Kirigami.Theme.backgroundColor
        var lum = 0.2126 * bg.r + 0.7152 * bg.g + 0.0722 * bg.b
        return lum >= 0.5 ? [assets + id + "-light.svg", assets + id + ".svg"] : [assets + id + ".svg"]
    }
    function lineName(l) {
        return l.account ? l.rec.name + " " + (l.account.label || l.account.id) : l.rec.name
    }
    function opensInOpenCode(id) { return keyProviders.indexOf(id) >= 0 }
    function launches(id) { return harnesses[id] !== undefined || opensInOpenCode(id) }
    function defaultIdFor(id) { return opensInOpenCode(id) ? "opencode" : (harnesses[id] || "") }
    function starred(l) {
        var d = defaultIdFor(l.rec.id)
        return d !== "" && d === defaultAgent && (!l.account || l.account.active === true)
    }
    function signedOut(l) { return l.status === "Sign-in expired" || l.status === "Waiting for auth" }
    function canSignIn(id) { return signOutProviders.indexOf(id) >= 0 }

    // ------------------------------------------------------------- commands
    // Every command runs through the executable engine; when one finishes
    // (a terminal closing, an account switched) the records are refreshed.
    // Each run gets a unique source name, so the same action can run twice at once.
    property int runCount: 0
    function run(cmd) { exec.run(runSh + sq(cmd) + " >/dev/null 2>&1; : " + (++runCount)) }
    function terminal(cmd) { run("omarchy-launch-floating-terminal-with-presentation " + sq(cmd)) }
    readonly property string requestId: Math.random().toString(36).slice(2)
    property string stateRequest: ""
    property bool recordsLoaded: false
    property bool recordsError: false

    function reload() {
        // Both the tray and the wheel use the executable engine. Keep their requests distinct.
        if (stateRequest) return
        stateRequest = "env OMARCHY_WIDGET_REQUEST=" + requestId + "-" + (++runCount) + " " + stateCmd
        exec.run(stateRequest)
    }
    function update(force) {
        if (updating) return
        updating = true
        exec.run(force ? forceCmd : updateCmd)
    }
    function agentArgs(id) { return opensInOpenCode(id) ? "--provider " + id : "--agent " + harnesses[id] }
    function withAccount(l, cmd) {
        return (l.account && !l.account.active)
            ? "omarchy-agent-account-use " + sq(l.rec.id) + " " + sq(l.account.id) + " >/dev/null && " + cmd
            : cmd
    }
    function openLine(l) {
        if (!launches(l.rec.id)) return
        run(withAccount(l, "omarchy-agent " + agentArgs(l.rec.id)))
        agentsController.dismiss()
    }
    function makeWith(l, kind) {
        run(withAccount(l, "omarchy-agent-make " + agentArgs(l.rec.id) + " " + kind))
        agentsController.dismiss()
    }
    function openDesktop(id) {
        run("setsid -f gtk-launch " + sq(apps[id]))
        agentsController.dismiss()
    }
    function makeDefault(l) {
        var d = defaultIdFor(l.rec.id)
        if (d === "") return
        var cmd = d === defaultAgent ? "true" : "omarchy-default-agent --select " + d
        if (l.account && !l.account.active) cmd = "omarchy-agent-account-use " + sq(l.rec.id) + " " + sq(l.account.id) + "; " + cmd
        defaultAgent = d
        run(cmd)
    }
    function useAccount(l) {
        if (l.account && !l.account.active) run("omarchy-agent-account-use " + sq(l.rec.id) + " " + sq(l.account.id))
    }
    function renameAccount(l, label) {
        renameKey = ""
        if (!l.account || label.trim() === "") return
        run("omarchy-agent-account-rename " + sq(l.rec.id) + " " + sq(l.account.id) + " " + sq(label.trim()))
    }
    function signInAgain(l) {
        var id = l.rec.id
        if (multiAccount.indexOf(id) >= 0)
            terminal("omarchy-agent-account-add --reauth " + sq(l.account && l.account.primary !== true ? l.account.id : ":primary") + " " + id)
        else
            terminal("omarchy-agent-account-add " + id)
        agentsController.dismiss()
    }
    function removeLine(l) {
        confirmKey = ""
        var id = l.rec.id
        setHidden(id, !l.account)   // the agent leaves the widget; one of several accounts only is forgotten
        if (!canSignIn(id)) return
        if (id === "copilot") { terminal("omarchy-agent-account-remove --yes --agent copilot"); return }
        var args = l.account ? [id, l.account.id] : (multiAccount.indexOf(id) >= 0 ? [id, "primary"] : [id])
        run("out=$(omarchy-agent-account-remove --yes --agent " + args.map(sq).join(" ")
            + " </dev/null 2>&1) || notify-send -a Agents " + sq(i18n("Couldn't remove %1", lineName(l))) + " \"$out\"")
    }
    function addServer(name, url, model) {
        run(localSh + "add " + sq(name) + " " + sq(url) + " " + sq(model))
        probeResult = null
        view = "list"
    }
    function openServer(id) { run(localSh + "open " + sq(id)); agentsController.dismiss() }
    function removeServer(id) { run(localSh + "remove " + sq(id)) }
    function probe(url) {
        if (url.trim() === "") return
        probing = true; probeResult = null
        exec.connectSource(localSh + "probe " + sq(url.trim()))
    }
    function hostOf(url) { return String(url).replace(/^[a-z]+:\/\//, "").replace(/\/v1\/?$/, "") }
    function setHidden(id, hide) {
        var h = hidden.slice()
        var i = h.indexOf(id)
        if (hide && i < 0) h.push(id)
        if (!hide && i >= 0) h.splice(i, 1)
        agentsController.settings.hiddenAgents = h
    }
    function chooseTile(t) {
        if (t.other) {
            terminal("opencode auth login && { [[ -n $(omarchy-default-agent) ]] || omarchy-default-agent --select opencode; }")
            setHidden("opencode", false)
            view = "list"; agentsController.dismiss()
            return
        }
        var id = t.as || t.id
        if (checks[id] === "additional") { addTile = t; return }
        startAdd(t, "")
    }
    function startAdd(t, label) {
        var id = t.as || t.id
        terminal("omarchy-agent-account-add " + id + (label !== "" ? " " + sq(label) : ""))
        setHidden(id, false)
        addTile = null
        view = "list"
        agentsController.dismiss()
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        function run(cmd) { connectSource(cmd) }
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === agentsController.stateRequest) {
                agentsController.stateRequest = ""
                try {
                    var s = JSON.parse(data.stdout)
                    if (data["exit code"] !== 0 || !Array.isArray(s.records))
                        throw new Error("Agent state did not contain a valid records list")
                    agentsController.records = s.records
                    agentsController.recordsLoaded = true
                    agentsController.recordsError = false
                    agentsController.defaultAgent = s["default"] || ""
                    agentsController.checks = s.checks || {}
                    agentsController.apps = s.apps || {}
                    agentsController.mode = s.mode || ""
                    agentsController.assetsDir = s.assets || ""
                    agentsController.localServers = s.local || []
                    agentsController.detected = s.detected || []
                } catch (e) {
                    agentsController.recordsError = true
                    console.warn("agents: bad state", e)
                }
            } else if (source.indexOf(agentsController.localSh + "probe ") === 0) {
                agentsController.probing = false
                try { agentsController.probeResult = JSON.parse(data.stdout) } catch (e) { agentsController.probeResult = { online: false, models: [] } }
            } else if (source === agentsController.updateCmd || source === agentsController.forceCmd) {
                agentsController.updating = false
                if (data["exit code"] !== 0) console.warn("agents: updater failed", data.stderr)
                agentsController.reload()
            } else {
                // An action finished: re-read now, and fetch limits after a sign-in change.
                agentsController.reload()
                agentsController.update(false)
            }
        }
    }

    Timer {   // the updater; tighter near a limit, like Omarchy's panel
        interval: (agentsController.nearLimit ? Math.min(180, agentsController.settings.refreshIntervalSec)
                                  : Math.max(30, agentsController.settings.refreshIntervalSec)) * 1000
        running: agentsController.keepUpdated; repeat: true; triggeredOnStart: true
        onTriggered: agentsController.update(false)
    }
    Timer {   // re-read records (Omarchy may write them too) and tick the countdowns
        interval: 60000; running: agentsController.keepUpdated || agentsController.opened; repeat: true
        onTriggered: { agentsController.now = Date.now(); agentsController.reload() }
    }
    function openPage() {
        now = Date.now()
        reload()
    }

    onOpenedChanged: {
        if (!ready) return
        if (opened) {
            openPage()
        } else {
            view = "list"
            addTile = null
            confirmKey = ""
            renameKey = ""
        }
    }

    property Component page: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 24
        collapseMarginsHint: true

        header: PlasmaExtras.PlasmoidHeading {
            RowLayout {
                anchors.fill: parent
                PlasmaComponents3.ToolButton {
                    visible: agentsController.view === "add"
                    icon.name: "go-previous"
                    onClicked: { agentsController.view = "list"; agentsController.addTile = null }
                    PlasmaComponents3.ToolTip.text: i18n("Back"); PlasmaComponents3.ToolTip.visible: hovered
                }
                ColumnLayout {
                    spacing: 0
                    Layout.fillWidth: true
                    Kirigami.Heading {
                        level: 3
                        visible: !agentsController.inTray || agentsController.view === "add"
                        text: agentsController.view === "add" ? i18n("Add an agent") : i18n("Agents")
                    }
                    PlasmaComponents3.Label {
                        visible: agentsController.view === "list"
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        text: i18n("Today: %1 tokens · %2 prompts", agentsController.fmtTokens(agentsController.todayTokens), agentsController.todayPrompts)
                    }
                }
                PlasmaComponents3.BusyIndicator {
                    visible: agentsController.updating
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium; Layout.preferredWidth: Layout.preferredHeight
                }
                PlasmaComponents3.ToolButton {
                    visible: agentsController.view === "list"
                    icon.name: "utilities-terminal"
                    onClicked: { agentsController.run("omarchy-agent --pick"); agentsController.dismiss() }
                    PlasmaComponents3.ToolTip.text: i18n("Start the default agent"); PlasmaComponents3.ToolTip.visible: hovered
                }
                PlasmaComponents3.ToolButton {
                    visible: agentsController.view === "list"
                    icon.name: "list-add"
                    onClicked: { agentsController.view = "add"; agentsController.reload() }
                    PlasmaComponents3.ToolTip.text: i18n("Add an agent"); PlasmaComponents3.ToolTip.visible: hovered
                }
                PlasmaComponents3.ToolButton {
                    visible: agentsController.view === "list"
                    icon.name: "view-refresh"
                    enabled: !agentsController.updating
                    onClicked: {
                        agentsController.reload()
                        agentsController.update(true)
                    }
                    PlasmaComponents3.ToolTip.text: i18n("Refresh now"); PlasmaComponents3.ToolTip.visible: hovered
                }
            }
        }

        // ------------------------------------------------------ agent list
        PlasmaComponents3.ScrollView {
            anchors.fill: parent
            visible: agentsController.view === "list"
            onVisibleChanged: if (agentsController.arcade && visible) listArrival.restart()
            Component.onCompleted: if (agentsController.arcade && visible) listArrival.start()
            NumberAnimation on opacity {
                id: listArrival
                running: false; from: 0; to: 1; duration: 240
            }
            ListView {
                id: list
                model: agentsController.lines
                spacing: Kirigami.Units.largeSpacing
                topMargin: Kirigami.Units.smallSpacing
                clip: true
                add: Transition {
                    enabled: agentsController.arcade
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 320 }
                }

                // Local model servers, after the subscriptions.
                footer: ColumnLayout {
                    width: ListView.view ? ListView.view.width - Kirigami.Units.largeSpacing : 0
                    x: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.largeSpacing
                    Item { implicitHeight: list.count > 0 ? Kirigami.Units.smallSpacing : 0 }
                    Repeater {
                        model: agentsController.localServers
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 0
                            RowLayout {
                                Layout.fillWidth: true
                                Image {
                                    property var candidates: agentsController.iconFor("local")
                                    property int idx: 0
                                    source: candidates[idx]
                                    onStatusChanged: if (status === Image.Error && idx + 1 < candidates.length) idx++
                                    sourceSize: Qt.size(Kirigami.Units.iconSizes.smallMedium, Kirigami.Units.iconSizes.smallMedium)
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                                }
                                PlasmaComponents3.Label { text: modelData.name; font.bold: true }
                                PlasmaComponents3.Label {
                                    text: modelData.model
                                    opacity: 0.7
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                                PlasmaComponents3.ToolButton {
                                    icon.name: "utilities-terminal"
                                    enabled: modelData.online
                                    onClicked: agentsController.openServer(modelData.id)
                                    PlasmaComponents3.ToolTip.text: modelData.online ? i18n("Open in opencode") : i18n("The server isn't answering")
                                    PlasmaComponents3.ToolTip.visible: hovered
                                }
                                PlasmaComponents3.ToolButton {
                                    icon.name: "edit-delete-remove"
                                    onClicked: agentsController.removeServer(modelData.id)
                                    PlasmaComponents3.ToolTip.text: i18n("Remove from the widget (the server keeps running)")
                                    PlasmaComponents3.ToolTip.visible: hovered
                                }
                            }
                            PlasmaComponents3.Label {
                                Layout.leftMargin: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing
                                font: Kirigami.Theme.smallFont
                                color: modelData.online ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                                text: (modelData.online ? i18n("Online") : i18n("Offline")) + " · " + agentsController.hostOf(modelData.url)
                            }
                        }
                    }
                }

                PlasmaExtras.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.gridUnit * 4
                    visible: list.count === 0 && agentsController.localServers.length === 0
                    iconName: "list-add"
                    text: agentsController.recordsError ? i18n("Could not load agents")
                        : agentsController.recordsLoaded ? i18n("No agents yet") : i18n("Loading connected agents…")
                    explanation: agentsController.recordsError ? i18n("Use Refresh to read your saved accounts again.")
                        : agentsController.recordsLoaded ? i18n("Sign in to a subscription to see its limits here.") : ""
                    helpfulAction: QQC2.Action {
                        enabled: agentsController.recordsLoaded && !agentsController.recordsError
                        text: i18n("Add an agent")
                        icon.name: "list-add"
                        onTriggered: agentsController.view = "add"
                    }
                }

                delegate: ColumnLayout {
                    id: line
                    required property var modelData
                    readonly property var l: modelData
                    readonly property string agentId: l.rec.id
                    readonly property int indent: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing
                    width: ListView.view.width - Kirigami.Units.largeSpacing
                    x: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    RowLayout {
                        Layout.fillWidth: true
                        Image {
                            property var candidates: agentsController.iconFor(line.agentId)
                            property int idx: 0
                            source: candidates[idx]
                            onStatusChanged: if (status === Image.Error && idx + 1 < candidates.length) idx++
                            sourceSize: Qt.size(Kirigami.Units.iconSizes.smallMedium, Kirigami.Units.iconSizes.smallMedium)
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        }
                        PlasmaComponents3.Label { text: agentsController.lineName(line.l); font.bold: true }
                        PlasmaComponents3.Label {
                            text: line.l.tier
                            opacity: 0.7
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        Kirigami.Icon {
                            visible: line.l.stale || line.l.help !== ""
                            source: "data-warning"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        }
                        PlasmaComponents3.ToolButton {   // the star: default agent
                            visible: agentsController.defaultIdFor(line.agentId) !== ""
                            icon.name: agentsController.starred(line.l) ? "starred-symbolic" : "non-starred-symbolic"
                            onClicked: agentsController.makeDefault(line.l)
                            PlasmaComponents3.ToolTip.text: agentsController.starred(line.l) ? i18n("Default agent") : i18n("Make default")
                            PlasmaComponents3.ToolTip.visible: hovered
                        }
                        PlasmaComponents3.ToolButton {
                            visible: agentsController.apps[line.agentId] !== undefined
                            icon.name: "video-display"
                            onClicked: agentsController.openDesktop(line.agentId)
                            PlasmaComponents3.ToolTip.text: i18n("Open the desktop app"); PlasmaComponents3.ToolTip.visible: hovered
                        }
                        PlasmaComponents3.ToolButton {
                            visible: agentsController.launches(line.agentId)
                            icon.name: "utilities-terminal"
                            onClicked: agentsController.openLine(line.l)
                            PlasmaComponents3.ToolTip.text: i18n("Open %1 in a terminal", line.l.rec.name)
                            PlasmaComponents3.ToolTip.visible: hovered
                        }
                        PlasmaComponents3.ToolButton {
                            id: more
                            icon.name: "overflow-menu"
                            onClicked: menu.popup(more, 0, more.height)
                            PlasmaComponents3.ToolTip.text: i18n("More"); PlasmaComponents3.ToolTip.visible: hovered && !menu.visible
                            PlasmaComponents3.Menu {
                                id: menu
                                PlasmaComponents3.MenuItem {
                                    visible: agentsController.onOmarchy && agentsController.launches(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Make a theme")
                                    icon.name: "preferences-desktop-theme"
                                    onTriggered: agentsController.makeWith(line.l, "theme")
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: agentsController.onOmarchy && agentsController.launches(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Make a plugin")
                                    icon.name: "preferences-plugin"
                                    onTriggered: agentsController.makeWith(line.l, "plugin")
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: agentsController.onOmarchy && agentsController.launches(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Make an app")
                                    icon.name: "applications-other"
                                    onTriggered: agentsController.makeWith(line.l, "app")
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: agentsController.onOmarchy && agentsController.launches(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Make a game")
                                    icon.name: "applications-games"
                                    onTriggered: agentsController.makeWith(line.l, "game")
                                }
                                PlasmaComponents3.MenuSeparator { visible: agentsController.onOmarchy && agentsController.launches(line.agentId); height: visible ? implicitHeight : 0 }
                                PlasmaComponents3.MenuItem {
                                    visible: line.l.account !== null && !line.l.account.active
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Use this account")
                                    icon.name: "system-switch-user"
                                    onTriggered: agentsController.useAccount(line.l)
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: line.l.account !== null
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Rename account…")
                                    icon.name: "edit-rename"
                                    onTriggered: agentsController.renameKey = line.l.key
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: agentsController.checks[line.agentId] === "additional"
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Add another account…")
                                    icon.name: "list-add-user"
                                    onTriggered: { agentsController.view = "add"; agentsController.addTile = { id: line.agentId, name: line.l.rec.name } }
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: agentsController.canSignIn(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Sign in again")
                                    icon.name: "unlock"
                                    onTriggered: agentsController.signInAgain(line.l)
                                }
                                PlasmaComponents3.MenuSeparator {}
                                PlasmaComponents3.MenuItem {
                                    text: agentsController.canSignIn(line.agentId) ? i18n("Remove sign-in…") : i18n("Hide")
                                    icon.name: agentsController.canSignIn(line.agentId) ? "edit-delete" : "view-hidden"
                                    onTriggered: agentsController.canSignIn(line.agentId) ? agentsController.confirmKey = line.l.key : agentsController.removeLine(line.l)
                                }
                            }
                        }
                    }

                    // Sign-in lapsed: Omarchy's "Sign-in required" link.
                    PlasmaComponents3.ToolButton {
                        visible: agentsController.signedOut(line.l) && agentsController.canSignIn(line.agentId)
                        Layout.leftMargin: line.indent
                        icon.name: "unlock"
                        text: i18n("Sign-in required")
                        onClicked: agentsController.signInAgain(line.l)
                    }

                    // Confirm removal inline.
                    RowLayout {
                        visible: agentsController.confirmKey === line.l.key
                        Layout.leftMargin: line.indent
                        PlasmaComponents3.Label {
                            text: line.l.account ? i18n("Forget this account's sign-in?") : i18n("Forget %1's sign-in?", line.l.rec.name)
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                        }
                        PlasmaComponents3.Button { text: i18n("Remove"); icon.name: "edit-delete"; onClicked: agentsController.removeLine(line.l) }
                        PlasmaComponents3.Button { text: i18n("Cancel"); onClicked: agentsController.confirmKey = "" }
                    }

                    // Rename inline.
                    RowLayout {
                        visible: agentsController.renameKey === line.l.key
                        Layout.leftMargin: line.indent
                        PlasmaComponents3.TextField {
                            id: renameField
                            Layout.fillWidth: true
                            text: line.l.account ? (line.l.account.label || "") : ""
                            onVisibleChanged: if (visible) { forceActiveFocus(); selectAll() }
                            onAccepted: agentsController.renameAccount(line.l, text)
                            Keys.onEscapePressed: agentsController.renameKey = ""
                        }
                        PlasmaComponents3.Button { text: i18n("Rename"); onClicked: agentsController.renameAccount(line.l, renameField.text) }
                    }

                    Repeater {
                        model: line.l.limits
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.leftMargin: line.indent
                            PlasmaComponents3.Label {
                                text: modelData.label
                                font: Kirigami.Theme.smallFont
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 6
                                elide: Text.ElideRight
                            }
                            PlasmaComponents3.ProgressBar {
                                Layout.fillWidth: true
                                from: 0; to: 1
                                value: Math.min(1, modelData.percent)
                                Kirigami.Theme.highlightColor: agentsController.meterColor(modelData.percent)
                                Behavior on value {
                                    enabled: agentsController.arcade
                                    NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
                                }
                            }
                            PlasmaComponents3.Label {
                                text: Math.round(modelData.percent * 100) + "%"
                                font: Kirigami.Theme.smallFont
                                horizontalAlignment: Text.AlignRight
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                            }
                            PlasmaComponents3.Label {
                                text: agentsController.resetText(modelData.resetsAt)
                                font: Kirigami.Theme.smallFont
                                opacity: 0.7
                                horizontalAlignment: Text.AlignRight
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 3
                            }
                        }
                    }

                    PlasmaComponents3.Label {
                        visible: text !== ""
                        text: line.l.help || line.l.status
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                        Layout.leftMargin: line.indent
                    }
                    PlasmaComponents3.Label {
                        visible: !line.l.account || line.l.account.active
                        text: Number(line.l.rec.todayTotalTokens || 0) > 0
                            ? i18n("Today: %1 tokens · %2 prompts · %3 sessions",
                                   agentsController.fmtTokens(Number(line.l.rec.todayTotalTokens || 0)),
                                   line.l.rec.todayPrompts || 0, line.l.rec.todaySessions || 0)
                            : i18n("Nothing today")
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        Layout.leftMargin: line.indent
                    }
                }
            }
        }

        // ------------------------------------------------------ add screen
        PlasmaComponents3.ScrollView {
            anchors.fill: parent
            visible: agentsController.view === "add"
            onVisibleChanged: if (agentsController.arcade && visible) addArrival.restart()
            NumberAnimation on opacity {
                id: addArrival
                running: false; from: 0; to: 1; duration: 240
            }
            contentWidth: availableWidth

            ColumnLayout {
                width: parent.width
                spacing: Kirigami.Units.largeSpacing

                // A further Claude/Codex/Grok account asks for its name first.
                ColumnLayout {
                    visible: agentsController.addTile !== null
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    PlasmaComponents3.Label {
                        text: agentsController.addTile ? i18n("Name the new %1 account", agentsController.addTile.name) : ""
                        font.bold: true
                    }
                    RowLayout {
                        PlasmaComponents3.TextField {
                            id: nameField
                            Layout.fillWidth: true
                            placeholderText: i18n("Work, Personal…")
                            onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                            onAccepted: if (text.trim() !== "") agentsController.startAdd(agentsController.addTile, text.trim())
                            Keys.onEscapePressed: agentsController.addTile = null
                        }
                        PlasmaComponents3.Button {
                            text: i18n("Sign in")
                            icon.name: "go-next"
                            enabled: nameField.text.trim() !== ""
                            onClicked: agentsController.startAdd(agentsController.addTile, nameField.text.trim())
                        }
                    }
                }

                Repeater {
                    model: agentsController.addTile === null ? agentsController.addSections : []
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        Kirigami.Heading { level: 5; text: modelData.title; opacity: 0.8 }
                        GridLayout {
                            columns: 4
                            columnSpacing: Kirigami.Units.smallSpacing
                            rowSpacing: Kirigami.Units.smallSpacing
                            Layout.fillWidth: true
                            Repeater {
                                model: modelData.tiles
                                delegate: PlasmaComponents3.ToolButton {
                                    id: tile
                                    required property var modelData
                                    readonly property string addState: agentsController.checks[modelData.as || modelData.id] || ""
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: Kirigami.Units.gridUnit * 4
                                    onClicked: agentsController.chooseTile(modelData)
                                    PlasmaComponents3.ToolTip.text: tile.addState === "additional"
                                        ? i18n("Add another %1 account", modelData.name)
                                        : (modelData.other ? i18n("Any other provider, signed in through OpenCode")
                                                           : i18n("Sign in to %1", modelData.name))
                                    PlasmaComponents3.ToolTip.visible: hovered
                                    contentItem: ColumnLayout {
                                        spacing: Kirigami.Units.smallSpacing
                                        Image {
                                            property var candidates: agentsController.iconFor(tile.modelData.icon || tile.modelData.id)
                                            property int idx: 0
                                            source: candidates[idx]
                                            onStatusChanged: if (status === Image.Error && idx + 1 < candidates.length) idx++
                                            sourceSize: Qt.size(Kirigami.Units.iconSizes.medium, Kirigami.Units.iconSizes.medium)
                                            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                                            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                        PlasmaComponents3.Label {
                                            text: tile.modelData.name
                                            font: Kirigami.Theme.smallFont
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignHCenter
                                            Layout.fillWidth: true
                                        }
                                        PlasmaComponents3.Label {
                                            visible: tile.addState === "additional"
                                            text: i18n("+ account")
                                            font: Kirigami.Theme.smallFont
                                            opacity: 0.6
                                            horizontalAlignment: Text.AlignHCenter
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Point at a model server that's already running.
                ColumnLayout {
                    visible: agentsController.addTile === null
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.largeSpacing
                    Layout.rightMargin: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Heading { level: 5; text: i18n("Use a local model server"); opacity: 0.8 }
                    Repeater {
                        model: agentsController.detected
                        delegate: PlasmaComponents3.ItemDelegate {
                            required property var modelData
                            Layout.fillWidth: true
                            icon.name: "list-add"
                            text: i18n("%1 · %2 · %3", modelData.name, modelData.models[0], agentsController.hostOf(modelData.url))
                            onClicked: agentsController.addServer(modelData.name, modelData.url, modelData.models[0])
                        }
                    }
                    PlasmaComponents3.Label {
                        visible: agentsController.detected.length === 0
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        text: i18n("Nothing found on the usual ports (llama.cpp 8080, Ollama 11434, LM Studio 1234, vLLM 8000). Start a server, or enter its address:")
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents3.TextField {
                            id: serverUrl
                            Layout.fillWidth: true
                            placeholderText: "http://localhost:8080/v1"
                            onAccepted: agentsController.probe(text)
                            onTextChanged: agentsController.probeResult = null
                        }
                        PlasmaComponents3.Button {
                            text: agentsController.probing ? i18n("Checking…") : i18n("Check")
                            enabled: !agentsController.probing && serverUrl.text.trim() !== ""
                            onClicked: agentsController.probe(serverUrl.text)
                        }
                    }
                    PlasmaComponents3.Label {
                        visible: agentsController.probeResult !== null && !agentsController.probeResult.online
                        text: i18n("No OpenAI-compatible server answered there.")
                        color: Kirigami.Theme.negativeTextColor
                        font: Kirigami.Theme.smallFont
                    }
                    RowLayout {
                        visible: agentsController.probeResult !== null && agentsController.probeResult.online
                        Layout.fillWidth: true
                        PlasmaComponents3.Label { text: i18n("Name:") }
                        PlasmaComponents3.TextField {
                            id: serverName
                            Layout.fillWidth: true
                            text: "Local"
                        }
                    }
                    Repeater {   // one row per model the server serves; choosing one adds it
                        model: agentsController.probeResult && agentsController.probeResult.online ? agentsController.probeResult.models : []
                        delegate: PlasmaComponents3.ItemDelegate {
                            required property string modelData
                            Layout.fillWidth: true
                            icon.name: "list-add"
                            text: i18n("Add %1", modelData)
                            enabled: serverName.text.trim() !== ""
                            onClicked: agentsController.addServer(serverName.text.trim(), agentsController.probeResult.url, modelData)
                        }
                    }
                }

                PlasmaComponents3.Label {
                    visible: agentsController.addTile === null
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    wrapMode: Text.Wrap
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                    text: i18n("Sign-in runs Omarchy's own setup in a terminal; the browser may open. The widget refreshes when it finishes.")
                }
            }
        }
    }
}
