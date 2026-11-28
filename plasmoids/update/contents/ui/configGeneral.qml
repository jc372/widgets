import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_checkIntervalHours: hours.value

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: hours
            Kirigami.FormData.label: i18n("Check for updates every:")
            from: 1; to: 48
            textFromValue: (v) => i18np("%1 hour", "%1 hours", v)
            valueFromText: (t) => parseInt(t)
        }
    }
}
