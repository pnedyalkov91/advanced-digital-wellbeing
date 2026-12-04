import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid
import "../js/usage.js" as Usage

KCM.SimpleKCM {
    id: page

    property string cfg_countMode: "focused"
    // Months of history to keep; 0 = for ever
    property int cfg_retentionMonths: 120
    property alias cfg_lockCheckSeconds: lockCheckSpin.value

    property string cfg_countModeDefault: "focused"
    property int cfg_retentionMonthsDefault: 120
    property int cfg_lockCheckSecondsDefault: 10

    // The periods to choose from, in months (0 = for ever, listed last). A value that
    // is none of them (an older version allowed any number of months) stays in the list.
    readonly property var retentionPresets: [12, 24, 36, 60, 120, 240]
    property int customRetention: -1
    onCfg_retentionMonthsChanged: {
        if (cfg_retentionMonths > 0 && retentionPresets.indexOf(cfg_retentionMonths) < 0) {
            customRetention = cfg_retentionMonths;
        }
        // Picking an entry replaces the binding of the box, so it is set here; this
        // also follows a value that was imported
        retentionBox.currentIndex = Math.max(0, retentionChoices.findIndex(c => c.months === cfg_retentionMonths));
    }
    onCfg_countModeChanged: countBox.currentIndex = Math.max(0, countBox.modes.findIndex(m => m.key === Usage.normalizeCountMode(cfg_countMode)))

    function retentionText(months) {
        if (months === 0) {
            return i18n("Forever");
        }
        return months % 12 === 0 ? i18np("%1 year", "%1 years", months / 12) : i18np("%1 month", "%1 months", months);
    }

    readonly property var retentionChoices: {
        var list = retentionPresets.slice();
        if (customRetention > 0 && list.indexOf(customRetention) < 0) {
            list.push(customRetention);
            list.sort(function (a, b) {
                return a - b;
            });
        }
        list.push(0);
        return list.map(function (months) {
            return {
                months: months,
                text: retentionText(months)
            };
        });
    }

    // Less than five years cuts off the yearly overview, so it gets a warning
    readonly property bool shortRetention: cfg_retentionMonths > 0 && cfg_retentionMonths < 60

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
            label: i18n("Keep history for:")

            PlasmaComponents3.ComboBox {
                id: retentionBox
                model: page.retentionChoices
                textRole: "text"
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 12
                currentIndex: Math.max(0, page.retentionChoices.findIndex(c => c.months === page.cfg_retentionMonths))
                onActivated: index => page.cfg_retentionMonths = page.retentionChoices[index].months
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: page.shortRetention ? Kirigami.MessageType.Warning : Kirigami.MessageType.Information
            text: {
                if (page.shortRetention) {
                    return i18n("Usage older than %1 is deleted for good, and the yearly reports can no longer go back further. Choose 5 years or more to keep a long history, or use Export below to keep a copy first.", page.retentionText(page.cfg_retentionMonths));
                }
                if (page.cfg_retentionMonths === 0) {
                    return i18n("History is kept for ever: day by day for the last year, and as monthly totals before that. Monthly totals take very little space, so even a very long history stays small.");
                }
                return i18n("History is kept for %1: day by day for the last year, and as monthly totals before that. Monthly totals take very little space, so a long history stays small. Anything older than %1 is deleted for good; use Export below to keep a copy.", page.retentionText(page.cfg_retentionMonths));
            }
        }

        SectionHeader {
            title: i18n("Backup")
        }

        BackupSection {
            // The settings of this page were replaced by the import: show the new values
            onSettingsImported: {
                page.cfg_countMode = Plasmoid.configuration.countMode;
                page.cfg_retentionMonths = Plasmoid.configuration.retentionMonths;
                lockCheckSpin.value = Plasmoid.configuration.lockCheckSeconds;
            }
        }
    }
}
