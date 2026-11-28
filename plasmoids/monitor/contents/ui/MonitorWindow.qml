pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "Treemap.js" as Treemap

ApplicationWindow {
    id: monitor

    width: 1120
    height: 760
    minimumWidth: 680
    minimumHeight: 500
    title: qsTr("System Monitor")
    color: systemColors.window
    Material.theme: darkTheme ? Material.Dark : Material.Light
    Material.accent: accent
    Material.background: monitor.color
    Material.foreground: ink

    SystemPalette { id: systemColors; colorGroup: SystemPalette.Active }

    readonly property bool darkTheme: luminance(systemColors.window) < luminance(systemColors.windowText)
    readonly property color ink: systemColors.windowText
    readonly property color muted: blend(ink, color, 0.28)
    readonly property color surface: blend(color, ink, darkTheme ? 0.065 : 0.025)
    readonly property color alternateSurface: blend(surface, ink, darkTheme ? 0.045 : 0.035)
    readonly property color borderColor: blend(surface, ink, darkTheme ? 0.17 : 0.20)
    readonly property color accent: readableAccent(systemColors.highlight)
    readonly property color mint: darkTheme ? "#73d9ac" : "#17664b"
    readonly property color blue: darkTheme ? "#94c5ff" : "#235da5"
    readonly property color amber: darkTheme ? "#f6ca79" : "#805500"
    readonly property color violet: darkTheme ? "#c7b0ff" : "#6643a1"
    readonly property color heatGreen: darkTheme ? "#71da88" : "#276837"
    readonly property color heatYellow: darkTheme ? "#f4d35e" : "#795600"
    readonly property color heatRed: darkTheme ? "#ff747b" : "#a62331"

    function luminance(color) {
        const linear = value => value <= 0.04045 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4)
        return 0.2126 * linear(color.r) + 0.7152 * linear(color.g) + 0.0722 * linear(color.b)
    }

    function blend(first, second, weight) {
        return Qt.rgba(first.r + (second.r - first.r) * weight,
            first.g + (second.g - first.g) * weight, first.b + (second.b - first.b) * weight, 1)
    }

    function readableAccent(highlight) {
        const back = luminance(surface)
        let accentColor = highlight
        for (let step = 0; step < 10; ++step) {
            const front = luminance(accentColor)
            if ((Math.max(front, back) + 0.05) / (Math.min(front, back) + 0.05) >= 4.5)
                return accentColor
            accentColor = blend(accentColor, ink, 0.18)
        }
        return ink
    }

    readonly property int overviewPage: 0
    readonly property int processesPage: 1
    readonly property int storagePage: 2
    readonly property int hardwarePage: 3
    readonly property int cpuPage: 4
    readonly property int diskMapPage: 5
    readonly property int graphicsPage: 6
    readonly property int powerPage: 7
    property int batteryHours: 1
    property var batteryStats: ({})
    property var graphicsTrends: ({})
    readonly property var battery: batteryStats.battery || {}
    readonly property bool hasBattery: Boolean(snapshot.laptopBattery || battery.name)
    readonly property string batteryProblem: battery.problem === "timeout"
        ? qsTr("The battery driver is not responding, so battery readings are missing or stale.")
        : battery.problem === "implausible"
        ? qsTr("The battery reports %1 W while discharging. Its readings look frozen.").arg((battery.watts || 0).toFixed(2))
        : ""
    readonly property string batterySummary: [
        battery.watts === undefined || battery.watts === null ? "" : battery.watts.toFixed(1) + " W",
        battery.seconds > 0 ? (battery.onBattery ? qsTr("%1 left").arg(elapsed(battery.seconds)) :
            qsTr("%1 to full").arg(elapsed(battery.seconds))) : "",
        batteryStats.profile || ""
    ].filter(Boolean).join("  ·  ")
    readonly property var batteryDetails: [
        {label: qsTr("Charge"), value: battery.energy > 0 ? battery.energy.toFixed(1) + " Wh" : ""},
        {label: qsTr("Full capacity"), value: battery.full > 0 ? battery.full.toFixed(1) + " Wh" : "",
            note: battery.design > 0 ? qsTr("%1 Wh design capacity").arg(battery.design.toFixed(1)) : ""},
        {label: qsTr("Battery health"), value: battery.full > 0 && battery.design > 0
            ? percent(100 * battery.full / battery.design) : ""},
        {label: qsTr("Charge cycles"), value: battery.cycles >= 0 && battery.cycles !== null ? String(battery.cycles) : ""},
        {label: qsTr("Charge thresholds"), value: battery.end > 0
            ? (battery.start > 0 ? battery.start + "% / " : "") + battery.end + "%" : ""},
        {label: qsTr("Voltage"), value: battery.voltage > 0 ? battery.voltage.toFixed(2) + " V" : ""},
        {label: qsTr("Battery temperature"), value: battery.temperature !== undefined && battery.temperature !== null
            ? temperature(battery.temperature) : ""},
        {label: qsTr("Active profile"), value: batteryStats.profile || ""},
        {label: qsTr("Saved profiles"), value: batteryStats.savedBattery || batteryStats.savedAc
            ? [batteryStats.savedBattery ? qsTr("Battery: %1").arg(batteryStats.savedBattery) : "",
                batteryStats.savedAc ? qsTr("AC: %1").arg(batteryStats.savedAc) : ""].filter(Boolean).join(" · ") : ""}
    ].filter(reading => reading.value !== "")
    property int page: overviewPage
    property bool processHeatmap: false
    property string heatmapMetric: "cpu"
    signal scanDirectory(string path)
    function showDiskResult(result) { diskMap.showResult(result) }
    function openProcesses(key, heatmap) {
        processQuery = ""
        search.clear()
        sortKey = key
        descending = true
        heatmapMetric = key
        processHeatmap = heatmap
        page = processesPage
    }
    property int refreshMs: 2000
    property bool paused: false
    property bool sampleFailed: false
    property var snapshot: ({})
    property var previous: null
    property var cpuLoads: ({})
    property var processRows: []
    property var networkRows: []
    property var diskRows: []
    property var trends: ({})
    property string sensorQuery: ""
    property string processQuery: ""
    property string sortKey: "cpu"
    property bool descending: true

    readonly property var mem: snapshot.mem || ({})
    readonly property real memoryUsed: Math.max(0, (mem.MemTotal || 0) - (mem.MemAvailable || 0))
    readonly property real swapUsed: (mem.SwapTotal || 0) - (mem.SwapFree || 0)
    readonly property real memoryPercent: mem.MemTotal ? 100 * memoryUsed / mem.MemTotal : 0
    readonly property var physicalDisks: diskRows.filter(row => (snapshot.physicalDisks || []).includes(row.name))
    readonly property var busiestCore: {
        const values = Object.keys(cpuLoads).filter(name => name !== "cpu")
            .map(name => cpuLoads[name]).filter(value => value !== null)
        return values.length ? Math.max(...values) : null
    }
    readonly property var graphics: snapshot.gpus || []
    readonly property var primaryGpu: graphics.find(gpu => gpu.busy !== null) || graphics[0]
    property var fans: []
    readonly property var readableFans: fans.filter(fan => fan.value !== null)
    readonly property var unavailableFans: fans.filter(fan => fan.value === null)
    readonly property var temperatures: snapshot.temperatures || []
    readonly property var filteredTemperatures: {
        const query = sensorQuery.trim().toLowerCase()
        return temperatures.filter(sensor => sensor.name.toLowerCase().includes(query))
            .sort((first, second) => first.name.toLowerCase().localeCompare(second.name.toLowerCase()))
    }
    readonly property var hotSensors: snapshot.temperatureAlerts || []

    function amount(value) {
        if (value === null || value === undefined)
            return "—"
        const units = ["B", "KiB", "MiB", "GiB", "TiB", "PiB"]
        let unit = 0
        while (value >= 1024 && unit < units.length - 1) {
            value /= 1024
            ++unit
        }
        return value.toFixed(unit && value < 100 ? 1 : 0) + " " + units[unit]
    }

    function rate(value) { return value === null ? "—" : amount(value) + "/s" }
    function percent(value) { return value === null || value === undefined ? "—" : value.toFixed(1) + "%" }
    function temperature(value) { return value === null ? "—" : value.toFixed(1) + " °C" }
    function frequency(clock, limit) {
        return clock === null ? "—" : clock.toFixed(0) + " MHz" + (limit > 0 ? " / " + limit.toFixed(0) + " MHz" : "")
    }

    function appendSample(history, reading) {
        return reading === null || reading === undefined ? history : history.concat(reading).slice(-60)
    }

    function fanLabel(fan) {
        const label = fan.name.split(" · ").pop()
        const number = /^fan(\d+)$/i.exec(label)
        return number ? qsTr("Fan %1").arg(number[1]) : label
    }

    function fanSpeed(fan) {
        return fan.value === null ? qsTr("Unavailable") : qsTr("%1 RPM").arg(fan.value.toFixed(0))
    }

    function temperatureColor(sensor) {
        if (!(sensor.limit > 0))
            return muted
        const margin = sensor.limit - sensor.value
        if (margin <= 0)
            return heatRed
        if (margin <= 10)
            return heatYellow
        return heatGreen
    }

    function elapsed(seconds) {
        const minutes = Math.floor(seconds / 60)
        const days = Math.floor(minutes / 1440)
        return (days ? days + "d " : "") + Math.floor(minutes / 60) % 24 + "h " + minutes % 60 + "m"
    }

    function resetBaseline() { previous = null }

    function usage(current, old) {
        if (!old || current[0] <= old[0] || current[1] < old[1])
            return null
        return Math.max(0, 100 * (1 - (current[1] - old[1]) / (current[0] - old[0])))
    }

    function ioRows(counters, before, seconds) {
        return Object.keys(counters).sort().map(name => {
            const old = before && before[name]
            const now = counters[name]
            const delta = index => old && seconds > 0 && now[index] >= old[index]
                ? (now[index] - old[index]) / seconds : null
            const active = now.length > 2 ? delta(2) : null
            return {name: name, down: delta(0), up: delta(1), received: now[0], sent: now[1],
                busy: active === null ? null : Math.min(100, active / 10)}
        })
    }

    function total(rows, key) {
        return rows.some(row => row[key] !== null)
            ? rows.reduce((sum, row) => sum + (row[key] || 0), 0) : null
    }

    function acceptSample(next) {
        const old = previous
        const seconds = old ? next.time - old.time : 0
        const loads = {}
        for (const name of Object.keys(next.cpu))
            loads[name] = usage(next.cpu[name], old && old.cpu[name])
        const prior = new Map(old ? old.processes.map(row => [row.pid, row]) : [])
        processRows = next.processes.map(row => {
            const earlier = prior.get(row.pid)
            row.cpu = earlier && earlier.start === row.start && seconds > 0
                ? 100 * Math.max(0, row.ticks - earlier.ticks) / (next.ticksPerSecond * seconds) : null
            return row
        })
        networkRows = ioRows(next.net, old && old.net, seconds)
        diskRows = ioRows(next.disks, old && old.disks, seconds)
        cpuLoads = loads
        snapshot = next
        const gpuHistory = {}
        for (const gpu of graphics) {
            const before = graphicsTrends[gpu.id] || {}
            gpuHistory[gpu.id] = {busy: appendSample(before.busy || [], gpu.busy),
                clock: appendSample(before.clock || [], gpu.clock)}
        }
        graphicsTrends = gpuHistory
        const values = {cpu: loads.cpu, memory: next.mem.MemTotal ? memoryPercent : null,
            receive: total(networkRows, "down"), send: total(networkRows, "up"),
            diskRead: total(physicalDisks, "down"), diskWrite: total(physicalDisks, "up"),
            temperature: temperatures.length ? Math.max(0, temperatures[0].value) : null}
        const history = {}
        for (const key of Object.keys(values)) {
            const points = trends[key] || []
            history[key] = appendSample(points, values[key])
        }
        trends = history
        previous = next
        sampleFailed = false
    }

    readonly property var filteredProcesses: {
        const query = processQuery.trim().toLowerCase()
        const exactPid = /^\d+$/.test(query)
        const rows = processRows.filter(row => !query || (exactPid ? String(row.pid) === query
            : row.name.toLowerCase().includes(query) || row.user.toLowerCase().includes(query)))
        const key = sortKey
        const direction = descending ? -1 : 1
        return rows.sort((a, b) => {
            if (a[key] === null || b[key] === null)
                return (a[key] === null ? 1 : 0) - (b[key] === null ? 1 : 0) || a.pid - b.pid
            const order = typeof a[key] === "string" ? a[key].localeCompare(b[key]) : a[key] - b[key]
            return order * direction || a.pid - b.pid
        })
    }

    function orderBy(key) {
        if (sortKey === key)
            descending = !descending
        else {
            sortKey = key
            descending = key === "cpu" || key === "rss" || key === "threads"
        }
    }

    readonly property var heatColors: darkTheme
        ? ["#203e57", "#235667", "#316455", "#7d592b", "#a3443d", "#ac3043"]
        : ["#d4e5f6", "#c0e2e9", "#bbe0ce", "#ecd4a6", "#efb2a4", "#efa0ab"]
    readonly property var heatRows: {
        const key = heatmapMetric
        const rows = filteredProcesses.filter(row => row[key] > 0)
            .sort((first, second) => second[key] - first[key] || first.pid - second.pid)
        const shown = rows.slice(0, 35).map(row => ({name: row.name, pid: row.pid, weight: row[key]}))
        const remaining = rows.slice(shown.length)
        if (remaining.length)
            shown.push({name: qsTr("Other processes (%1)").arg(remaining.length),
                pid: null, weight: remaining.reduce((sum, row) => sum + row[key], 0)})
        return shown
    }

    Shortcut {
        sequence: "Ctrl+F"
        onActivated: {
            monitor.page = monitor.processesPage
            search.forceActiveFocus()
        }
    }

    component Heading: Label {
        color: monitor.ink
        font.pixelSize: 17
        font.weight: Font.DemiBold
        textFormat: Text.PlainText
    }

    component Caption: Label {
        color: monitor.muted
        font.pixelSize: 12
        textFormat: Text.PlainText
    }

    component Panel: Rectangle {
        color: monitor.surface
        border.color: monitor.borderColor
        radius: 12
        Layout.fillWidth: true
    }

    component Meter: Rectangle {
        property real fraction: 0
        property color fillColor: monitor.mint
        implicitHeight: 5
        radius: 3
        color: monitor.borderColor

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, parent.fraction))
            height: parent.height
            radius: 3
            color: parent.fillColor
        }
    }

    component Metric: Panel {
        id: metric
        property string label
        property string value
        property string subtitle
        property var series: []
        property var secondarySeries: []
        property color secondaryAccent: monitor.violet
        property string actionLabel
        property string secondaryActionLabel
        property string valueLabel
        signal clicked()
        signal secondaryClicked()
        property color accent: monitor.mint
        property real maxValue: 100
        implicitHeight: 228
        Layout.preferredWidth: 1
        border.color: cardTarget.containsMouse || metricAction.hovered || extraAction.hovered
            ? metric.accent : monitor.borderColor

        MouseArea {
            id: cardTarget
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: metric.clicked()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 15
            spacing: 4
            Caption { text: metric.label; color: metric.accent; font.weight: Font.DemiBold }
            RowLayout {
                Layout.fillWidth: true
                Heading { text: metric.value; font.pixelSize: 27; elide: Text.ElideRight; Layout.maximumWidth: metric.width - 30 }
                Caption { text: metric.valueLabel; Layout.fillWidth: true; elide: Text.ElideRight }
            }
            Caption { text: metric.subtitle; Layout.fillWidth: true; elide: Text.ElideRight }
            Trend {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 7
                samples: metric.series
                ink: metric.accent
                secondarySamples: metric.secondarySeries
                secondaryInk: metric.secondaryAccent
                gridColor: monitor.borderColor
                ceiling: metric.maxValue
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                ToolButton {
                    id: metricAction
                    implicitHeight: 36
                    text: metric.actionLabel + " →"
                    font.pixelSize: 12
                    onClicked: metric.clicked()
                }
                Item { Layout.fillWidth: true }
                ToolButton {
                    id: extraAction
                    visible: metric.secondaryActionLabel.length > 0
                    implicitHeight: 36
                    text: metric.secondaryActionLabel + " →"
                    font.pixelSize: 12
                    onClicked: metric.secondaryClicked()
                }
            }
        }
    }

    component Detail: Panel {
        id: detail
        property string label
        property string value
        property string note
        property color valueColor: monitor.mint
        property real fraction: -1
        implicitHeight: detailContent.implicitHeight + 24

        ColumnLayout {
            id: detailContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Heading { text: detail.label; font.pixelSize: 14; Layout.fillWidth: true; elide: Text.ElideRight }
                Label { text: detail.value; color: detail.valueColor; textFormat: Text.PlainText }
            }
            Caption { visible: detail.note.length > 0; text: detail.note; Layout.fillWidth: true; wrapMode: Text.Wrap }
            Meter { visible: detail.fraction >= 0; fraction: detail.fraction; Layout.fillWidth: true }
        }
    }

    component UnavailableFans: Panel {
        visible: monitor.unavailableFans.length > 0
        implicitHeight: disclosure.implicitHeight + 8

        ColumnLayout {
            id: disclosure
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 12
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            spacing: 2

            ToolButton {
                id: reveal
                checkable: true
                implicitHeight: 30
                text: (checked ? "▾  " : "▸  ") + qsTr("Unavailable fans (%1)").arg(monitor.unavailableFans.length)
                Accessible.name: qsTr("Unavailable fan readings")
            }

            Caption {
                visible: reveal.checked
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.bottomMargin: 6
                wrapMode: Text.Wrap
                text: monitor.unavailableFans.map(fan => monitor.fanLabel(fan)).join("  ·  ")
            }
        }
    }

    component PageScroll: ScrollView {
        id: scroller
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        clip: true

        function scrollTo(y) {
            const flickable = contentItem
            flickable.contentY = Math.max(0, Math.min(y, flickable.contentHeight - flickable.height))
        }
    }

    ColumnLayout {
        objectName: "monitorContent"
        anchors.fill: parent
        anchors.margins: 24
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Heading { text: qsTr("System Monitor"); font.pixelSize: 30 }
                Caption {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: monitor.snapshot.kernel
                        ? [monitor.snapshot.model, monitor.snapshot.arch, "Linux " + monitor.snapshot.kernel].filter(Boolean).join("  ·  ")
                        : qsTr("Reading system metrics…")
                }
            }
            ComboBox {
                Accessible.name: qsTr("Sampling interval")
                model: [qsTr("1 second"), qsTr("2 seconds"), qsTr("5 seconds")]
                currentIndex: 1
                onActivated: index => monitor.refreshMs = [1000, 2000, 5000][index]
            }
            Button {
                text: monitor.paused ? qsTr("Resume") : qsTr("Pause")
                onClicked: monitor.paused = !monitor.paused
            }
        }

        TabBar {
            Layout.fillWidth: true
            currentIndex: monitor.page
            onCurrentIndexChanged: monitor.page = currentIndex
            Repeater {
                model: [qsTr("Overview"), qsTr("Processes"), qsTr("Storage"), qsTr("Hardware"), qsTr("CPU"),
                    qsTr("Disk Map"), qsTr("Graphics")].concat(monitor.hasBattery ? [qsTr("Power")] : [])
                TabButton { required property string modelData; text: modelData }
            }
        }

        Caption {
            Layout.fillWidth: true
            visible: monitor.sampleFailed || monitor.batteryProblem !== "" || monitor.hotSensors.length > 0
            color: monitor.amber
            wrapMode: Text.Wrap
            text: monitor.sampleFailed ? qsTr("A sample failed. Displayed readings may be stale.")
                : monitor.batteryProblem !== "" ? monitor.batteryProblem
                : qsTr("Temperature limit reached · %1").arg(monitor.hotSensors.map(
                    sensor => sensor.name + " " + monitor.temperature(sensor.value)).join(", "))
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: monitor.page

            PageScroll {
                ColumnLayout {
                    width: parent.width
                    spacing: 12

                    Panel {
                        visible: monitor.hasBattery
                        implicitHeight: batterySummaryRow.implicitHeight + 12

                        RowLayout {
                            id: batterySummaryRow
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 8
                            spacing: 14
                            Heading { text: qsTr("Battery"); font.pixelSize: 14 }
                            Label { text: monitor.percent(monitor.battery.percentage); color: monitor.mint }
                            Caption {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: [monitor.battery.state, monitor.batterySummary].filter(Boolean).join("  ·  ")
                            }
                            ToolButton {
                                text: qsTr("Power") + " →"
                                font.pixelSize: 12
                                implicitHeight: 32
                                onClicked: monitor.page = monitor.powerPage
                            }
                        }
                    }

                    Panel {
                        visible: monitor.readableFans.length > 0
                        implicitHeight: fanSummary.implicitHeight + 12

                        RowLayout {
                            id: fanSummary
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 8
                            spacing: 14

                            Heading { text: qsTr("Fan speeds"); font.pixelSize: 14 }
                            Caption {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: monitor.readableFans.map(fan => monitor.fanLabel(fan)
                                    + "  " + monitor.fanSpeed(fan)).join("    ·    ")
                            }
                            ToolButton {
                                implicitHeight: 32
                                text: qsTr("Hardware") + " →"
                                font.pixelSize: 12
                                onClicked: {
                                    monitor.page = monitor.hardwarePage
                                    Qt.callLater(() => hardwareScroll.scrollTo(fanHeading.y))
                                }
                            }
                        }
                    }

                    UnavailableFans {}

                    GridLayout {
                        Layout.fillWidth: true
                        columns: monitor.width >= 940 ? 3 : 2
                        columnSpacing: 12
                        rowSpacing: 12

                        Metric {
                            label: qsTr("CPU")
                            value: monitor.percent(monitor.cpuLoads.cpu)
                            valueLabel: qsTr("overall")
                            subtitle: monitor.busiestCore === null ? qsTr("Waiting for CPU samples")
                                : qsTr("Busiest core %1").arg(monitor.percent(monitor.busiestCore))
                            series: monitor.trends.cpu || []
                            accent: monitor.accent
                            actionLabel: qsTr("Top processes")
                            secondaryActionLabel: qsTr("Cores")
                            onClicked: monitor.openProcesses("cpu", false)
                            onSecondaryClicked: monitor.page = monitor.cpuPage
                        }
                        Metric {
                            label: qsTr("Memory")
                            value: monitor.mem.MemTotal ? monitor.amount(monitor.memoryUsed) : "—"
                            valueLabel: qsTr("used")
                            subtitle: monitor.mem.MemTotal ? qsTr("%1 available · %2 total")
                                .arg(monitor.amount(monitor.mem.MemAvailable)).arg(monitor.amount(monitor.mem.MemTotal)) : ""
                            series: monitor.trends.memory || []
                            accent: monitor.blue
                            actionLabel: qsTr("Memory heatmap")
                            onClicked: monitor.openProcesses("rss", true)
                        }
                        Metric {
                            readonly property var gpu: monitor.primaryGpu
                            label: qsTr("GPU")
                            value: !gpu ? "—" : gpu.busy !== null ? monitor.percent(gpu.busy)
                                : gpu.clock !== null ? gpu.clock.toFixed(0) + " MHz" : "—"
                            valueLabel: gpu && gpu.busy !== null ? qsTr("utilization") : ""
                            subtitle: gpu ? [gpu.name, gpu.temp === null ? "" : monitor.temperature(gpu.temp)].filter(Boolean).join(" · ")
                                : qsTr("Telemetry unavailable")
                            readonly property var history: gpu ? monitor.graphicsTrends[gpu.id] || {} : {}
                            series: gpu && gpu.busy === null ? history.clock || [] : history.busy || []
                            maxValue: gpu && gpu.busy === null ? Math.max(1, gpu.maxClock || 0, ...series) : 100
                            accent: monitor.violet
                            actionLabel: qsTr("Graphics")
                            onClicked: monitor.page = monitor.graphicsPage
                        }
                        Metric {
                            label: qsTr("Disk activity")
                            value: monitor.rate(monitor.total(monitor.physicalDisks, "down"))
                            valueLabel: qsTr("read")
                            subtitle: qsTr("%1 write").arg(monitor.rate(monitor.total(monitor.physicalDisks, "up")))
                            series: monitor.trends.diskRead || []
                            secondarySeries: monitor.trends.diskWrite || []
                            maxValue: Math.max(1, ...series, ...secondarySeries)
                            accent: monitor.blue
                            actionLabel: qsTr("Storage")
                            secondaryActionLabel: qsTr("Disk map")
                            onClicked: monitor.page = monitor.storagePage
                            onSecondaryClicked: monitor.page = monitor.diskMapPage
                        }
                        Metric {
                            label: qsTr("Network")
                            value: monitor.rate(monitor.total(monitor.networkRows, "down"))
                            valueLabel: qsTr("receive")
                            subtitle: qsTr("%1 send").arg(monitor.rate(monitor.total(monitor.networkRows, "up")))
                            series: monitor.trends.receive || []
                            secondarySeries: monitor.trends.send || []
                            secondaryAccent: monitor.blue
                            maxValue: Math.max(1, ...series, ...secondarySeries)
                            actionLabel: qsTr("Interfaces")
                            onClicked: {
                                monitor.page = monitor.storagePage
                                Qt.callLater(() => storageScroll.scrollTo(networkHeading.y))
                            }
                        }
                        Metric {
                            readonly property var sensor: monitor.temperatures[0]
                            label: qsTr("Peak temperature")
                            value: sensor ? monitor.temperature(sensor.value) : "—"
                            subtitle: sensor ? sensor.name : qsTr("No sensors reported")
                            series: monitor.trends.temperature || []
                            maxValue: Math.max(100, ...series)
                            accent: monitor.amber
                            actionLabel: qsTr("Sensors")
                            onClicked: {
                                monitor.page = monitor.hardwarePage
                                Qt.callLater(() => hardwareScroll.scrollTo(sensorHeading.y))
                            }
                        }
                    }

                    Caption {
                        text: qsTr("Last 60 samples · secondary lines show disk writes and network sends")
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                    }
                }
            }

            Item {
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 7

                    RowLayout {
                        Layout.fillWidth: true
                        TextField {
                            id: search
                            Layout.fillWidth: true
                            placeholderText: qsTr("Filter by process name, PID or user")
                            onTextChanged: monitor.processQuery = text
                            Accessible.name: placeholderText
                        }
                        Button {
                            text: monitor.processHeatmap ? qsTr("Show table") : qsTr("Show heatmap")
                            onClicked: {
                                if (monitor.processHeatmap) {
                                    monitor.sortKey = monitor.heatmapMetric
                                    monitor.descending = true
                                } else {
                                    monitor.heatmapMetric = monitor.sortKey === "rss" ? "rss" : "cpu"
                                }
                                monitor.processHeatmap = !monitor.processHeatmap
                            }
                        }
                        Caption {
                            text: qsTr("%1 of %2 processes")
                                .arg(monitor.filteredProcesses.length).arg(monitor.processRows.length)
                        }
                    }

                    RowLayout {
                        visible: !monitor.processHeatmap
                        Layout.fillWidth: true
                        spacing: 0
                        Repeater {
                            model: [
                                {title: qsTr("Process"), key: "name", size: -1},
                                {title: qsTr("PID"), key: "pid", size: 68},
                                {title: qsTr("User"), key: "user", size: 104},
                                {title: qsTr("CPU"), key: "cpu", size: 80},
                                {title: qsTr("Resident"), key: "rss", size: 94},
                                {title: qsTr("Threads"), key: "threads", size: 78}
                            ]
                            Button {
                                required property var modelData
                                Layout.fillWidth: modelData.size < 0
                                Layout.preferredWidth: Math.max(0, modelData.size)
                                Layout.minimumWidth: modelData.size < 0 ? 100 : modelData.size
                                text: modelData.title + (monitor.sortKey === modelData.key
                                    ? (monitor.descending ? " ↓" : " ↑") : "")
                                flat: true
                                contentItem: Label {
                                    text: parent.text
                                    color: monitor.muted
                                    verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: modelData.size < 0 ? Text.AlignLeft : Text.AlignHCenter
                                    font.pixelSize: 12
                                }
                                onClicked: monitor.orderBy(modelData.key)
                            }
                        }
                    }

                    Panel {
                        visible: !monitor.processHeatmap
                        Layout.fillHeight: true
                        ListView {
                            id: table
                            anchors.fill: parent
                            anchors.margins: 1
                            clip: true
                            model: monitor.filteredProcesses
                            reuseItems: true
                            ScrollBar.vertical: ScrollBar {}
                            delegate: Rectangle {
                                id: process
                                required property var modelData
                                required property int index
                                width: table.width
                                height: 34
                                color: index % 2 ? monitor.alternateSurface : monitor.surface

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 0
                                    Repeater {
                                        model: [
                                            {text: process.modelData.name, size: -1},
                                            {text: String(process.modelData.pid), size: 68},
                                            {text: process.modelData.user, size: 104},
                                            {text: monitor.percent(process.modelData.cpu), size: 80},
                                            {text: monitor.amount(process.modelData.rss), size: 94},
                                            {text: String(process.modelData.threads), size: 78}
                                        ]
                                        Label {
                                            required property var modelData
                                            Layout.fillWidth: modelData.size < 0
                                            Layout.preferredWidth: Math.max(0, modelData.size)
                                            Layout.minimumWidth: modelData.size < 0 ? 100 : modelData.size
                                            horizontalAlignment: modelData.size < 0 ? Text.AlignLeft : Text.AlignHCenter
                                            leftPadding: modelData.size < 0 ? 12 : 0
                                            text: modelData.text
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            color: modelData.size < 0 ? monitor.ink : monitor.muted
                                            font.pixelSize: 13
                                        }
                                    }
                                }
                            }
                        }

                        Caption {
                            anchors.centerIn: parent
                            visible: table.count === 0
                            text: monitor.snapshot.time ? qsTr("No matching processes") : qsTr("Reading processes…")
                        }
                    }

                    ColumnLayout {
                        visible: monitor.processHeatmap
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            Heading {
                                Layout.fillWidth: true
                                text: monitor.heatmapMetric === "rss" ? qsTr("Process memory heatmap") : qsTr("Process CPU heatmap")
                            }
                            ComboBox {
                                Layout.preferredWidth: 180
                                Accessible.name: qsTr("Heatmap metric")
                                model: [qsTr("CPU usage"), qsTr("Resident memory")]
                                currentIndex: monitor.heatmapMetric === "rss" ? 1 : 0
                                onActivated: index => monitor.heatmapMetric = index === 1 ? "rss" : "cpu"
                            }
                        }

                        Panel {
                            id: heatmap
                            Layout.fillHeight: true
                            clip: true

                            readonly property var tiles: Treemap.layout(monitor.heatRows, width, height, row => row.weight)
                            readonly property real totalWeight: monitor.heatRows.reduce((sum, row) => sum + row.weight, 0)

                            Repeater {
                                model: heatmap.tiles
                                AbstractButton {
                                    id: heatTile
                                    required property var modelData
                                    readonly property var entry: modelData.row
                                    readonly property bool grouped: entry.pid === null
                                    readonly property real ratio: monitor.heatRows.length
                                        ? Math.min(1, entry.weight / monitor.heatRows[0].weight) : 0
                                    readonly property string reading: monitor.heatmapMetric === "rss"
                                        ? monitor.amount(entry.weight) : monitor.percent(entry.weight)
                                    readonly property string share: monitor.percent(100 * entry.weight / heatmap.totalWeight)
                                    x: modelData.x + 1
                                    y: modelData.y + 1
                                    width: Math.max(0, modelData.w - 2)
                                    height: Math.max(0, modelData.h - 2)
                                    padding: 8
                                    clip: true
                                    hoverEnabled: true
                                    activeFocusOnTab: !grouped && width > 0 && height > 0
                                    Accessible.name: entry.name + (grouped ? "" : " · PID " + entry.pid) + " · "
                                        + reading + " · " + qsTr("%1 of measured usage").arg(share)
                                    ToolTip.visible: hovered
                                    ToolTip.text: Accessible.name
                                    background: Rectangle {
                                        radius: 4
                                        color: heatTile.grouped ? monitor.alternateSurface : monitor.heatColors[
                                            Math.floor(Math.sqrt(heatTile.ratio) * (monitor.heatColors.length - 1))]
                                        border.width: heatTile.hovered || heatTile.visualFocus ? 1 : 0
                                        border.color: monitor.ink
                                    }
                                    contentItem: Column {
                                        visible: heatTile.width >= 48 && heatTile.height >= 27
                                        spacing: 3
                                        Heading {
                                            width: parent.width
                                            text: heatTile.entry.name
                                            elide: Text.ElideRight
                                            font.pixelSize: 14
                                        }
                                        Caption {
                                            width: parent.width
                                            visible: heatTile.height >= 52
                                            color: monitor.ink
                                            opacity: 0.9
                                            elide: Text.ElideRight
                                            text: heatTile.reading + "  ·  " + heatTile.share
                                        }
                                    }
                                    onClicked: {
                                        if (!grouped) {
                                            monitor.sortKey = monitor.heatmapMetric
                                            monitor.descending = true
                                            monitor.processHeatmap = false
                                            search.text = String(entry.pid)
                                        }
                                    }
                                }
                            }

                            Caption {
                                anchors.centerIn: parent
                                visible: !heatmap.tiles.length
                                text: monitor.snapshot.time ? qsTr("No matching processes with measurable usage")
                                    : qsTr("Waiting for process samples…")
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Caption {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                text: qsTr("Tile area shows share of measured usage. Click a process to see its row.")
                            }
                            Caption { text: qsTr("Lower") }
                            Row {
                                spacing: 2
                                Repeater {
                                    model: monitor.heatColors
                                    Rectangle {
                                        required property color modelData
                                        width: 12
                                        height: 12
                                        radius: 2
                                        color: modelData
                                    }
                                }
                            }
                            Caption { text: qsTr("Higher") }
                        }
                    }

                    Caption { text: qsTr("100% CPU equals one fully used logical CPU. Resident memory includes shared pages.") }
                }
            }

            PageScroll {
                id: storageScroll
                ColumnLayout {
                    width: parent.width
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Heading { Layout.fillWidth: true; text: qsTr("Mounted filesystems") }
                        Button { text: qsTr("Disk map"); onClicked: monitor.page = monitor.diskMapPage }
                    }
                    Caption { visible: !(monitor.snapshot.mounts || []).length; text: qsTr("No local filesystems reported") }
                    Repeater {
                        model: monitor.snapshot.mounts || []
                        Detail {
                            required property var modelData
                            label: modelData.name
                            value: qsTr("%1 available").arg(monitor.amount(modelData.available))
                            note: qsTr("%1 · %2 · %3 used of %4").arg(modelData.device).arg(modelData.kind)
                                .arg(monitor.amount(modelData.used)).arg(monitor.amount(modelData.total))
                            fraction: modelData.used / modelData.total
                        }
                    }

                    Heading { Layout.topMargin: 10; text: qsTr("Block devices") }
                    Caption { visible: !monitor.diskRows.length; text: qsTr("No block devices reported") }
                    Repeater {
                        model: monitor.diskRows
                        Detail {
                            required property var modelData
                            label: modelData.name
                            value: qsTr("Read %1   Write %2").arg(monitor.rate(modelData.down)).arg(monitor.rate(modelData.up))
                            readonly property var info: (monitor.snapshot.diskInfo || {})[modelData.name] || {}
                            note: [info.model || "", info.capacity > 0 ? monitor.amount(info.capacity) : "",
                                modelData.busy === null ? "" : qsTr("%1 active").arg(monitor.percent(modelData.busy)),
                                qsTr("Since boot: %1 read, %2 written")
                                    .arg(monitor.amount(modelData.received)).arg(monitor.amount(modelData.sent))
                            ].filter(Boolean).join("  ·  ")
                            fraction: modelData.busy === null ? -1 : modelData.busy / 100
                        }
                    }

                    Heading { id: networkHeading; Layout.topMargin: 10; text: qsTr("Network interfaces") }
                    Caption { visible: !monitor.networkRows.length; text: qsTr("No non-loopback interfaces reported") }
                    Repeater {
                        model: monitor.networkRows
                        Detail {
                            required property var modelData
                            label: modelData.name
                            value: qsTr("↓ %1   ↑ %2").arg(monitor.rate(modelData.down)).arg(monitor.rate(modelData.up))
                            readonly property var info: (monitor.snapshot.networkInfo || {})[modelData.name] || {}
                            note: [info.state || "", info.speed > 0 ? info.speed + " Mbit/s" : "",
                                qsTr("Interface totals: %1 received, %2 sent")
                                    .arg(monitor.amount(modelData.received)).arg(monitor.amount(modelData.sent))
                            ].filter(Boolean).join("  ·  ")
                        }
                    }
                }
            }

            PageScroll {
                id: hardwareScroll
                ColumnLayout {
                    width: parent.width
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Heading { Layout.fillWidth: true; text: qsTr("Hardware") }
                        Button {
                            visible: monitor.hasBattery
                            text: qsTr("Battery and power")
                            onClicked: monitor.page = monitor.powerPage
                        }
                        Button {
                            visible: monitor.graphics.length > 0
                            text: qsTr("Graphics adapters")
                            onClicked: monitor.page = monitor.graphicsPage
                        }
                    }

                    Heading {
                        id: fanHeading
                        visible: monitor.readableFans.length > 0
                        Layout.topMargin: 10
                        text: qsTr("Fan speeds")
                    }
                    Repeater {
                        model: monitor.readableFans
                        Detail {
                            required property var modelData
                            label: monitor.fanLabel(modelData)
                            value: monitor.fanSpeed(modelData)
                            note: modelData.name.split(" · ")[0]
                        }
                    }

                    UnavailableFans {}

                    Heading { Layout.topMargin: 10; text: qsTr("Power") }
                    Caption {
                        visible: !(monitor.snapshot.power || []).length && !monitor.snapshot.profile
                        text: qsTr("No power sensors reported")
                    }
                    Repeater {
                        model: monitor.snapshot.power || []
                        Detail {
                            required property var modelData
                            label: modelData.name
                            value: modelData.value.toFixed(2) + " W"
                        }
                    }
                    Detail {
                        visible: Boolean(monitor.snapshot.profile)
                        label: qsTr("Platform profile")
                        value: monitor.snapshot.profile || ""
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        id: sensorHeading
                        Layout.topMargin: 10
                        Heading { Layout.fillWidth: true; text: qsTr("Temperatures") }
                        Caption { text: qsTr("%1 of %2 sensors").arg(monitor.filteredTemperatures.length).arg(monitor.temperatures.length) }
                        TextField {
                            Layout.preferredWidth: 215
                            Accessible.name: qsTr("Filter temperature sensors")
                            placeholderText: qsTr("Filter sensors")
                            onTextChanged: monitor.sensorQuery = text
                        }
                    }
                    Caption {
                        visible: !monitor.filteredTemperatures.length
                        text: monitor.temperatures.length ? qsTr("No matching sensors") : qsTr("No temperature sensors reported")
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8
                        Repeater {
                            model: monitor.filteredTemperatures
                            Detail {
                                required property var modelData
                                label: modelData.name
                                value: monitor.temperature(modelData.value)
                                valueColor: monitor.temperatureColor(modelData)
                                note: modelData.limit > 0 ? qsTr("Hardware limit %1").arg(monitor.temperature(modelData.limit))
                                    : qsTr("Limit unavailable")
                            }
                        }
                    }


                }
            }
            PageScroll {
                ColumnLayout {
                    width: parent.width
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Heading { Layout.fillWidth: true; text: qsTr("CPU activity") }
                        Button { text: qsTr("Top CPU processes"); onClicked: monitor.openProcesses("cpu", false) }
                    }

                    Heading { text: qsTr("Per-core activity") }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: monitor.width >= 1000 ? 6 : 3
                        columnSpacing: 8
                        rowSpacing: 8
                        Repeater {
                            model: Object.keys(monitor.snapshot.cores || {})
                            Detail {
                                required property string modelData
                                readonly property var clock: monitor.snapshot.cores[modelData]
                                readonly property var load: monitor.cpuLoads[modelData]
                                label: qsTr("CPU %1").arg(modelData.slice(3))
                                value: monitor.percent(load)
                                note: clock === null ? "" : clock.toFixed(0) + " MHz"
                                fraction: load === null || load === undefined ? -1 : load / 100
                            }
                        }
                    }

                    Heading { text: qsTr("Memory and system pressure") }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 12
                        rowSpacing: 8

                        Detail {
                            label: qsTr("Swap")
                            value: monitor.mem.SwapTotal ? monitor.amount(monitor.swapUsed) : qsTr("None")
                            note: monitor.mem.SwapTotal ? qsTr("%1 total").arg(monitor.amount(monitor.mem.SwapTotal)) : ""
                            fraction: monitor.mem.SwapTotal ? monitor.swapUsed / monitor.mem.SwapTotal : -1
                        }
                        Detail {
                            label: qsTr("Available memory")
                            value: monitor.amount(monitor.mem.MemAvailable)
                            note: qsTr("Cache %1").arg(monitor.amount(monitor.mem.Cached))
                        }
                        Detail {
                            label: qsTr("Load average")
                            value: (monitor.snapshot.load || []).join("  /  ")
                            note: qsTr("1, 5 and 15 minutes")
                        }
                        Detail {
                            label: qsTr("Pressure stalls")
                            readonly property var pressure: monitor.snapshot.pressure || {}
                            value: ""
                            note: qsTr("CPU %1  ·  RAM %2  ·  I/O %3 over 10 s")
                                .arg(monitor.percent(pressure.cpu)).arg(monitor.percent(pressure.memory)).arg(monitor.percent(pressure.io))
                        }
                    }
                }
            }

            DiskMap {
                id: diskMap
                ink: monitor.ink
                muted: monitor.muted
                surface: monitor.surface
                borderColor: monitor.borderColor
                warningColor: monitor.amber
                hoverSurface: monitor.blend(monitor.surface, monitor.accent, monitor.darkTheme ? 0.28 : 0.17)
                tileColors: [monitor.accent, monitor.mint, monitor.blue, monitor.violet, monitor.amber]
                    .map(color => monitor.blend(monitor.surface, color, monitor.darkTheme ? 0.25 : 0.19))
                formatSize: value => monitor.amount(value)
                onScanRequested: path => monitor.scanDirectory(path)
            }

            PageScroll {
                ColumnLayout {
                    width: parent.width
                    spacing: 12

                    Heading { text: qsTr("Graphics adapters") }
                    Caption {
                        visible: !monitor.graphics.length
                        text: qsTr("No graphics adapters reported")
                    }
                    Repeater {
                        model: monitor.graphics
                        Panel {
                            id: adapter
                            required property var modelData
                            readonly property var gpu: modelData
                            readonly property var history: monitor.graphicsTrends[gpu.id] || {}
                            readonly property var readings: [
                                {name: qsTr("GPU utilization"), value: monitor.percent(gpu.busy), show: gpu.busy !== null},
                                {name: qsTr("Memory interface"), value: monitor.percent(gpu.memoryBusy), show: gpu.memoryBusy !== null},
                                {name: qsTr("VRAM"), value: gpu.memory === null ? monitor.amount(gpu.total)
                                    : qsTr("%1 of %2").arg(monitor.amount(gpu.memory)).arg(monitor.amount(gpu.total)),
                                    show: gpu.total > 0 || gpu.memory !== null},
                                {name: qsTr("Graphics clock"), value: monitor.frequency(gpu.clock, gpu.maxClock), show: gpu.clock !== null},
                                {name: qsTr("Memory clock"), value: monitor.frequency(gpu.memoryClock), show: gpu.memoryClock !== null},
                                {name: qsTr("GPU temperature"), value: monitor.temperature(gpu.temp), show: gpu.temp !== null},
                                {name: qsTr("Hotspot"), value: monitor.temperature(gpu.hotspot), show: gpu.hotspot !== null},
                                {name: qsTr("Memory temperature"), value: monitor.temperature(gpu.memoryTemp), show: gpu.memoryTemp !== null},
                                {name: qsTr("Board power"), value: gpu.watts === null ? qsTr("%1 W limit").arg(gpu.powerLimit)
                                    : gpu.watts.toFixed(1) + " W" + (gpu.powerLimit > 0 ? " / " + gpu.powerLimit.toFixed(0) + " W" : ""),
                                    show: gpu.watts !== null || gpu.powerLimit > 0},
                                {name: qsTr("Fan"), value: gpu.fanRpm === null ? monitor.percent(gpu.fanPercent) : gpu.fanRpm.toFixed(0) + " RPM",
                                    show: gpu.fanRpm !== null || gpu.fanPercent !== null},
                                {name: qsTr("PCIe link"), value: [gpu.linkSpeed ||
                                    (gpu.linkGeneration > 0 ? qsTr("Gen %1").arg(gpu.linkGeneration) : ""),
                                    gpu.linkWidth > 0 ? "×" + gpu.linkWidth : ""].filter(Boolean).join(" "),
                                    show: Boolean(gpu.linkSpeed) || gpu.linkGeneration > 0 || gpu.linkWidth > 0},
                                {name: qsTr("Performance state"), value: gpu.performance || gpu.governor, show: Boolean(gpu.performance || gpu.governor)}
                            ].filter(reading => reading.show)
                            implicitHeight: adapterBody.implicitHeight + 28

                            ColumnLayout {
                                id: adapterBody
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.margins: 14
                                spacing: 8
                                Heading { text: adapter.gpu.name; Layout.fillWidth: true; elide: Text.ElideRight }
                                Caption {
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    text: [adapter.gpu.driver, adapter.gpu.driverVersion, adapter.gpu.address, adapter.gpu.pciId]
                                        .filter(Boolean).join("  ·  ")
                                }
                                Caption {
                                    visible: adapter.gpu.busy === null && adapter.gpu.clock !== null
                                    text: qsTr("Clock history · utilization unavailable")
                                }
                                Trend {
                                    visible: (adapter.history[adapter.gpu.busy === null ? "clock" : "busy"] || []).length > 0
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 100
                                    samples: adapter.history[adapter.gpu.busy === null ? "clock" : "busy"] || []
                                    ceiling: adapter.gpu.busy === null ? Math.max(1, adapter.gpu.maxClock || 0, ...samples) : 100
                                    ink: monitor.violet
                                    gridColor: monitor.borderColor
                                }
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: monitor.width >= 940 ? 3 : 2
                                    uniformCellWidths: true
                                    columnSpacing: 14
                                    rowSpacing: 10
                                    Repeater {
                                        model: adapter.readings
                                        ColumnLayout {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            spacing: 2
                                            Caption { text: modelData.name }
                                            Heading { text: modelData.value || ""; font.pixelSize: 16 }
                                        }
                                    }
                                }
                                Caption {
                                    visible: !adapter.readings.length
                                    text: qsTr("This driver exposes adapter identity only")
                                }
                            }
                        }
                    }
                }
            }

            PageScroll {
                ColumnLayout {
                    width: parent.width
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Heading { Layout.fillWidth: true; text: qsTr("Battery and power") }
                        ComboBox {
                            Accessible.name: qsTr("Battery history window")
                            model: [qsTr("Last hour"), qsTr("Last 4 hours"), qsTr("Last 24 hours")]
                            onActivated: index => monitor.batteryHours = [1, 4, 24][index]
                        }
                    }

                    Caption {
                        visible: monitor.battery.percentage === undefined
                        text: qsTr("Waiting for battery readings…")
                    }

                    Detail {
                        visible: monitor.battery.percentage !== undefined
                        label: monitor.battery.state || qsTr("Battery")
                        value: monitor.percent(monitor.battery.percentage)
                        fraction: monitor.battery.percentage === undefined || monitor.battery.percentage === null
                            ? -1 : monitor.battery.percentage / 100
                        note: [monitor.battery.name, monitor.batterySummary].filter(Boolean).join("  ·  ")
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 10
                        Repeater {
                            model: [
                                {label: qsTr("Charge history (%)"), readings: monitor.batteryStats.charge || [], peak: 100, color: monitor.mint},
                                {label: qsTr("Power history (W)"), readings: monitor.batteryStats.rate || [], peak: 1, color: monitor.blue}
                            ]
                            Panel {
                                id: batteryChart
                                required property var modelData
                                visible: modelData.readings.length > 0
                                Layout.preferredWidth: 1
                                implicitHeight: 158
                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    Caption { text: batteryChart.modelData.label }
                                    Trend {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        samples: batteryChart.modelData.readings.map(row => row[1])
                                        positions: batteryChart.modelData.readings.map(row => 1
                                            + (row[0] - Math.floor(Date.now() / 1000)) / (monitor.batteryHours * 3600))
                                        ceiling: Math.max(batteryChart.modelData.peak, ...samples)
                                        ink: batteryChart.modelData.color
                                        gridColor: monitor.borderColor
                                    }
                                }
                            }
                        }

                        Repeater {
                            model: monitor.batteryDetails
                            Detail {
                                required property var modelData
                                label: modelData.label
                                value: modelData.value
                                note: modelData.note || ""
                            }
                        }
                    }
                }
            }

        }

        RowLayout {
            Layout.fillWidth: true
            Caption {
                Layout.fillWidth: true
                text: monitor.snapshot.uptime ? qsTr("Uptime %1").arg(monitor.elapsed(monitor.snapshot.uptime)) : ""
            }
            Caption {
                color: monitor.paused || monitor.sampleFailed ? monitor.amber : monitor.mint
                text: monitor.paused ? qsTr("Paused") : monitor.sampleFailed ? qsTr("Stale")
                    : monitor.snapshot.time ? qsTr("Live · %1 s").arg(monitor.refreshMs / 1000) : qsTr("Connecting…")
            }
        }
    }
}
