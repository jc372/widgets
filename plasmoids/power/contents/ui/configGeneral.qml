import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showPercentage: showPercentage.checked
    property alias cfg_showRate: showRate.checked
    property alias cfg_autoSwitch: autoSwitch.checked

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showPercentage; Kirigami.FormData.label: i18n("Panel shows:"); text: i18n("Charge percentage") }
        QQC2.CheckBox { id: showRate; text: i18n("Power draw on battery") }
        QQC2.CheckBox {
            id: autoSwitch
            Kirigami.FormData.label: i18n("Power profiles:")
            text: i18n("Apply the remembered profile when plugging in or unplugging")
        }
        QQC2.Label {
            text: i18n("Turn this off if Plasma's Energy Saving settings should choose the profile instead.")
            wrapMode: Text.Wrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            opacity: 0.7
        }
    }
}
