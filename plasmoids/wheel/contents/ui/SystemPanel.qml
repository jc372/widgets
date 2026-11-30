import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.workspace.keyboardlayout as Keyboards

ColumnLayout {
    id: panel
    required property string section
    required property color accent

    property var reading: null
    property string readingRequest: ""
    property string actionRequest: ""
    property string errorText: ""
    property int serial: 0
    readonly property bool busy: actionRequest !== ""
    readonly property var output: reading && reading.output ? reading.output : null
    readonly property var input: reading && reading.input ? reading.input : null
    readonly property bool powered: reading !== null && reading.powered === true
    readonly property var selectedLayout: keyboard.layoutsList[keyboard.layout]
    readonly property var settingsModule: ({
        audio: "kcm_pulseaudio", wifi: "kcm_networkmanagement",
        bluetooth: "kcm_bluetooth", keyboard: "kcm_keyboard"
    })
    readonly property string helper: "bash " + quote(decodeURIComponent(Qt.resolvedUrl("../code/system.sh").toString().replace(/^file:\/\//, "")))

    function quote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    function command(args) {
        return helper + " " + args.map(quote).join(" ") + " # " + Date.now() + "-" + (++serial)
    }

    function reload() {
        if (section === "keyboard" || readingRequest || busy) return
        readingRequest = command([section])
        exec.connectSource(readingRequest)
    }

    function act(args) {
        if (busy) return
        errorText = ""
        readingRequest = ""
        actionRequest = command(args)
        exec.connectSource(actionRequest)
    }

    function openSettings() {
        if (busy) return
        errorText = ""
        actionRequest = "setsid -f kcmshell6 " + quote(settingsModule[section])
            + " </dev/null >/dev/null 2>&1 # " + (++serial)
        exec.connectSource(actionRequest)
    }

    function statusText() {
        if (section === "keyboard")
            return selectedLayout ? (selectedLayout.longName || selectedLayout.shortName) : "No layout information from Plasma"
        if (!reading) return readingRequest ? "Reading system status…" : "Status unavailable"
        if (section === "audio") {
            if (!output) return "No default audio output"
            return (output.muted ? "Output muted" : "Output active") + " · " + Math.round(output.level * 100) + "%"
        }
        if (section === "wifi") {
            if (!powered) return "Wi-Fi is off"
            return reading.network ? "Connected to " + reading.network : "Wi-Fi is on · No active network"
        }
        return powered ? "Bluetooth is on" : "Bluetooth is off"
    }

    Keyboards.KeyboardLayout { id: keyboard }
    Component.onCompleted: {
        if (section === "keyboard") keyboard.initialize()
        else reload()
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            const failed = data["exit code"] !== 0
            const diagnostic = String(data.stderr || data.stdout || "").trim().split("\n").slice(-1)[0]
            if (source === panel.actionRequest) {
                panel.actionRequest = ""
                if (failed) panel.errorText = diagnostic || "The device did not accept the change."
                panel.reload()
                return
            }
            if (source !== panel.readingRequest) return
            panel.readingRequest = ""
            if (failed) {
                panel.reading = null
                if (!panel.errorText) panel.errorText = diagnostic || "Could not read status from the system."
                return
            }
            try {
                panel.reading = JSON.parse(data.stdout)
            } catch (e) {
                panel.reading = null
                panel.errorText = "Could not read status from the system."
            }
        }
    }

    Timer { interval: 6000; repeat: true; running: panel.section !== "keyboard"; onTriggered: panel.reload() }
    Timer {
        id: volumeCommit
        interval: 180
        onTriggered: if (!slider.pressed) panel.act(["volume", slider.value])
    }

    spacing: 12

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: status.implicitHeight + 28
        color: "#eb10192c"
        border.color: panel.accent
        radius: 12
        PlasmaComponents3.Label {
            id: status
            anchors.fill: parent
            anchors.margins: 14
            text: panel.statusText()
            textFormat: Text.PlainText
            color: "#e7f3ff"
            wrapMode: Text.Wrap
            verticalAlignment: Text.AlignVCenter
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: panel.section === "audio"
        PlasmaComponents3.Label { text: "Volume"; color: "#dce7ff" }
        PlasmaComponents3.Slider {
            id: slider
            Layout.fillWidth: true
            from: 0; to: 100; stepSize: 1
            enabled: panel.output !== null && !panel.busy
            value: panel.output ? Math.min(100, Math.round(panel.output.level * 100)) : 0
            onMoved: volumeCommit.restart()
            onPressedChanged: if (!pressed && enabled) volumeCommit.restart()
        }
        PlasmaComponents3.Button {
            text: panel.output && panel.output.muted ? "Unmute" : "Mute"
            enabled: panel.output !== null && !panel.busy
            onClicked: panel.act(["speaker-mute"])
        }
    }

    PlasmaComponents3.Button {
        visible: panel.section === "audio"
        text: panel.input && panel.input.muted ? "Unmute microphone" : "Mute microphone"
        enabled: panel.input !== null && !panel.busy
        icon.name: panel.input && panel.input.muted ? "microphone-sensitivity-muted" : "microphone-sensitivity-high"
        onClicked: panel.act(["mic-mute"])
    }

    PlasmaComponents3.Button {
        visible: panel.section === "wifi" || panel.section === "bluetooth"
        text: panel.powered ? "Turn off" : "Turn on"
        enabled: panel.reading !== null && !panel.busy
        onClicked: panel.act([panel.section === "wifi" ? "wifi-power" : "bt-power", panel.powered ? "off" : "on"])
    }

    PlasmaComponents3.Button {
        visible: panel.section === "keyboard"
        text: "Next keyboard layout"
        enabled: keyboard.layoutsList.length > 1
        onClicked: keyboard.switchToNextLayout()
    }

    PlasmaComponents3.ScrollView {
        id: devices
        visible: panel.powered && (panel.section === "wifi" || panel.section === "bluetooth")
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth

        ColumnLayout {
            width: devices.availableWidth
            PlasmaComponents3.Label {
                text: panel.section === "wifi" ? "Saved Wi-Fi networks" : "Paired devices"
                color: panel.accent
                font.bold: true
            }
            Repeater {
                id: entries
                model: panel.reading ? (panel.section === "wifi" ? panel.reading.profiles || [] : panel.reading.devices || []) : []
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: "#e7f3ff"
                    }
                    PlasmaComponents3.Button {
                        text: modelData.connected ? "Disconnect" : "Connect"
                        enabled: !panel.busy
                        onClicked: {
                            if (panel.section === "wifi") panel.act(["wifi-connect", modelData.id])
                            else panel.act(["bt-device", modelData.connected ? "disconnect" : "connect", modelData.id])
                        }
                    }
                }
            }
            PlasmaComponents3.Label {
                visible: entries.count === 0
                text: panel.section === "wifi" ? "Open settings to join a new network." : "Open settings to pair a device."
                wrapMode: Text.Wrap
                color: "#c0cce1"
                Layout.fillWidth: true
            }
        }
    }

    Item { Layout.fillHeight: true; visible: !devices.visible }

    PlasmaComponents3.Label {
        visible: text !== ""
        text: panel.busy ? "Applying change…" : panel.errorText
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
        color: panel.busy ? panel.accent : "#ffb1a8"
        Layout.fillWidth: true
    }

    RowLayout {
        PlasmaComponents3.Button { text: "Open settings"; icon.name: "configure"; enabled: !panel.busy; onClicked: panel.openSettings() }
        PlasmaComponents3.Button {
            visible: panel.section !== "keyboard"
            text: "Refresh"
            icon.name: "view-refresh"
            enabled: !panel.busy && !panel.readingRequest
            onClicked: { panel.errorText = ""; panel.reload() }
        }
    }
}
