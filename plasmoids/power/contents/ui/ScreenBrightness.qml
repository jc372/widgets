import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.brightnesscontrolplugin as Brightness
import org.kde.kirigami as Kirigami

ColumnLayout {
    readonly property bool available: screenBrightness.isBrightnessAvailable

    spacing: Kirigami.Units.smallSpacing

    Brightness.ScreenBrightnessControl {
        id: screenBrightness
        isSilent: true
    }

    Repeater {
        model: screenBrightness.displays

        delegate: ColumnLayout {
            id: display
            required property string displayName
            required property bool isInternal
            required property int brightness
            required property int maxBrightness

            visible: isInternal && maxBrightness > 0
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: i18n("Screen brightness")
                }
                PlasmaComponents3.Label {
                    text: i18nc("brightness percentage", "%1%", Math.round(slider.value * 100 / Math.max(1, display.maxBrightness)))
                }
            }

            PlasmaComponents3.Slider {
                id: slider
                Layout.fillWidth: true
                Accessible.name: i18n("Screen brightness")
                from: Math.max(1, Math.round(display.maxBrightness * 0.01))
                to: Math.max(from, display.maxBrightness)
                stepSize: Math.max(1, Math.round(display.maxBrightness * 0.01))
                value: display.brightness
                onMoved: screenBrightness.setBrightness(display.displayName, Math.round(value))
            }
        }
    }
}
