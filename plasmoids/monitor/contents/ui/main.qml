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

    // Shrew, in colour: the tray settings list and the dashboard window (see install.sh) use it.
    readonly property string monitorIcon: localPath(Qt.resolvedUrl("../icons/shrew.svg"))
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
    property string pendingSmart: ""
    property real smartReceived: 0
    property int requestedBatteryHours: 1
    property string pending: ""
    property bool pendingQuick: false
    property int requestNumber: 0
    property var preview: null
    property real previewCpu: -1
    property bool previewFailed: false
    property real previewReceived: 0
    readonly property var hotSensors: preview ? dashboard.shownSensors(preview.temperatureAlerts) : []

    Plasmoid.icon: monitorIcon
    Plasmoid.status: hotSensors.length ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    toolTipMainText: hotSensors.length ? qsTr("Shrew · High temperature") : qsTr("Shrew")
    toolTipSubText: {
        if (!preview)
            return qsTr("System monitor: open live metrics, processes and system details")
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
        const sensor = hotSensors[0] || dashboard.shownSensors(preview.temperatures)[0]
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

    // Drive health (SMART) through UDisks: on open, and on the Storage page once it's 5 minutes old.
    // One D-Bus call; it doesn't scan the drive.
    function refreshSmart(onlyIfOld) {
        if (pendingSmart || (onlyIfOld && Date.now() - smartReceived < 300000))
            return
        pendingSmart = sampleScript + " --smart; exit $? # " + (++requestNumber)
        executable.connectSource(pendingSmart)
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
            if (source === root.pendingSmart) {
                root.pendingSmart = ""
                root.smartReceived = Date.now()
                try {
                    dashboard.smart = JSON.parse(data.stdout)
                } catch (error) {
                }
                return
            }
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
        hiddenSensors: Plasmoid.configuration.hiddenSensors
        refreshMs: Plasmoid.configuration.refreshMs
        onOptionChanged: (name, value) => Plasmoid.configuration[name] = value
        onVisibleChanged: {
            if (visible) {
                root.refresh(false, true)
                root.refreshBattery()
                root.refreshFans()
                root.refreshSystem()
                root.refreshSmart(true)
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
            if (page === storagePage)
                root.refreshSmart(true)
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
        text: qsTr("Open Shrew")
        onClicked: {
            root.expanded = false
            root.showMonitor()
        }
    }

    compactRepresentation: MouseArea {
        id: launcher
        Layout.minimumWidth: Kirigami.Units.iconSizes.smallMedium
        Layout.minimumHeight: Kirigami.Units.iconSizes.smallMedium
        Accessible.name: qsTr("Open Shrew")
        hoverEnabled: true
        onContainsMouseChanged: {
            if (containsMouse && (!dashboard.visible || dashboard.paused) && Date.now() - root.previewReceived > 800)
                root.refresh(true, true)
        }
        onClicked: root.expanded = !root.expanded

        ShrewIcon {
            anchors.fill: parent
            readonly property var mem: root.preview ? root.preview.mem : null
            cpu: root.previewCpu < 0 ? -1 : root.previewCpu / 100
            memory: mem && mem.MemTotal ? 1 - mem.MemAvailable / mem.MemTotal : -1
            hot: root.hotSensors.length > 0
            ink: Kirigami.Theme.textColor
            alert: Kirigami.Theme.negativeTextColor
        }
    }
}
