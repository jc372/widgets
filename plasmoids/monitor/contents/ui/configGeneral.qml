import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property string cfg_startPage
    property string cfg_processView
    property string cfg_coreView
    property string cfg_sensorView
    property int cfg_refreshMs
    property var cfg_hiddenSensors: []

    component Choice: QQC2.ComboBox {
        property var choices: []     // [[key, title]]
        property var current
        signal chosen(var key)
        model: choices.map(choice => choice[1])
        currentIndex: Math.max(0, choices.findIndex(choice => choice[0] === current))
        onActivated: index => chosen(choices[index][0])
    }

    Kirigami.FormLayout {
        Choice {
            Kirigami.FormData.label: i18n("Open on:")
            choices: [["overview", i18n("Overview")], ["processes", i18n("Processes")], ["cpu", i18n("CPU & Memory")],
                      ["gpu", i18n("GPU")], ["power", i18n("Power")], ["storage", i18n("Storage")],
                      ["network", i18n("Network")], ["sensors", i18n("Sensors")], ["system", i18n("System")]]
            current: page.cfg_startPage
            onChosen: key => page.cfg_startPage = key
        }
        Choice {
            Kirigami.FormData.label: i18n("Processes:")
            choices: [["heatmap", i18n("Heatmap")], ["list", i18n("List")]]
            current: page.cfg_processView
            onChosen: key => page.cfg_processView = key
        }
        Choice {
            Kirigami.FormData.label: i18n("CPU cores:")
            choices: [["bars", i18n("Bars side by side")], ["graphs", i18n("A graph per core")]]
            current: page.cfg_coreView
            onChosen: key => page.cfg_coreView = key
        }
        Choice {
            Kirigami.FormData.label: i18n("Temperatures:")
            choices: [["bars", i18n("Bars")], ["list", i18n("List")]]
            current: page.cfg_sensorView
            onChosen: key => page.cfg_sensorView = key
        }
        Choice {
            Kirigami.FormData.label: i18n("Update every:")
            choices: [[1000, i18n("1 second")], [2000, i18n("2 seconds")], [5000, i18n("5 seconds")]]
            current: page.cfg_refreshMs
            onChosen: key => page.cfg_refreshMs = key
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Hidden sensors:")
            QQC2.Label {
                text: page.cfg_hiddenSensors.length ? Array.from(page.cfg_hiddenSensors).join(", ") : i18n("None")
                wrapMode: Text.Wrap
                Layout.maximumWidth: Kirigami.Units.gridUnit * 16
            }
            QQC2.Button {
                visible: page.cfg_hiddenSensors.length > 0
                text: i18n("Show all")
                onClicked: page.cfg_hiddenSensors = []
            }
        }
        QQC2.Label {
            text: i18n("The dashboard's View menu changes these too.")
            wrapMode: Text.Wrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            opacity: 0.7
        }
    }
}
