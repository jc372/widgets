import QtQuick
import QtQuick.Shapes

// Owl, the panel icon: an owl face in the theme's text colour. Its pupils are live: the left
// one grows with CPU load, the right one with memory use, and both (and the beak) turn the alert
// colour when a sensor is at its limit. Drawn with vector shapes on a 24-unit grid, so it stays
// crisp at any panel size and needs no icon font. It only redraws when a reading changes.
Item {
    id: owl

    // Fractions 0..1, or negative while unknown.
    property real cpu: -1
    property real memory: -1
    property bool hot: false
    property color ink: "white"
    property color alert: "red"

    readonly property real unit: Math.min(width, height) / 24
    readonly property color pupilColor: hot ? alert : ink
    function pupil(value) { return value < 0 ? 1.4 : 0.7 + 1.9 * Math.max(0, Math.min(1, value)) }

    Shape {
        width: 24
        height: 24
        anchors.centerIn: parent
        scale: owl.unit
        preferredRendererType: Shape.CurveRenderer

        // Head with ear tufts.
        ShapePath {
            strokeColor: owl.ink
            strokeWidth: 1.7
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M2.6 5.2 L7 7.6 Q12 6.2 17 7.6 L21.4 5.2 L20.9 13.4 Q20.9 21.2 12 21.2 Q3.1 21.2 3.1 13.4 Z" }
        }
        // Brow: the V of an owl's facial disc, meeting above the beak.
        ShapePath {
            strokeColor: owl.ink
            strokeWidth: 1.4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M4.6 9.6 Q8.4 8.6 12 11.6 Q15.6 8.6 19.4 9.6" }
        }
        // Eye rings.
        ShapePath {
            strokeColor: owl.ink
            strokeWidth: 1.4
            fillColor: "transparent"
            PathAngleArc { centerX: 8.5; centerY: 13.6; radiusX: 3.3; radiusY: 3.3; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: owl.ink
            strokeWidth: 1.4
            fillColor: "transparent"
            PathAngleArc { centerX: 15.5; centerY: 13.6; radiusX: 3.3; radiusY: 3.3; startAngle: 0; sweepAngle: 360 }
        }
        // Pupils: left CPU, right memory.
        ShapePath {
            strokeColor: "transparent"
            fillColor: owl.pupilColor
            PathAngleArc { centerX: 8.5; centerY: 13.6; radiusX: owl.pupil(owl.cpu); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: owl.pupilColor
            PathAngleArc { centerX: 15.5; centerY: 13.6; radiusX: owl.pupil(owl.memory); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        // Beak.
        ShapePath {
            strokeColor: "transparent"
            fillColor: owl.pupilColor
            PathSvg { path: "M10.6 16.2 L13.4 16.2 L12 19.4 Z" }
        }
    }
}
