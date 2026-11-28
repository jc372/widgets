// Power: battery, power draw and power profiles for Plasma on an Omarchy machine.
//  - Readings come from Omarchy's scripts when the machine has Omarchy, else from upower,
//    powerprofilesctl and /proc (code/state.sh); the graphs from UPower's own history.
//  - Profiles are set with code/profile.sh <ac|battery> <profile>, which remembers one per
//    power source (in Omarchy's place when Omarchy is installed); when the source changes the
//    widget applies the remembered one, as Omarchy's shell does under Hyprland.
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

    readonly property string stateScript: "'" + Qt.resolvedUrl("../code/state.sh").toString().replace("file://", "") + "'"
    readonly property string stateCmd: stateScript + " " + Plasmoid.configuration.historyHours
    readonly property string profileSh: "'" + Qt.resolvedUrl("../code/profile.sh").toString().replace("file://", "") + "'"
    // In the system tray: icon only (the tray sizes and hides it), and the tray draws the popup's title.
    readonly property bool inTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading) !== 0
    readonly property bool hasNerdFont: Qt.fontFamilies().indexOf("JetBrainsMono Nerd Font") >= 0
    readonly property string sourceCmd: "busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery"

    property var s: ({ battery: {}, profiles: [], saved: {}, system: {}, onBattery: false, rate: [], charge: [] })
    property bool loaded: false
    property var lastOnBattery: undefined
    property int runCount: 0

    readonly property var b: s.battery || {}
    readonly property bool present: loaded && b.percentage !== undefined
    readonly property real fraction: present ? Math.max(0, Math.min(1, parseFloat(b.percentage) / 100)) : 0
    readonly property string batState: b.state || ""
    readonly property string activeProfile: {
        var p = s.profiles || []
        for (var i = 0; i < p.length; i++) if (p[i].active) return p[i].name
        return ""
    }
    // Charging held back by a charge limit (Omarchy's "Threshold").
    readonly property bool thresholdActive: {
        if (!present || s.onBattery) return false
        if (batState === "discharging") return false
        if (batState === "pending-charge") return true
        if (batState === "fully-charged" && fraction < 0.99) return true
        if (batState !== "charging" || fraction >= 0.99) return false
        return parseFloat(b.rate || "0") <= 0.2
    }
    readonly property string mode: !present ? ""
        : thresholdActive ? i18n("Plugged in · charge limit reached")
        : s.onBattery ? i18n("On battery")
        : fraction >= 0.99 ? i18n("Fully charged") : i18n("Charging")

    // ------------------------------------------------------------ helpers
    function sq(x) { return "'" + String(x).replace(/'/g, "'\\''") + "'" }
    function run(cmd) { exec.connectSource(cmd + " >/dev/null 2>&1; : " + (++runCount)) }
    function reload() { exec.connectSource(stateCmd) }
    function glyph() {   // Omarchy's battery glyphs (Nerd Font)
        if (!present) return "\u{F0091}"
        var charging = ["\u{F089C}", "\u{F0086}", "\u{F0087}", "\u{F0088}", "\u{F089D}", "\u{F0089}", "\u{F089E}", "\u{F008A}", "\u{F008B}", "\u{F0085}"]
        var normal = ["\u{F007A}", "\u{F007B}", "\u{F007C}", "\u{F007D}", "\u{F007E}", "\u{F007F}", "\u{F0080}", "\u{F0081}", "\u{F0082}", "\u{F0079}"]
        var i = Math.max(0, Math.min(9, Math.floor(fraction * 10)))
        // On AC the icon always shows charging, also while a charge limit holds the battery
        // (Omarchy shows the plain battery then; plugged in should look plugged in).
        if (s.onBattery) return normal[i]
        if (batState === "fully-charged" || fraction >= 0.99) return "\u{F0085}"
        return charging[i]
    }
    function breezeIcon() {
        if (!present) return "battery-missing"
        var level = ("00" + Math.round(fraction * 10) * 10).slice(-3)
        return "battery-" + level + (!s.onBattery ? "-charging" : "")
    }
    function profileLabel(p) {
        return p === "power-saver" ? i18n("Power Saver") : p === "balanced" ? i18n("Balanced")
             : p === "performance" ? i18n("Performance") : p
    }
    function profileIcon(p) {
        return p === "power-saver" ? "battery-profile-powersave" : p === "performance" ? "battery-profile-performance" : "battery-profile-balanced"
    }
    function setProfile(p) {
        if (p === activeProfile) return
        run(profileSh + " " + (s.onBattery ? "battery" : "ac") + " " + sq(p))
    }
    // The battery icon's colour: green while plugged in, so charging stands out; amber and red
    // when low on battery; the normal text colour otherwise.
    function iconColor() {
        if (present && !s.onBattery) return Kirigami.Theme.positiveTextColor
        return lowColor()
    }
    function lowColor() {
        return fraction <= 0.1 && s.onBattery ? Kirigami.Theme.negativeTextColor
             : fraction <= 0.2 && s.onBattery ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
    }

    Plasmoid.icon: "battery-profile-balanced"
    Plasmoid.status: present && s.onBattery && fraction <= 0.1 ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    toolTipMainText: present ? i18n("Battery %1", b.percentage) + " · " + mode : i18n("Power")
    toolTipSubText: present
        ? (b.rate ? (s.onBattery ? i18n("Drawing %1", b.rate) : i18n("Charging at %1", b.rate)) : "")
          + (b.time ? " · " + (s.onBattery ? i18n("%1 left", b.time) : i18n("%1 to full", b.time)) : "")
          + "\n" + i18n("Power profile: %1", profileLabel(activeProfile))
        : ""

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.stateCmd) {
                try { root.s = JSON.parse(data.stdout); root.loaded = true } catch (e) { console.warn("power: bad state", e, data.stderr) }
            } else if (source === root.sourceCmd) {
                var onBattery = String(data.stdout).trim() === "b true"
                if (root.lastOnBattery !== undefined && onBattery !== root.lastOnBattery && Plasmoid.configuration.autoSwitch)
                    root.run(root.profileSh + " " + (onBattery ? "battery" : "ac"))
                if (root.lastOnBattery !== undefined && onBattery !== root.lastOnBattery) root.reload()
                root.lastOnBattery = onBattery
            } else {
                root.reload()   // an action finished
            }
        }
    }

    Timer {   // power source watch: cheap, so it can be quick
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exec.connectSource(root.sourceCmd)
    }
    Timer {   // readings: every 5 s while open, every 20 s in the panel
        interval: root.expanded ? 5000 : 20000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.reload()
    }
    onExpandedChanged: if (root.expanded) reload()

    // ------------------------------------------------------------ panel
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
                visible: !root.hasNerdFont
                Layout.fillHeight: true
                Layout.preferredWidth: height
                source: root.breezeIcon()
                active: compact.containsMouse
                // Tint the monochrome Breeze battery like the glyph: green while plugged in.
                isMask: true
                color: compact.containsMouse ? Kirigami.Theme.highlightColor : root.iconColor()
            }
            PlasmaComponents3.Label {
                visible: root.hasNerdFont
                Layout.fillHeight: true
                text: root.glyph()
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(Math.min(compact.height, Kirigami.Units.iconSizes.medium) * 0.8)
                verticalAlignment: Text.AlignVCenter
                color: compact.containsMouse ? Kirigami.Theme.highlightColor : root.iconColor()
            }
            PlasmaComponents3.Label {
                visible: !root.inTray && root.present && Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                         && (Plasmoid.configuration.showPercentage || Plasmoid.configuration.showRate)
                text: [Plasmoid.configuration.showPercentage ? root.b.percentage : "",
                       Plasmoid.configuration.showRate && root.b.rate && root.s.onBattery ? root.b.rate : ""]
                      .filter(function(x) { return x }).join(" · ")
                color: root.lowColor()
            }
        }
    }

    // ------------------------------------------------------------ popup
    fullRepresentation: PlasmaExtras.Representation {
        id: popup
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        // Sized from the content as laid out at its real width, so wrapped text counts; a
        // screen too short for it scrolls instead of cutting the bottom off.
        Layout.preferredHeight: page.implicitHeight + (header ? header.implicitHeight : 0) + Kirigami.Units.smallSpacing
        Layout.minimumHeight: Math.min(Layout.preferredHeight, Kirigami.Units.gridUnit * 18)
        collapseMarginsHint: true

        header: PlasmaExtras.PlasmoidHeading {
            RowLayout {
                anchors.fill: parent
                Kirigami.Heading { level: 3; text: i18n("Power"); visible: !root.inTray }
                Item { Layout.fillWidth: true }
                PlasmaComponents3.ToolButton {
                    icon.name: "view-statistics"
                    onClicked: { root.run("setsid -f kinfocenter kcm_energyinfo"); root.expanded = false }
                    PlasmaComponents3.ToolTip.text: i18n("Energy information"); PlasmaComponents3.ToolTip.visible: hovered
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "configure"
                    onClicked: { root.run("setsid -f kcmshell6 kcm_powerdevilprofilesconfig"); root.expanded = false }
                    PlasmaComponents3.ToolTip.text: i18n("Energy saving settings"); PlasmaComponents3.ToolTip.visible: hovered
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
                visible: root.loaded && !root.present
                Layout.fillWidth: true
                iconName: "battery-missing"
                text: i18n("No battery found")
            }

            // Hero: charge, state, draw and time.
            RowLayout {
                visible: root.present
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Icon {
                    visible: !root.hasNerdFont
                    source: root.breezeIcon()
                    isMask: true
                    color: root.iconColor()
                    Layout.preferredWidth: Kirigami.Units.iconSizes.large
                    Layout.preferredHeight: Kirigami.Units.iconSizes.large
                }
                PlasmaComponents3.Label {
                    visible: root.hasNerdFont
                    text: root.glyph()
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Kirigami.Units.gridUnit * 2.5
                    color: root.iconColor()
                }
                ColumnLayout {
                    spacing: 0
                    Layout.fillWidth: true
                    PlasmaComponents3.Label { text: root.b.percentage || "—"; font.pixelSize: Kirigami.Units.gridUnit * 1.6; font.bold: true }
                    PlasmaComponents3.Label { text: root.mode; opacity: 0.7 }
                }
                ColumnLayout {
                    spacing: 0
                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignRight
                        text: root.b.rate || "—"
                        font.pixelSize: Kirigami.Units.gridUnit * 1.6
                        font.bold: true
                    }
                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignRight
                        opacity: 0.7
                        text: !root.b.time ? (root.s.onBattery ? i18n("draw") : i18n("charge rate"))
                            : root.s.onBattery ? i18n("%1 left", root.b.time) : i18n("%1 to full", root.b.time)
                    }
                }
            }

            // Power profile switch.
            ColumnLayout {
                visible: (root.s.profiles || []).length > 0
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Heading { level: 5; text: i18n("Power profile"); opacity: 0.8 }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Repeater {
                        model: root.s.profiles || []
                        delegate: PlasmaComponents3.ToolButton {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            display: PlasmaComponents3.AbstractButton.TextUnderIcon
                            icon.name: root.profileIcon(modelData.name)
                            text: root.profileLabel(modelData.name)
                            checkable: true
                            checked: modelData.active
                            onClicked: root.setProfile(modelData.name)
                        }
                    }
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    text: i18n("Remembered per power source. On battery: %1 · On AC: %2",
                               root.profileLabel(root.s.saved.battery || "balanced"),
                               root.profileLabel(root.s.saved.ac || "balanced"))
                          + (Plasmoid.configuration.autoSwitch ? "" : " " + i18n("(auto-switch off)"))
                }
            }

            // History graph from UPower.
            ColumnLayout {
                visible: root.present
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                RowLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: [{ key: "rate", label: i18n("Power draw") }, { key: "charge", label: i18n("Charge") }]
                        delegate: PlasmaComponents3.ToolButton {
                            required property var modelData
                            text: modelData.label
                            checkable: true
                            checked: Plasmoid.configuration.graph === modelData.key
                            onClicked: { Plasmoid.configuration.graph = modelData.key; graph.requestPaint() }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Repeater {
                        model: [1, 4, 12, 24]
                        delegate: PlasmaComponents3.ToolButton {
                            required property int modelData
                            text: i18nc("hours", "%1h", modelData)
                            checkable: true
                            checked: Plasmoid.configuration.historyHours === modelData
                            onClicked: { Plasmoid.configuration.historyHours = modelData; root.reload() }
                        }
                    }
                }
                Canvas {
                    id: graph
                    Layout.fillWidth: true
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 6
                    readonly property bool isRate: Plasmoid.configuration.graph !== "charge"
                    readonly property var points: isRate ? (root.s.rate || []) : (root.s.charge || [])
                    readonly property real topValue: {
                        if (!isRate) return 100
                        var m = 0
                        for (var i = 0; i < points.length; i++) m = Math.max(m, points[i][1])
                        return Math.max(5, Math.ceil(m / 5) * 5)
                    }
                    onPointsChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    property color line: Kirigami.Theme.highlightColor
                    property color grid: Kirigami.Theme.disabledTextColor
                    property color text: Kirigami.Theme.textColor
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        var w = width, h = height, pad = Kirigami.Units.gridUnit * 1.6
                        var gw = w - pad, now = Date.now() / 1000, span = Plasmoid.configuration.historyHours * 3600
                        // grid and labels
                        ctx.strokeStyle = grid; ctx.globalAlpha = 0.35; ctx.lineWidth = 1
                        ctx.fillStyle = text; ctx.font = Math.round(Kirigami.Theme.smallFont.pixelSize || 10) + "px sans-serif"
                        for (var g = 0; g <= 2; g++) {
                            var y = Math.round(h - 1 - (h - 2) * g / 2) + 0.5
                            ctx.beginPath(); ctx.moveTo(pad, y); ctx.lineTo(w, y); ctx.stroke()
                            ctx.globalAlpha = 0.7
                            ctx.fillText(Math.round(topValue * g / 2) + (isRate ? "W" : "%"), 0, Math.max(10, y + 3))
                            ctx.globalAlpha = 0.35
                        }
                        ctx.globalAlpha = 1
                        if (points.length < 2) return
                        function X(t) { return pad + gw * Math.max(0, (t - (now - span))) / span }
                        function Y(v) { return h - 1 - (h - 2) * Math.min(1, v / topValue) }
                        ctx.beginPath()
                        var started = false
                        for (var i = 0; i < points.length; i++) {
                            if (points[i][0] < now - span) continue
                            var x = X(points[i][0]), yy = Y(points[i][1])
                            if (!started) { ctx.moveTo(x, h - 1); ctx.lineTo(x, yy); started = true } else ctx.lineTo(x, yy)
                        }
                        if (!started) return
                        ctx.lineTo(X(points[points.length - 1][0]), h - 1)
                        ctx.closePath()
                        ctx.fillStyle = line; ctx.globalAlpha = 0.2; ctx.fill()
                        ctx.globalAlpha = 1; ctx.strokeStyle = line; ctx.lineWidth = 1.5
                        ctx.beginPath(); started = false
                        for (var j = 0; j < points.length; j++) {
                            if (points[j][0] < now - span) continue
                            var x2 = X(points[j][0]), y2 = Y(points[j][1])
                            if (!started) { ctx.moveTo(x2, y2); started = true } else ctx.lineTo(x2, y2)
                        }
                        ctx.stroke()
                    }
                }
            }

            // Details, as Omarchy's panel lists them.
            GridLayout {
                visible: root.present
                Layout.fillWidth: true
                columns: 4
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                PlasmaComponents3.Label { text: i18n("Capacity"); opacity: 0.7 }
                PlasmaComponents3.Label { text: root.b.size || "—"; Layout.fillWidth: true }
                PlasmaComponents3.Label { text: i18n("Cycles"); opacity: 0.7 }
                PlasmaComponents3.Label { text: root.b.cycles || "—"; Layout.fillWidth: true }
                PlasmaComponents3.Label { text: i18n("Charge limit"); opacity: 0.7 }
                PlasmaComponents3.Label { text: root.b.threshold || i18n("none") }
                PlasmaComponents3.Label { text: i18n("CPU"); opacity: 0.7 }
                PlasmaComponents3.Label { text: (root.s.system || {}).cpu || "—" }
                PlasmaComponents3.Label { text: i18n("Memory"); opacity: 0.7 }
                PlasmaComponents3.Label { text: (root.s.system || {}).memory || "—"; Layout.columnSpan: 3 }
            }

        }
        }
        }
    }
}
