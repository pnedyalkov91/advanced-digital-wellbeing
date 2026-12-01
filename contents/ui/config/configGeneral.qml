import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "../js/usage.js" as Usage

KCM.SimpleKCM {
    id: page

    property string cfg_countMode: "focused"
    property alias cfg_retentionMonths: retentionSpin.value
    property alias cfg_lockCheckSeconds: lockCheckSpin.value

    property string cfg_countModeDefault: "focused"
    property int cfg_retentionMonthsDefault: 12
    property int cfg_lockCheckSecondsDefault: 10

    ConfigGrid {
        width: page.availableWidth
        SectionHeader {
            title: i18n("Counting")
        }

        FormRow {
            label: i18n("Count time for:")
            labelOnTop: true

            PlasmaComponents3.ComboBox {
                id: countBox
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
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 20
                currentIndex: Math.max(0, modes.findIndex(m => m.key === Usage.normalizeCountMode(page.cfg_countMode)))
                onActivated: index => page.cfg_countMode = modes[index].key
            }

            PlasmaComponents3.Label {
                visible: page.cfg_countMode !== "focused"
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 28
                wrapMode: Text.WordWrap
                text: i18n("Each of these applications is credited with the whole time, so the times of the applications can add up to more than the day's total. The total counts the time in which at least one of them was in use.")
                color: Kirigami.Theme.neutralTextColor
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
        }

        FormRow {
            label: i18n("Check screen lock every (seconds):")

            PlasmaComponents3.SpinBox {
                id: lockCheckSpin
                from: 2
                to: 60
            }
        }

        SectionHeader {
            title: i18n("History")
        }

        FormRow {
            label: i18n("Keep history for (months):")

            PlasmaComponents3.SpinBox {
                id: retentionSpin
                from: 12
                to: 60
            }
        }
    }
}
