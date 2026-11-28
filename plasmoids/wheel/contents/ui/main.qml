import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property int agentsIndex: 4
    readonly property int batteryIndex: 0
    readonly property var sharedPanel: selected === agentsIndex ? agents : selected === batteryIndex ? battery : null
    property int selected: -1
    readonly property var choices: [
        { title: "BATTERY", icon: "battery-good", subtitle: "Power & charge", accent: "#70f5a9" },
        { title: "VOLUME", section: "audio", icon: "audio-volume-high", subtitle: "Sound controls", accent: "#ffca78" },
        { title: "WI-FI", section: "wifi", icon: "network-wireless", subtitle: "Wireless network", accent: "#5de7ff" },
        { title: "BLUETOOTH", section: "bluetooth", icon: "bluetooth", subtitle: "Paired devices", accent: "#91aaff" },
        { title: "AGENTS", icon: "applications-development", subtitle: "Coding copilots", accent: "#cb9dff" },
        { title: "TYPE", section: "keyboard", icon: "input-keyboard", subtitle: "Keyboard layout", accent: "#ff91b1" }
    ]
    readonly property color cyan: "#5de7ff"
    readonly property color violet: "#b18cff"

    Plasmoid.icon: "applications-games"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    Plasmoid.hasConfigurationInterface: true
    toolTipMainText: "Quick Wheel"
    toolTipSubText: "Press F7 to open"

    // Plasma's global shortcut activates the applet as though its tray icon were clicked.
    Component.onCompleted: {
        if (String(Plasmoid.globalShortcut) === "") Plasmoid.globalShortcut = "F7"
    }

    function inspect(index) {
        selected = index
        if (sharedPanel && (sharedPanel.status === Loader.Null || sharedPanel.status === Loader.Error))
            sharedPanel.load(false)
    }
    function back() { selected = -1 }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Open Quick Wheel"
            icon.name: "applications-games"
            onTriggered: root.expanded = !root.expanded
        }
    ]

    // Load the packaged sibling's original page, with a fallback for repo-linked installs.
    component WidgetController: Loader {
        id: controller
        required property string folder
        required property string panelName
        required property int sector
        property var options: ({})
        property bool triedRepo: false
        visible: false

        function load(fromRepo) {
            triedRepo = fromRepo
            const directory = fromRepo ? folder : "com.github.jc372." + folder
            const initial = Object.assign({
                settings: root.widgetSettings,
                inTray: true,
                opened: Qt.binding(() => root.expanded && root.selected === controller.sector)
            }, options)
            setSource(Qt.resolvedUrl("../../../" + directory + "/contents/ui/" + panelName + ".qml"), initial)
        }

        onStatusChanged: if (status === Loader.Error && !triedRepo) Qt.callLater(load, true)
        Connections {
            target: controller.item
            function onDismiss() { root.expanded = false }
        }
    }

    WidgetController {
        id: agents
        folder: "agents"; panelName: "AgentsPanel"; sector: root.agentsIndex
        options: ({ arcade: true })
    }

    WidgetController {
        id: battery
        folder: "power"; panelName: "PowerPanel"; sector: root.batteryIndex
    }

    readonly property var widgetSettings: Plasmoid.configuration
    onExpandedChanged: if (root.expanded) root.back()

    compactRepresentation: MouseArea {
        acceptedButtons: Qt.LeftButton
        onClicked: root.expanded = !root.expanded
        Kirigami.Icon { anchors.centerIn: parent; width: Math.min(parent.width, parent.height) * 0.78; height: width; source: "applications-games" }
    }

    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: 560
        Layout.preferredHeight: 560
        collapseMarginsHint: true
        id: popup
        focus: true
        Connections {
            target: root
            function onExpandedChanged() {
                if (root.expanded) popup.forceActiveFocus()
            }
            function onSelectedChanged() {
                if (root.selected < 0 && root.expanded) popup.forceActiveFocus()
            }
        }
        Keys.onPressed: (event) => {
            if (root.selected >= 0) return
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_6) {
                root.inspect(event.key - Qt.Key_1)
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                const step = event.key === Qt.Key_Right ? 1 : -1
                wheelArea.highlighted = wheelArea.highlighted < 0 ? 0 : (wheelArea.highlighted + step + 6) % 6
            } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && wheelArea.highlighted >= 0) {
                root.inspect(wheelArea.highlighted)
            } else {
                return
            }
            event.accepted = true
        }
        Keys.onEscapePressed: (event) => {
            if (root.selected === root.agentsIndex && agents.item && agents.item.view === "add") {
                agents.item.view = "list"
                agents.item.addTile = null
            } else if (root.selected >= 0) root.back()
            else root.expanded = false
            event.accepted = true
        }

        Rectangle {
            anchors.fill: parent
            radius: 22
            border.color: "#384466"
            border.width: 1
            gradient: Gradient {
                GradientStop { position: 0; color: "#151d34" }
                GradientStop { position: 0.65; color: "#0b1020" }
                GradientStop { position: 1; color: "#111b30" }
            }

            Image {
                anchors.fill: parent
                anchors.margins: 1
                source: "../images/rocket-launch.png"
                fillMode: Image.PreserveAspectCrop
                smooth: false
                clip: true
                opacity: root.selected < 0 ? 0.92 : 0.16
                Behavior on opacity { NumberAnimation { duration: 240 } }
            }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: "transparent"
                border.color: root.cyan
                border.width: 1
                opacity: 0.3
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    PlasmaComponents3.Label {
                        text: root.selected < 0 ? "QUICK WHEEL" : root.choices[root.selected].title
                        font.pixelSize: 17
                        font.bold: true
                        font.letterSpacing: 2
                        color: root.cyan
                        Layout.fillWidth: true
                    }
                    PlasmaComponents3.Label { text: "F7  /  ESC"; color: "#8792ae"; font.pixelSize: 10 }
                }

                Item {
                    id: wheelArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.selected < 0
                    readonly property real diameter: Math.max(0, Math.min(width - 32, height - 50, 392))
                    property real deployment: 0
                    property int highlighted: -1
                    readonly property var scanned: highlighted >= 0 ? root.choices[highlighted] : null

                    function deploy() {
                        if (!visible || !root.expanded) return
                        highlighted = -1
                        arrival.restart()
                    }

                    onVisibleChanged: deploy()
                    Component.onCompleted: deploy()
                    Connections {
                        target: root
                        function onExpandedChanged() { wheelArea.deploy() }
                    }
                    NumberAnimation {
                        id: arrival
                        target: wheelArea; property: "deployment"
                        from: 0; to: 1; duration: 560; easing.type: Easing.OutCubic
                    }

                    Item {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: -Math.min(22, wheelArea.width * 0.04)
                        width: wheelArea.diameter; height: width
                        RadialDial {
                            id: dial
                            anchors.fill: parent
                            visible: root.expanded && wheelArea.visible
                            choices: root.choices
                            deployment: wheelArea.deployment
                            highlighted: wheelArea.highlighted
                            pressed: selector.pressed
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: dial.innerRadius * 1.88; height: width; radius: width / 2
                            opacity: wheelArea.deployment
                            scale: 0.72 + opacity * 0.28
                            color: "#101a30"
                            border.width: 2
                            property color accent: wheelArea.scanned ? wheelArea.scanned.accent : root.violet
                            border.color: accent
                            Behavior on accent { ColorAnimation { duration: 170 } }

                            Column {
                                anchors.centerIn: parent; spacing: 5
                                Kirigami.Icon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 32; height: width
                                    source: wheelArea.scanned ? wheelArea.scanned.icon : "applications-games"
                                    color: wheelArea.scanned ? wheelArea.scanned.accent : root.violet
                                }
                                PlasmaComponents3.Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: wheelArea.scanned ? wheelArea.scanned.title : "SELECT"
                                    color: "#edf5ff"; font.bold: true; font.letterSpacing: 1; font.pixelSize: 12
                                }
                                PlasmaComponents3.Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: wheelArea.scanned !== null
                                    text: wheelArea.scanned ? wheelArea.scanned.subtitle : ""
                                    color: "#a6b7d3"; font.pixelSize: 11
                                }
                            }
                        }

                        Repeater {
                            model: root.choices
                            delegate: Column {
                                id: node
                                required property int index
                                required property var modelData
                                readonly property bool lit: wheelArea.highlighted === index
                                readonly property real progress: Math.max(0, Math.min(1, (wheelArea.deployment - index * 0.055) / 0.725))
                                readonly property real angle: (-90 + index * 60) * Math.PI / 180 - (1 - progress) * 0.42
                                readonly property real orbit: dial.radius * (0.35 + progress * 0.33)
                                width: 106; spacing: 5
                                x: dial.width / 2 + Math.cos(angle) * orbit - width / 2
                                y: dial.height / 2 + Math.sin(angle) * orbit - height / 2
                                opacity: progress
                                scale: lit ? (selector.pressed ? 0.95 : 1.13) : 1
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                Kirigami.Icon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    source: node.modelData.icon; width: 27; height: width
                                    color: node.lit ? node.modelData.accent : "#c3d2ec"
                                }
                                PlasmaComponents3.Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: node.modelData.title
                                    color: node.lit ? "white" : "#c5cee1"
                                    font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.8
                                }
                            }
                        }

                        MouseArea {
                            id: selector
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: wheelArea.highlighted >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onPositionChanged: (mouse) => wheelArea.highlighted = dial.sectorAt(mouse.x, mouse.y)
                            onExited: wheelArea.highlighted = -1
                            onClicked: (mouse) => {
                                const sector = dial.sectorAt(mouse.x, mouse.y)
                                if (sector >= 0) root.inspect(sector)
                            }
                        }
                    }

                    PlasmaComponents3.Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        text: "CLICK A SECTOR   ·   1–6 TO SELECT"
                        color: "#9aaac3"; font.pixelSize: 10; font.letterSpacing: 1.1
                    }
                }

                ColumnLayout {
                    visible: root.selected >= 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10
                    onVisibleChanged: if (visible) detailArrival.restart()
                    NumberAnimation on opacity {
                        id: detailArrival
                        running: false; from: 0; to: 1; duration: 290
                        easing.type: Easing.OutCubic
                    }

                    PlasmaComponents3.Button { text: "‹  WHEEL"; onClicked: root.back() }

                    Loader {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: root.sharedPanel !== null && root.sharedPanel.status === Loader.Ready
                        visible: active
                        sourceComponent: root.sharedPanel && root.sharedPanel.item ? root.sharedPanel.item.page : null
                        Kirigami.Theme.inherit: false
                        Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
                    }

                    PlasmaComponents3.Label {
                        visible: root.sharedPanel !== null && root.sharedPanel.status !== Loader.Ready
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        wrapMode: Text.Wrap
                        color: "#d3dcef"
                        text: root.sharedPanel && root.sharedPanel.status === Loader.Error
                            ? "Update the " + (root.selected === root.batteryIndex ? "Power" : "Agents") + " widget to open its controls here."
                            : "Opening…"
                    }

                    Loader {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: root.selected >= 0 && root.sharedPanel === null
                        visible: active
                        sourceComponent: Component {
                            SystemPanel {
                                section: root.selected >= 0 ? root.choices[root.selected].section || "" : ""
                                accent: root.selected >= 0 ? root.choices[root.selected].accent : root.cyan
                            }
                        }
                    }
                }
            }
        }
    }
}
