import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property int cfg_refreshIntervalSec
    property var cfg_hiddenAgents

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: minutes
            Kirigami.FormData.label: i18n("Check usage every:")
            from: 1; to: 60
            value: Math.round(cfg_refreshIntervalSec / 60)
            onValueModified: cfg_refreshIntervalSec = value * 60
            textFromValue: (v) => i18np("%1 minute", "%1 minutes", v)
            valueFromText: (t) => parseInt(t)
        }
        QQC2.Label {
            text: i18n("Near a limit (90%), it checks every 3 minutes, like Omarchy.")
            opacity: 0.7
            wrapMode: Text.Wrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }
        QQC2.Button {
            Kirigami.FormData.label: i18n("Hidden agents:")
            visible: (cfg_hiddenAgents || []).length > 0
            text: i18n("Show %1 again", (cfg_hiddenAgents || []).join(", "))
            icon.name: "view-visible"
            onClicked: cfg_hiddenAgents = []
        }
        QQC2.Label {
            visible: (cfg_hiddenAgents || []).length === 0
            Kirigami.FormData.label: i18n("Hidden agents:")
            text: i18n("None")
            opacity: 0.7
        }
    }
}
