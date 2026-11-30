import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import "Scene.js" as Scene
import "WordSource.js" as Source

WallpaperItem {
    id: root
    accentColor: "#9eb8ff"
    clip: true

    property string osName: ""
    property bool wordDirty: true

    onOsNameChanged: {
        wordDirty = true
        field.requestPaint()
    }

    Connections {
        target: root.configuration

        function onWordChanged() {
            root.wordDirty = true
            field.requestPaint()
        }
    }

    P5Support.DataSource {
        id: osRelease
        engine: "executable"
        connectedSources: ["sh -c '. /etc/os-release 2>/dev/null; printf %s \"$NAME\"'"]

        onNewData: (source, data) => {
            root.osName = (data["stdout"] || "").trim()
            disconnectSource(source)
        }
    }

    function refreshWord() {
        Scene.setWord(Source.wordFor(root.configuration.Word, root.osName, new Date(), Qt.locale().timeFormat(Locale.ShortFormat)))
        root.wordDirty = false
    }

    Rectangle {
        anchors.fill: parent
        color: "#010205"
    }

    Canvas {
        id: field
        anchors.top: parent.top
        anchors.left: parent.left
        width: Math.ceil(parent.width * renderScale)
        height: Math.ceil(parent.height * renderScale)
        transformOrigin: Item.TopLeft
        scale: 1 / renderScale
        property real elapsed: 0
        property double lastFrame: 0
        property int wordCycle: -1
        readonly property var plates: ({
            earth: Qt.resolvedUrl("EarthOrbit.jpg").toString(),
            hole: Qt.resolvedUrl("BlackHole.jpg").toString(),
            nebula: Qt.resolvedUrl("Nebula.png").toString(),
            starship: Qt.resolvedUrl("Starship.png").toString(),
            destination: Qt.resolvedUrl("DestinationGalaxy.jpg").toString()
        })
        readonly property real duration: 300

        // Render fewer pixels on large monitors, then scale the whole painted item.
        readonly property real renderScale: Math.min(1, 1920 / Math.max(1, parent.width),
                                                     1200 / Math.max(1, parent.height))

        Timer {
            interval: 33
            repeat: true
            running: field.visible && field.elapsed < field.duration
            onRunningChanged: field.lastFrame = 0
            onTriggered: {
                const now = Date.now()
                if (field.lastFrame)
                    field.elapsed = Math.min(field.duration,
                                             field.elapsed + Math.max(0, now - field.lastFrame) / 1000)
                field.lastFrame = now
                field.requestPaint()
            }
        }

        onCanvasSizeChanged: requestPaint()
        onAvailableChanged: {
            if (available) {
                for (const name in plates)
                    loadImage(plates[name])
                requestPaint()
            }
        }
        onImageLoaded: requestPaint()

        onPaint: {
            if (canvasSize.width < 42 || canvasSize.height < 24)
                return
            const ctx = getContext("2d")
            const cycle = Math.floor(elapsed / Scene.cycleLength)
            if (root.wordDirty || cycle !== wordCycle) {
                root.refreshWord()
                wordCycle = cycle
            }
            // Leave the starship at its destination when the animation budget ends.
            const phase = elapsed >= duration ? Scene.restPhase : elapsed % Scene.cycleLength
            Scene.draw(ctx, canvasSize.width, canvasSize.height, phase, cycle, {
                earth: isImageLoaded(plates.earth) ? plates.earth : "",
                hole: isImageLoaded(plates.hole) ? plates.hole : "",
                nebula: isImageLoaded(plates.nebula) ? plates.nebula : "",
                starship: isImageLoaded(plates.starship) ? plates.starship : "",
                destination: isImageLoaded(plates.destination) ? plates.destination : ""
            })
        }
    }
}
