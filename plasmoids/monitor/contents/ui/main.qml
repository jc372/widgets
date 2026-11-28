pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property string monitorIcon: "utilities-system-monitor"
    readonly property bool hasNerdFont: Qt.fontFamilies().indexOf("JetBrainsMono Nerd Font") >= 0
    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    function localPath(url) {
        return decodeURIComponent(url.toString().replace(/^file:\/\//, ""))
    }

    // A driver whose firmware stops answering makes sysfs reads hang; the timeout keeps one stuck
    // sample from leaving a request pending (and the widget frozen) until Plasma restarts.
    readonly property string sampleScript: "timeout -k 2s 12s " + shellQuote(localPath(Qt.resolvedUrl("../code/sample.sh")))
    readonly property string diskScanner: shellQuote(localPath(Qt.resolvedUrl("../code/diskmap.py")))
    property string pendingScan: ""
    property string pendingBattery: ""
    property string pendingFans: ""
    property string pendingSystem: ""
    property int requestedBatteryHours: 1
    property string pending: ""
    property bool pendingQuick: false
    property int requestNumber: 0
    property var preview: null
    property real previewCpu: -1
    property bool previewFailed: false
    property real previewReceived: 0
    readonly property var hotSensors: preview ? preview.temperatureAlerts || [] : []

    Plasmoid.icon: monitorIcon
    Plasmoid.status: hotSensors.length ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    toolTipMainText: hotSensors.length ? qsTr("System Monitor · High temperature") : qsTr("System Monitor")
    toolTipSubText: {
        if (!preview)
            return qsTr("Open live system metrics and processes")
        const lines = [
            qsTr("CPU %1  ·  RAM %2").arg(previewCpu < 0 ? "—" : dashboard.percent(previewCpu))
                .arg(preview.mem.MemTotal ? dashboard.percent(100 * (1 - preview.mem.MemAvailable / preview.mem.MemTotal)) : "—")
        ]
        const gpu = preview.gpus.find(item => item.busy !== null) || preview.gpus[0]
        if (gpu) {
            const metrics = [gpu.busy === null ? "" : dashboard.percent(gpu.busy),
                gpu.clock === null ? "" : gpu.clock.toFixed(0) + " MHz",
                gpu.temp === null ? "" : dashboard.temperature(gpu.temp)].filter(Boolean)
            lines.push(qsTr("GPU %1").arg(metrics.join("  ·  ") || qsTr("telemetry unavailable")))
        }
        const sensor = hotSensors[0] || preview.temperatures[0]
        if (sensor && (hotSensors.length || !gpu || sensor.name !== "GPU" || sensor.value !== gpu.temp))
            lines.push(qsTr("%1 · %2").arg(dashboard.temperature(sensor.value)).arg(sensor.name))
        if (previewFailed)
            lines.push(qsTr("Readings may be stale"))
        return lines.join("\n")
    }
    onExpandedChanged: () => {
        if (root.expanded)
            Qt.callLater(root.openFromTray)
    }

    function openFromTray() {
        if (!expanded)
            return
        expanded = false
        showMonitor()
    }

    // The Disk Map only reads the disk when asked (Scan, Up, or opening a folder); nothing on
    // it uses the live samples, so they pause while it's showing.
    readonly property bool liveSampling: dashboard.visible && !dashboard.paused && dashboard.page !== dashboard.diskMapPage

    function refresh(quick, graphics) {
        if (pending || (!quick && !liveSampling))
            return
        pendingQuick = quick
        const details = !quick && dashboard.needsDetails ? " --details" : ""
        pending = sampleScript + (quick ? " --quick" : details) + (graphics ? " --graphics" : "")
            + "; exit $? # " + (++requestNumber)
        executable.connectSource(pending)
    }

    function refreshBattery() {
        if (!liveSampling || pendingBattery)
            return
        requestedBatteryHours = dashboard.batteryHours
        pendingBattery = sampleScript + " --battery " + requestedBatteryHours + "; exit $? # " + (++requestNumber)
        executable.connectSource(pendingBattery)
    }

    function refreshFans() {
        if (!liveSampling || pendingFans)
            return
        pendingFans = sampleScript + " --fans; exit $? # " + (++requestNumber)
        executable.connectSource(pendingFans)
    }

    // Static facts (OS, CPU name, firmware): once each time the dashboard opens.
    function refreshSystem() {
        if (pendingSystem)
            return
        pendingSystem = sampleScript + " --system; exit $? # " + (++requestNumber)
        executable.connectSource(pendingSystem)
    }

    function showMonitor() {
        if (!dashboard.visible)
            dashboard.show()
        dashboard.raise()
        dashboard.requestActivate()
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source === root.pendingSystem) {
                root.pendingSystem = ""
                try {
                    dashboard.system = JSON.parse(data.stdout)
                } catch (error) {
                }
                return
            }
            if (source === root.pendingFans) {
                root.pendingFans = ""
                try {
                    dashboard.fans = JSON.parse(data.stdout)
                } catch (error) {
                    dashboard.fans = []
                }
                return
            }
            if (source === root.pendingBattery) {
                root.pendingBattery = ""
                try {
                    dashboard.batteryStats = JSON.parse(data.stdout)
                } catch (error) {
                    dashboard.batteryStats = ({})
                }
                if (root.requestedBatteryHours !== dashboard.batteryHours)
                    root.refreshBattery()
                return
            }
            if (source === root.pendingScan) {
                root.pendingScan = ""
                let result
                try {
                    result = JSON.parse(data.stdout)
                } catch (error) {
                    result = {error: qsTr("The folder scan did not finish. Try a smaller local folder.")}
                }
                dashboard.showDiskResult(result)
                return
            }
            if (source !== root.pending)
                return
            const quick = root.pendingQuick
            root.pending = ""
            try {
                const next = JSON.parse(data.stdout)
                const load = dashboard.usage(next.cpu.cpu, root.preview && root.preview.cpu.cpu)
                if (load !== null)
                    root.previewCpu = load
                root.preview = next
                root.previewReceived = Date.now()
                root.previewFailed = false
                if (!quick && dashboard.visible && !dashboard.paused)
                    dashboard.acceptSample(next)
            } catch (error) {
                root.previewFailed = true
                if (!quick)
                    dashboard.sampleFailed = true
            }
            if (quick && root.liveSampling && !dashboard.previous)
                root.refresh(false, true)
        }
    }

    Timer {
        interval: dashboard.refreshMs
        running: root.liveSampling
        repeat: true
        onTriggered: root.refresh(false, true)
    }

    Timer {
        interval: 30000
        running: !dashboard.visible || dashboard.paused
        triggeredOnStart: true
        repeat: true
        onTriggered: root.refresh(true, false)
    }

    Timer {
        interval: 15000
        running: root.liveSampling && dashboard.hasBattery
        repeat: true
        onTriggered: root.refreshBattery()
    }

    Timer {
        interval: 10000
        running: root.liveSampling
        repeat: true
        onTriggered: root.refreshFans()
    }

    MonitorWindow {
        id: dashboard
        transientParent: null
        // View options live in the widget's configuration (also editable under Configure…).
        startPage: Plasmoid.configuration.startPage
        processView: Plasmoid.configuration.processView
        coreView: Plasmoid.configuration.coreView
        sensorView: Plasmoid.configuration.sensorView
        refreshMs: Plasmoid.configuration.refreshMs
        onOptionChanged: (name, value) => Plasmoid.configuration[name] = value
        onVisibleChanged: {
            if (visible) {
                root.refresh(false, true)
                root.refreshBattery()
                root.refreshFans()
                root.refreshSystem()
            } else {
                resetBaseline()
            }
        }
        onPausedChanged: {
            resetBaseline()
            if (!paused) {
                root.refresh(false, true)
                root.refreshBattery()
                root.refreshFans()
            }
        }
        onPageChanged: {
            root.refresh(false, true)
            if (page === powerPage)
                root.refreshBattery()
        }
        onBatteryHoursChanged: root.refreshBattery()
        onScanDirectory: path => {
            root.pendingScan = "timeout -k 1s 8s python3 " + root.diskScanner + " " + root.shellQuote(path)
                + "; exit $? # " + (++root.requestNumber)
            executable.connectSource(root.pendingScan)
        }
    }

    fullRepresentation: Button {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 13
        text: qsTr("Open System Monitor")
        onClicked: {
            root.expanded = false
            root.showMonitor()
        }
    }

    compactRepresentation: MouseArea {
        id: launcher
        Layout.minimumWidth: Kirigami.Units.iconSizes.smallMedium
        Layout.minimumHeight: Kirigami.Units.iconSizes.smallMedium
        Accessible.name: qsTr("Open System Monitor")
        hoverEnabled: true
        onContainsMouseChanged: {
            if (containsMouse && (!dashboard.visible || dashboard.paused) && Date.now() - root.previewReceived > 800)
                root.refresh(true, true)
        }
        onClicked: root.expanded = !root.expanded

        Item {
            anchors.fill: parent
            Text {
                anchors.centerIn: parent
                visible: root.hasNerdFont
                text: "\u{F0435}"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(Math.min(parent.width, parent.height, 32) * 0.75)
                color: Kirigami.Theme.textColor
            }

            Kirigami.Icon {
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height, Kirigami.Units.iconSizes.medium)
                height: width
                visible: !root.hasNerdFont
                source: root.monitorIcon
                active: launcher.containsMouse
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 2
                width: 7
                height: width
                radius: width / 2
                color: Kirigami.Theme.negativeTextColor
                visible: root.hotSensors.length > 0
            }
        }
    }
}
