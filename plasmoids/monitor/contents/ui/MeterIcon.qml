import QtQuick

// The panel icon: three small bars for CPU, memory and the hottest sensor, drawn live so the
// icon itself is a glanceable load meter. It needs no icon font, so it looks the same everywhere.
Item {
    id: icon

    // Fractions 0..1, or a negative value while unknown (drawn as a short idle bar).
    property real cpu: -1
    property real memory: -1
    property real heat: -1
    property color ink: "white"
    property color alert: "red"
    property bool hot: false

    readonly property real side: Math.min(width, height)
    readonly property real barWidth: Math.max(3, Math.round(side * 0.22))
    readonly property real gap: Math.max(1, Math.round(side * 0.09))
    readonly property real area: Math.round(side * 0.84)

    // A floor so an idle machine still reads as three bars. Before the first reading the bars
    // form a rising staircase, the shape of a meter.
    function level(value, index) {
        return value < 0 ? 0.45 + 0.25 * index : 0.32 + 0.68 * Math.max(0, Math.min(1, value))
    }

    Rectangle {
        // Baseline under the bars.
        x: Math.round((icon.width - (3 * icon.barWidth + 2 * icon.gap)) / 2) - 1
        y: Math.round((icon.height + icon.area) / 2)
        width: 3 * icon.barWidth + 2 * icon.gap + 2
        height: Math.max(1, Math.round(icon.side * 0.06))
        radius: height / 2
        color: icon.ink
        opacity: 0.55
    }

    Repeater {
        model: [icon.cpu, icon.memory, icon.heat]
        Rectangle {
            required property real modelData
            required property int index
            readonly property real fill: icon.level(modelData, index)
            x: Math.round((icon.width - (3 * icon.barWidth + 2 * icon.gap)) / 2) + index * (icon.barWidth + icon.gap)
            width: icon.barWidth
            height: Math.round(icon.area * fill)
            y: Math.round((icon.height + icon.area) / 2) - height
            radius: Math.min(2, width / 2)
            // The third bar turns to the alert colour when a sensor is at its limit.
            color: index === 2 && icon.hot ? icon.alert : icon.ink
            opacity: modelData < 0 ? 0.75 : 1
            Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        }
    }
}
