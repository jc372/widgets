import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showOffline: showOffline.checked

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showOffline; Kirigami.FormData.label: i18n("Machines:"); text: i18n("List offline machines too") }
    }
}
