import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: control

    required property var inhibition

    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents3.Button {
        Layout.fillWidth: true
        text: control.inhibition.isManuallyInhibited
            ? i18n("Keep Screen On: On")
            : i18n("Keep Screen On: Off")
        Accessible.description: i18n("Temporarily prevents the screen from turning off and the computer from sleeping or locking automatically.")
        onClicked: {
            control.inhibition.isManuallyInhibitedError = false
            if (control.inhibition.isManuallyInhibited) {
                control.inhibition.uninhibit()
            } else {
                control.inhibition.inhibit(i18n("Keep Screen On"))
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        visible: control.inhibition.isManuallyInhibitedError
        text: i18n("Could not change the keep-awake setting.")
        wrapMode: Text.WordWrap
        color: Kirigami.Theme.negativeTextColor
    }
}
