import QtQuick

Canvas {
    id: dial
    required property var choices
    required property real deployment
    property int highlighted: -1
    property bool pressed: false
    property real sweep: 0
    readonly property real radius: Math.min(width, height) / 2
    readonly property real innerRadius: radius * 0.40
    readonly property real outerRadius: radius * 0.94
    readonly property real step: 2 * Math.PI / choices.length

    function sectorAt(x, y) {
        const dx = x - width / 2
        const dy = y - height / 2
        const distance = Math.sqrt(dx * dx + dy * dy)
        if (distance < innerRadius || distance > radius) return -1
        const angle = (Math.atan2(dy, dx) + Math.PI / 2 + step / 2 + 2 * Math.PI) % (2 * Math.PI)
        return Math.floor(angle / step)
    }

    onHighlightedChanged: requestPaint()
    onPressedChanged: requestPaint()
    onDeploymentChanged: requestPaint()
    onSweepChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    NumberAnimation on sweep {
        from: 0; to: 360; duration: 14000
        loops: Animation.Infinite
        running: dial.visible
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        if (radius <= 0) return
        ctx.translate(width / 2, height / 2)
        ctx.scale(0.76 + deployment * 0.24, 0.76 + deployment * 0.24)
        ctx.rotate((1 - deployment) * -0.42)
        ctx.globalAlpha = Math.min(1, deployment)
        for (let i = 0; i < choices.length; i++) {
            const center = i * step - Math.PI / 2
            const start = center - step / 2 + 0.026
            const end = center + step / 2 - 0.026
            const active = highlighted === i
            const accent = choices[i].accent
            const r = outerRadius + (active ? 3 : 0)
            const fill = ctx.createRadialGradient(0, 0, innerRadius, 0, 0, r)
            fill.addColorStop(0, "#10182c")
            fill.addColorStop(1, active ? (pressed ? "#3c5272" : "#243753") : "#141f36")
            ctx.beginPath()
            ctx.arc(0, 0, r, start, end, false)
            ctx.arc(0, 0, innerRadius, end, start, true)
            ctx.closePath()
            ctx.fillStyle = fill
            ctx.fill()
            ctx.lineWidth = active ? 2 : 1
            ctx.strokeStyle = active ? accent : "#364761"
            ctx.stroke()
            ctx.globalAlpha = active ? deployment : deployment * 0.48
            ctx.beginPath()
            ctx.arc(0, 0, r - 7, center - 0.22, center + 0.22)
            ctx.strokeStyle = accent
            ctx.stroke()
            ctx.globalAlpha = deployment
        }
        for (let tick = 0; tick < 60; tick++) {
            const angle = tick * Math.PI / 30
            const distance = (tick * 6 - sweep + 360) % 360
            const length = tick % 5 === 0 ? 5 : 2
            ctx.globalAlpha = deployment * (0.25 + Math.max(0, 1 - distance / 72) * 0.75)
            ctx.beginPath()
            ctx.moveTo(Math.cos(angle) * (radius - length), Math.sin(angle) * (radius - length))
            ctx.lineTo(Math.cos(angle) * radius, Math.sin(angle) * radius)
            ctx.strokeStyle = "#7cddff"
            ctx.lineWidth = 1
            ctx.stroke()
        }
    }
}
