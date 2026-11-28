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
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // ------------------------------------------------------------ constants
    readonly property string codeDir: Qt.resolvedUrl("../code/").toString().replace("file://", "")
    readonly property string stateCmd: "'" + codeDir + "state.sh'"
    // Every Omarchy command goes through run.sh, which picks the machine's Omarchy
    // or the bundled copies (see code/env.sh).
    readonly property string runSh: "'" + codeDir + "run.sh' "
    readonly property string updateCmd: runSh + "omarchy-agent-usage-update"
    readonly property string forceCmd: runSh + "'omarchy-agent-usage-update --force'"
    // Where Omarchy's agent logos are, from state.sh: the machine's Omarchy or the bundled copy. Empty until
    // the first reading, and no logo is asked for until then (a guessed path logs errors where it's missing).
    readonly property string assets: assetsDir ? "file://" + assetsDir + "/" : ""
    property string assetsDir: ""
    property string mode: ""   // omarchy | kde
    readonly property bool onOmarchy: mode === "omarchy"
    // In the system tray: icon only (the tray sizes and hides it), and the tray draws the popup's title.
    readonly property bool inTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading) !== 0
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
    readonly property string localSh: "'" + codeDir + "local.sh' "

    readonly property var hidden: Plasmoid.configuration.hiddenAgents || []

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

    Plasmoid.status: nearLimit ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    Plasmoid.icon: "code-context"
    toolTipMainText: i18n("Agents")
    toolTipSubText: worst
        ? i18n("%1 %2: %3% used, resets in %4", worst.agent, worst.label, Math.round(worst.percent * 100), resetText(worst.resetsAt))
          + "\n" + i18n("Today: %1 tokens, %2 prompts", fmtTokens(todayTokens), todayPrompts)
        : i18n("No signed-in agents")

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
        if (!assets) return [""]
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
    function reload() { exec.run(stateCmd) }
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
        root.expanded = false
    }
    function makeWith(l, kind) {
        run(withAccount(l, "omarchy-agent-make " + agentArgs(l.rec.id) + " " + kind))
        root.expanded = false
    }
    function openDesktop(id) {
        run("setsid -f gtk-launch " + sq(apps[id]))
        root.expanded = false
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
        root.expanded = false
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
    function openServer(id) { run(localSh + "open " + sq(id)); root.expanded = false }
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
        Plasmoid.configuration.hiddenAgents = h
    }
    function chooseTile(t) {
        if (t.other) {
            terminal("opencode auth login && { [[ -n $(omarchy-default-agent) ]] || omarchy-default-agent --select opencode; }")
            setHidden("opencode", false)
            view = "list"; root.expanded = false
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
        root.expanded = false
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        function run(cmd) { connectSource(cmd) }
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.stateCmd) {
                try {
                    var s = JSON.parse(data.stdout)
                    root.records = s.records || []
                    root.defaultAgent = s["default"] || ""
                    root.checks = s.checks || {}
                    root.apps = s.apps || {}
                    root.mode = s.mode || ""
                    root.assetsDir = s.assets || ""
                    root.localServers = s.local || []
                    root.detected = s.detected || []
                } catch (e) { console.warn("agents: bad state", e, data.stderr) }
            } else if (source.indexOf(root.localSh + "probe ") === 0) {
                root.probing = false
                try { root.probeResult = JSON.parse(data.stdout) } catch (e) { root.probeResult = { online: false, models: [] } }
            } else if (source === root.updateCmd || source === root.forceCmd) {
                root.updating = false
                if (data["exit code"] !== 0) console.warn("agents: updater failed", data.stderr)
                root.reload()
            } else {
                // An action finished: re-read now, and fetch limits after a sign-in change.
                root.reload()
                root.update(false)
            }
        }
    }

    Timer {   // the updater; tighter near a limit, like Omarchy's panel
        interval: (root.nearLimit ? Math.min(180, Plasmoid.configuration.refreshIntervalSec)
                                  : Math.max(30, Plasmoid.configuration.refreshIntervalSec)) * 1000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.update(false)
    }
    Timer {   // re-read records (Omarchy may write them too) and tick the countdowns
        interval: 60000; running: true; repeat: true
        onTriggered: { root.now = Date.now(); root.reload() }
    }
    onExpandedChanged: {
        if (root.expanded) { now = Date.now(); reload() }
        else { view = "list"; addTile = null; confirmKey = ""; renameKey = "" }
    }

    // ------------------------------------------------------------ the panel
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
                visible: root.hasNerdFont
                Layout.fillHeight: true
                text: "\u{F16A3}"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(Math.min(compact.height, Kirigami.Units.iconSizes.medium) * 0.8)
                verticalAlignment: Text.AlignVCenter
                color: root.nearLimit ? Kirigami.Theme.negativeTextColor
                     : compact.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            }
            Kirigami.Icon {             // without the Nerd Font: the widget's own robot, tinted
                visible: !root.hasNerdFont
                Layout.fillHeight: true
                Layout.preferredWidth: height
                source: Qt.resolvedUrl("../images/robot.svg")
                isMask: true
                color: root.nearLimit ? Kirigami.Theme.negativeTextColor
                     : compact.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            }
            PlasmaComponents3.Label {
                visible: !root.inTray && root.worst !== null && Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                text: root.worst ? Math.round(root.worst.percent * 100) + "%" : ""
                color: root.nearLimit ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
        }
    }

    // --------------------------------------------------------------- popup
    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 24
        collapseMarginsHint: true

        header: PlasmaExtras.PlasmoidHeading {
            RowLayout {
                anchors.fill: parent
                PlasmaComponents3.ToolButton {
                    visible: root.view === "add"
                    icon.name: "go-previous"
                    onClicked: { root.view = "list"; root.addTile = null }
                    PlasmaComponents3.ToolTip.text: i18n("Back"); PlasmaComponents3.ToolTip.visible: hovered
                }
                ColumnLayout {
                    spacing: 0
                    Layout.fillWidth: true
                    Kirigami.Heading {
                        level: 3
                        visible: !root.inTray || root.view === "add"
                        text: root.view === "add" ? i18n("Add an agent") : i18n("Agents")
                    }
                    PlasmaComponents3.Label {
                        visible: root.view === "list"
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        text: i18n("Today: %1 tokens · %2 prompts", root.fmtTokens(root.todayTokens), root.todayPrompts)
                    }
                }
                PlasmaComponents3.BusyIndicator {
                    visible: root.updating
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium; Layout.preferredWidth: Layout.preferredHeight
                }
                PlasmaComponents3.ToolButton {
                    visible: root.view === "list"
                    icon.name: "utilities-terminal"
                    onClicked: { root.run("omarchy-agent --pick"); root.expanded = false }
                    PlasmaComponents3.ToolTip.text: i18n("Start the default agent"); PlasmaComponents3.ToolTip.visible: hovered
                }
                PlasmaComponents3.ToolButton {
                    visible: root.view === "list"
                    icon.name: "list-add"
                    onClicked: { root.view = "add"; root.reload() }
                    PlasmaComponents3.ToolTip.text: i18n("Add an agent"); PlasmaComponents3.ToolTip.visible: hovered
                }
                PlasmaComponents3.ToolButton {
                    visible: root.view === "list"
                    icon.name: "view-refresh"
                    enabled: !root.updating
                    onClicked: root.update(true)
                    PlasmaComponents3.ToolTip.text: i18n("Refresh now"); PlasmaComponents3.ToolTip.visible: hovered
                }
            }
        }

        // ------------------------------------------------------ agent list
        PlasmaComponents3.ScrollView {
            anchors.fill: parent
            visible: root.view === "list"
            ListView {
                id: list
                model: root.lines
                spacing: Kirigami.Units.largeSpacing
                topMargin: Kirigami.Units.smallSpacing
                clip: true

                // Local model servers, after the subscriptions.
                footer: ColumnLayout {
                    width: ListView.view ? ListView.view.width - Kirigami.Units.largeSpacing : 0
                    x: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.largeSpacing
                    Item { implicitHeight: list.count > 0 ? Kirigami.Units.smallSpacing : 0 }
                    Repeater {
                        model: root.localServers
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 0
                            RowLayout {
                                Layout.fillWidth: true
                                Image {
                                    property var candidates: root.iconFor("local")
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
                                    onClicked: root.openServer(modelData.id)
                                    PlasmaComponents3.ToolTip.text: modelData.online ? i18n("Open in opencode") : i18n("The server isn't answering")
                                    PlasmaComponents3.ToolTip.visible: hovered
                                }
                                PlasmaComponents3.ToolButton {
                                    icon.name: "edit-delete-remove"
                                    onClicked: root.removeServer(modelData.id)
                                    PlasmaComponents3.ToolTip.text: i18n("Remove from the widget (the server keeps running)")
                                    PlasmaComponents3.ToolTip.visible: hovered
                                }
                            }
                            PlasmaComponents3.Label {
                                Layout.leftMargin: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing
                                font: Kirigami.Theme.smallFont
                                color: modelData.online ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                                text: (modelData.online ? i18n("Online") : i18n("Offline")) + " · " + root.hostOf(modelData.url)
                            }
                        }
                    }
                }

                PlasmaExtras.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.gridUnit * 4
                    visible: list.count === 0 && root.localServers.length === 0
                    iconName: "list-add"
                    text: i18n("No agents yet")
                    explanation: i18n("Sign in to a subscription to see its limits here.")
                    helpfulAction: QQC2.Action { text: i18n("Add an agent"); icon.name: "list-add"; onTriggered: root.view = "add" }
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
                            property var candidates: root.iconFor(line.agentId)
                            property int idx: 0
                            source: candidates[idx]
                            onStatusChanged: if (status === Image.Error && idx + 1 < candidates.length) idx++
                            sourceSize: Qt.size(Kirigami.Units.iconSizes.smallMedium, Kirigami.Units.iconSizes.smallMedium)
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        }
                        PlasmaComponents3.Label { text: root.lineName(line.l); font.bold: true }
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
                            visible: root.defaultIdFor(line.agentId) !== ""
                            icon.name: root.starred(line.l) ? "starred-symbolic" : "non-starred-symbolic"
                            onClicked: root.makeDefault(line.l)
                            PlasmaComponents3.ToolTip.text: root.starred(line.l) ? i18n("Default agent") : i18n("Make default")
                            PlasmaComponents3.ToolTip.visible: hovered
                        }
                        PlasmaComponents3.ToolButton {
                            visible: root.apps[line.agentId] !== undefined
                            icon.name: "video-display"
                            onClicked: root.openDesktop(line.agentId)
                            PlasmaComponents3.ToolTip.text: i18n("Open the desktop app"); PlasmaComponents3.ToolTip.visible: hovered
                        }
                        PlasmaComponents3.ToolButton {
                            visible: root.launches(line.agentId)
                            icon.name: "utilities-terminal"
                            onClicked: root.openLine(line.l)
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
                                    visible: root.onOmarchy && root.launches(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Make a theme")
                                    icon.name: "preferences-desktop-theme"
                                    onTriggered: root.makeWith(line.l, "theme")
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: root.onOmarchy && root.launches(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Make a plugin")
                                    icon.name: "preferences-plugin"
                                    onTriggered: root.makeWith(line.l, "plugin")
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: root.onOmarchy && root.launches(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Make an app")
                                    icon.name: "applications-other"
                                    onTriggered: root.makeWith(line.l, "app")
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: root.onOmarchy && root.launches(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Make a game")
                                    icon.name: "applications-games"
                                    onTriggered: root.makeWith(line.l, "game")
                                }
                                PlasmaComponents3.MenuSeparator { visible: root.onOmarchy && root.launches(line.agentId); height: visible ? implicitHeight : 0 }
                                PlasmaComponents3.MenuItem {
                                    visible: line.l.account !== null && !line.l.account.active
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Use this account")
                                    icon.name: "system-switch-user"
                                    onTriggered: root.useAccount(line.l)
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: line.l.account !== null
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Rename account…")
                                    icon.name: "edit-rename"
                                    onTriggered: root.renameKey = line.l.key
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: root.checks[line.agentId] === "additional"
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Add another account…")
                                    icon.name: "list-add-user"
                                    onTriggered: { root.view = "add"; root.addTile = { id: line.agentId, name: line.l.rec.name } }
                                }
                                PlasmaComponents3.MenuItem {
                                    visible: root.canSignIn(line.agentId)
                                    height: visible ? implicitHeight : 0
                                    text: i18n("Sign in again")
                                    icon.name: "unlock"
                                    onTriggered: root.signInAgain(line.l)
                                }
                                PlasmaComponents3.MenuSeparator {}
                                PlasmaComponents3.MenuItem {
                                    text: root.canSignIn(line.agentId) ? i18n("Remove sign-in…") : i18n("Hide")
                                    icon.name: root.canSignIn(line.agentId) ? "edit-delete" : "view-hidden"
                                    onTriggered: root.canSignIn(line.agentId) ? root.confirmKey = line.l.key : root.removeLine(line.l)
                                }
                            }
                        }
                    }

                    // Sign-in lapsed: Omarchy's "Sign-in required" link.
                    PlasmaComponents3.ToolButton {
                        visible: root.signedOut(line.l) && root.canSignIn(line.agentId)
                        Layout.leftMargin: line.indent
                        icon.name: "unlock"
                        text: i18n("Sign-in required")
                        onClicked: root.signInAgain(line.l)
                    }

                    // Confirm removal inline.
                    RowLayout {
                        visible: root.confirmKey === line.l.key
                        Layout.leftMargin: line.indent
                        PlasmaComponents3.Label {
                            text: line.l.account ? i18n("Forget this account's sign-in?") : i18n("Forget %1's sign-in?", line.l.rec.name)
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                        }
                        PlasmaComponents3.Button { text: i18n("Remove"); icon.name: "edit-delete"; onClicked: root.removeLine(line.l) }
                        PlasmaComponents3.Button { text: i18n("Cancel"); onClicked: root.confirmKey = "" }
                    }

                    // Rename inline.
                    RowLayout {
                        visible: root.renameKey === line.l.key
                        Layout.leftMargin: line.indent
                        PlasmaComponents3.TextField {
                            id: renameField
                            Layout.fillWidth: true
                            text: line.l.account ? (line.l.account.label || "") : ""
                            onVisibleChanged: if (visible) { forceActiveFocus(); selectAll() }
                            onAccepted: root.renameAccount(line.l, text)
                            Keys.onEscapePressed: root.renameKey = ""
                        }
                        PlasmaComponents3.Button { text: i18n("Rename"); onClicked: root.renameAccount(line.l, renameField.text) }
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
                                Kirigami.Theme.highlightColor: root.meterColor(modelData.percent)
                            }
                            PlasmaComponents3.Label {
                                text: Math.round(modelData.percent * 100) + "%"
                                font: Kirigami.Theme.smallFont
                                horizontalAlignment: Text.AlignRight
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                            }
                            PlasmaComponents3.Label {
                                text: root.resetText(modelData.resetsAt)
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
                                   root.fmtTokens(Number(line.l.rec.todayTotalTokens || 0)),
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
            visible: root.view === "add"
            contentWidth: availableWidth

            ColumnLayout {
                width: parent.width
                spacing: Kirigami.Units.largeSpacing

                // A further Claude/Codex/Grok account asks for its name first.
                ColumnLayout {
                    visible: root.addTile !== null
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    PlasmaComponents3.Label {
                        text: root.addTile ? i18n("Name the new %1 account", root.addTile.name) : ""
                        font.bold: true
                    }
                    RowLayout {
                        PlasmaComponents3.TextField {
                            id: nameField
                            Layout.fillWidth: true
                            placeholderText: i18n("Work, Personal…")
                            onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                            onAccepted: if (text.trim() !== "") root.startAdd(root.addTile, text.trim())
                            Keys.onEscapePressed: root.addTile = null
                        }
                        PlasmaComponents3.Button {
                            text: i18n("Sign in")
                            icon.name: "go-next"
                            enabled: nameField.text.trim() !== ""
                            onClicked: root.startAdd(root.addTile, nameField.text.trim())
                        }
                    }
                }

                Repeater {
                    model: root.addTile === null ? root.addSections : []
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
                                    readonly property string addState: root.checks[modelData.as || modelData.id] || ""
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: Kirigami.Units.gridUnit * 4
                                    onClicked: root.chooseTile(modelData)
                                    PlasmaComponents3.ToolTip.text: tile.addState === "additional"
                                        ? i18n("Add another %1 account", modelData.name)
                                        : (modelData.other ? i18n("Any other provider, signed in through OpenCode")
                                                           : i18n("Sign in to %1", modelData.name))
                                    PlasmaComponents3.ToolTip.visible: hovered
                                    contentItem: ColumnLayout {
                                        spacing: Kirigami.Units.smallSpacing
                                        Image {
                                            property var candidates: root.iconFor(tile.modelData.icon || tile.modelData.id)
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
                    visible: root.addTile === null
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.largeSpacing
                    Layout.rightMargin: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Heading { level: 5; text: i18n("Use a local model server"); opacity: 0.8 }
                    Repeater {
                        model: root.detected
                        delegate: PlasmaComponents3.ItemDelegate {
                            required property var modelData
                            Layout.fillWidth: true
                            icon.name: "list-add"
                            text: i18n("%1 · %2 · %3", modelData.name, modelData.models[0], root.hostOf(modelData.url))
                            onClicked: root.addServer(modelData.name, modelData.url, modelData.models[0])
                        }
                    }
                    PlasmaComponents3.Label {
                        visible: root.detected.length === 0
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
                            onAccepted: root.probe(text)
                            onTextChanged: root.probeResult = null
                        }
                        PlasmaComponents3.Button {
                            text: root.probing ? i18n("Checking…") : i18n("Check")
                            enabled: !root.probing && serverUrl.text.trim() !== ""
                            onClicked: root.probe(serverUrl.text)
                        }
                    }
                    PlasmaComponents3.Label {
                        visible: root.probeResult !== null && !root.probeResult.online
                        text: i18n("No OpenAI-compatible server answered there.")
                        color: Kirigami.Theme.negativeTextColor
                        font: Kirigami.Theme.smallFont
                    }
                    RowLayout {
                        visible: root.probeResult !== null && root.probeResult.online
                        Layout.fillWidth: true
                        PlasmaComponents3.Label { text: i18n("Name:") }
                        PlasmaComponents3.TextField {
                            id: serverName
                            Layout.fillWidth: true
                            text: "Local"
                        }
                    }
                    Repeater {   // one row per model the server serves; choosing one adds it
                        model: root.probeResult && root.probeResult.online ? root.probeResult.models : []
                        delegate: PlasmaComponents3.ItemDelegate {
                            required property string modelData
                            Layout.fillWidth: true
                            icon.name: "list-add"
                            text: i18n("Add %1", modelData)
                            enabled: serverName.text.trim() !== ""
                            onClicked: root.addServer(serverName.text.trim(), root.probeResult.url, modelData)
                        }
                    }
                }

                PlasmaComponents3.Label {
                    visible: root.addTile === null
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
