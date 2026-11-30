import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "js/usage.js" as Usage

KCM.SimpleKCM {
    id: page

    property string cfg_countMode: "focused"
    property alias cfg_retentionMonths: retentionSpin.value
    property alias cfg_lockCheckSeconds: lockCheckSpin.value
    property alias cfg_timerWarnMinutes: warnSpin.value
    property alias cfg_showTotalInCompact: showTotalCheck.checked

    property string cfg_countModeDefault: "focused"
    property int cfg_retentionMonthsDefault: 12
    property int cfg_lockCheckSecondsDefault: 10
    property int cfg_timerWarnMinutesDefault: 5
    property bool cfg_showTotalInCompactDefault: true

    Kirigami.FormLayout {
        PlasmaComponents3.ComboBox {
            id: countBox
            Kirigami.FormData.label: i18n("Count time for:")
            readonly property var modes: [
                {
                    key: "focused",
                    text: i18n("The application in front")
                },
                {
                    key: "visible",
                    text: i18n("Every application with a visible window")
                },
                {
                    key: "audio",
                    text: i18n("The application in front, and any playing sound")
                },
                {
                    key: "all",
                    text: i18n("Every open application, even minimized")
                }
            ]
            model: modes
            textRole: "text"
            currentIndex: Math.max(0, modes.findIndex(m => m.key === Usage.normalizeCountMode(page.cfg_countMode)))
            onActivated: index => page.cfg_countMode = modes[index].key
        }

        PlasmaComponents3.Label {
            visible: page.cfg_countMode !== "focused"
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.WordWrap
            text: i18n("Each of these applications is credited with the whole time, so the times of the applications can add up to more than the day's total. The total counts the time in which at least one of them was in use.")
            color: Kirigami.Theme.neutralTextColor
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }

        PlasmaComponents3.SpinBox {
            id: retentionSpin
            Kirigami.FormData.label: i18n("Keep history for (months):")
            from: 12
            to: 60
        }

        PlasmaComponents3.SpinBox {
            id: lockCheckSpin
            Kirigami.FormData.label: i18n("Check screen lock every (seconds):")
            from: 2
            to: 60
        }

        PlasmaComponents3.SpinBox {
            id: warnSpin
            Kirigami.FormData.label: i18n("Warn before a timer or goal ends (minutes, 0 = off):")
            from: 0
            to: 60
        }

        PlasmaComponents3.CheckBox {
            id: showTotalCheck
            Kirigami.FormData.label: i18n("Panel:")
            text: i18n("Show today's total next to the icon")
        }
    }
}
