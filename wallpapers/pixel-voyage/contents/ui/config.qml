import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    property alias cfg_Word: word.text

    QQC2.TextField {
        id: word
        Kirigami.FormData.label: i18n("Word:")
        placeholderText: i18n("Your OS name and the time")
        maxLength: 24
    }

    QQC2.Label {
        wrapMode: Text.Wrap
        opacity: 0.7
        Layout.maximumWidth: Kirigami.Units.gridUnit * 20
        text: i18n("Letters, digits, spaces and : - . / ' ! ? Leave empty to show your OS name and the current time.")
    }
}
