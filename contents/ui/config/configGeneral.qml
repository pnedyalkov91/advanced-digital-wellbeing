/*
 * Copyright 2026 Petar Nedyalkov
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public License as
 * published by the Free Software Foundation; either version 3 of
 * the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid
import "../components/widgets"
import "backup"
import "controls"
import "../js/looks.js" as Looks
import "../js/usage.js" as Usage

KCM.SimpleKCM {
    id: page

    property string cfg_countMode: "focused"
    // Months of history to keep; 0 = for ever
    property int cfg_retentionMonths: 120
    property alias cfg_lockCheckSeconds: lockCheckSpin.value
    // What is recorded, and the applications that are left out
    property bool cfg_monitorScreenTime: true
    property bool cfg_monitorApps: true
    property bool cfg_monitorCategories: true
    property string cfg_excludedApps: ""

    property string cfg_countModeDefault: "focused"
    property int cfg_retentionMonthsDefault: 120
    property int cfg_lockCheckSecondsDefault: 10
    property bool cfg_monitorScreenTimeDefault: true
    property bool cfg_monitorAppsDefault: true
    property bool cfg_monitorCategoriesDefault: true
    property string cfg_excludedAppsDefault: ""

    // The applications left out: [{ key, name }]
    readonly property var excluded: Looks.parseExcluded(cfg_excludedApps)
    // Applications seen so far (the widget writes them for this dialog), for the picker
    readonly property var knownApps: {
        try {
            var list = JSON.parse(Plasmoid.configuration.knownApps);
            return Array.isArray(list) ? list : [];
        } catch (e) {
            return [];
        }
    }
    readonly property bool anythingOff: !cfg_monitorScreenTime || !cfg_monitorApps || !cfg_monitorCategories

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
            title: i18n("Monitoring")
        }

        FormRow {
            label: i18n("Screen time:")

            LabeledSwitch {
                text: checked ? i18n("Record the day's total and when the screen is on, locked or off") : i18n("Not recorded")
                checked: page.cfg_monitorScreenTime
                onToggled: page.cfg_monitorScreenTime = checked
            }
        }

        FormRow {
            label: i18n("Applications:")

            LabeledSwitch {
                text: checked ? i18n("Record the time of each application") : i18n("Not recorded")
                checked: page.cfg_monitorApps
                onToggled: page.cfg_monitorApps = checked
            }
        }

        FormRow {
            label: i18n("Categories:")
            labelOnTop: true

            LabeledSwitch {
                enabled: page.cfg_monitorApps
                text: checked && page.cfg_monitorApps ? i18n("Work out the category of each application") : i18n("Not used")
                checked: page.cfg_monitorCategories
                onToggled: page.cfg_monitorCategories = checked
            }

            PlasmaComponents3.Label {
                visible: !page.cfg_monitorApps
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 28
                wrapMode: Text.WordWrap
                text: i18n("Categories are worked out from the time of the applications, so they need Applications to be turned on.")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: page.anythingOff
            type: Kirigami.MessageType.Warning
            text: i18n("What is turned off is no longer recorded, and its sections are left out of the Dashboard, the Reports and the tooltip. Timers need Applications, and the screen goal and the calendar need Screen time. What was recorded before is kept, and shows again when you turn it back on.")
        }

        SectionHeader {
            title: i18n("Excluded applications")
        }

        FormRow {
            label: i18n("Not monitored:")
            labelOnTop: true

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 28
                wrapMode: Text.WordWrap
                text: i18n("The time spent in these applications is not recorded at all: it counts neither for the application nor for the day's total. Time recorded before is kept.")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
            }

            PlasmaComponents3.Label {
                visible: page.excluded.length === 0
                text: i18n("No application is left out.")
            }

            Repeater {
                model: page.excluded

                delegate: RowLayout {
                    id: excludedRow

                    required property var modelData

                    spacing: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 28

                    Kirigami.Icon {
                        source: excludedPicker.iconFor(excludedRow.modelData.key)
                        fallback: "application-x-executable"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    }

                    PlasmaComponents3.Label {
                        text: excludedRow.modelData.name
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    PlasmaComponents3.Label {
                        visible: excludedRow.modelData.name !== excludedRow.modelData.key
                        text: excludedRow.modelData.key
                        opacity: 0.6
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                    }

                    PlasmaComponents3.ToolButton {
                        icon.name: "list-remove"
                        onClicked: page.cfg_excludedApps = Looks.removeExcluded(page.cfg_excludedApps, excludedRow.modelData.key)
                        PlasmaComponents3.ToolTip.text: i18n("Include this application again")
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }
            }

            RowLayout {
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Button {
                    icon.name: excludedPicker.visible ? "dialog-close" : "list-add"
                    text: excludedPicker.visible ? i18n("Close the list") : i18n("Exclude an application…")
                    onClicked: {
                        excludedPicker.visible = !excludedPicker.visible;
                        if (excludedPicker.visible) {
                            excludedPicker.open();
                        }
                    }
                }

                PlasmaComponents3.Button {
                    visible: page.excluded.length > 0
                    icon.name: "edit-clear-all"
                    text: i18n("Include all again")
                    onClicked: page.cfg_excludedApps = ""
                }
            }

            AppPicker {
                id: excludedPicker

                visible: false
                recent: page.knownApps
                selectedKey: ""
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 28
                onPicked: app => {
                    page.cfg_excludedApps = Looks.addExcluded(page.cfg_excludedApps, app);
                    excludedPicker.visible = false;
                }
            }
        }

        FormRow {
            label: i18n("Always left out:")
            labelOnTop: true

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 28
                wrapMode: Text.WordWrap
                text: i18n("These are windows of the desktop itself and not applications you use: the Plasma shell, the launcher (KRunner), the lock screen and the logout screen. They are never counted, and this list cannot be changed.")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
            }

            Flow {
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 28

                Repeater {
                    model: Usage.IGNORED_APPS

                    delegate: Rectangle {
                        id: ignoredChip

                        required property string modelData

                        implicitWidth: chipLabel.implicitWidth + Kirigami.Units.largeSpacing * 2
                        implicitHeight: chipLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
                        radius: height / 2
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)

                        PlasmaComponents3.Label {
                            id: chipLabel
                            anchors.centerIn: parent
                            text: ignoredChip.modelData
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                        }
                    }
                }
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

        // Without the Qt module the history stays in the settings file, as it did before
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: Plasmoid.configuration.storageMode === "config"
            type: Kirigami.MessageType.Warning
            text: i18n("The history is kept in the settings file of the widget, because the Qt module QtQuick.LocalStorage is not installed. Install it to keep the history in a database instead (see the README).")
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
                page.cfg_monitorScreenTime = Plasmoid.configuration.monitorScreenTime;
                page.cfg_monitorApps = Plasmoid.configuration.monitorApps;
                page.cfg_monitorCategories = Plasmoid.configuration.monitorCategories;
                page.cfg_excludedApps = Plasmoid.configuration.excludedApps;
            }
        }
    }
}
