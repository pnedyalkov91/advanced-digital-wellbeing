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
import "../controls"
import "../../js/looks.js" as Looks

// Appearance > Misc: how dates, times and lengths of time are written, and the order
// of the sections of the popup.
ConfigGrid {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    // Examples, written with the settings of each choice
    readonly property date today: new Date()
    readonly property bool localeUses12Hours: Looks.localeUses12Hours(Qt.locale().timeFormat(Locale.ShortFormat))

    function dateExample(style, kind) {
        var format = Looks.dateFormat(style, kind);
        return format === null ? Qt.formatDate(today, Locale.LongFormat) : Qt.formatDate(today, format);
    }

    function timeExample(style) {
        var use12 = style === "12h" || (style === "system" && localeUses12Hours);
        return Looks.hourText(15, use12, Qt.locale().amText, Qt.locale().pmText);
    }

    function durationExample(style) {
        if (style === "clock") {
            return Looks.clockDuration(7509);
        }
        if (style === "short") {
            return Looks.shortDuration(7500, i18nc("Hours, abbreviated, as in 2h 5m", "h"), i18nc("Minutes, abbreviated, as in 2h 5m", "m"), i18nc("Seconds, abbreviated, as in 42s", "s"));
        }
        return i18np("%1 hour", "%1 hours", 2) + " " + i18np("%1 minute", "%1 minutes", 5);
    }

    SectionHeader {
        title: i18n("Dates and times")
    }

    FormRow {
        label: i18n("Dates:")

        PlasmaComponents3.ComboBox {
            id: dateBox
            readonly property var styles: [
                { key: "system", name: i18n("System default") },
                { key: "dmy", name: i18n("Day first") },
                { key: "mdy", name: i18n("Month first") },
                { key: "iso", name: i18n("Year first") },
                { key: "dotted", name: i18n("With dots") }
            ]
            model: styles.map(st => st.name + "  ·  " + tab.dateExample(st.key, "shortYear"))
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            // Picking an entry replaces a binding of the index, so it is set here:
            // also for a value that was reset to its default
            function sync() {
                currentIndex = Math.max(0, styles.findIndex(st => st.key === Looks.normalizeDateStyle(tab.configRoot.cfg_dateFormat)));
            }
            Component.onCompleted: sync()
            Connections {
                target: tab.configRoot
                function onCfg_dateFormatChanged() {
                    dateBox.sync();
                }
            }
            onActivated: index => tab.configRoot.cfg_dateFormat = styles[index].key
        }
    }

    FormRow {
        label: i18n("Times:")

        PlasmaComponents3.ComboBox {
            id: timeBox
            readonly property var styles: [
                { key: "system", name: i18n("System default") },
                { key: "24h", name: i18n("24-hour") },
                { key: "12h", name: i18n("12-hour") }
            ]
            model: styles.map(st => st.name + "  ·  " + tab.timeExample(st.key))
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            // Picking an entry replaces a binding of the index, so it is set here:
            // also for a value that was reset to its default
            function sync() {
                currentIndex = Math.max(0, styles.findIndex(st => st.key === Looks.normalizeTimeStyle(tab.configRoot.cfg_timeFormat)));
            }
            Component.onCompleted: sync()
            Connections {
                target: tab.configRoot
                function onCfg_timeFormatChanged() {
                    timeBox.sync();
                }
            }
            onActivated: index => tab.configRoot.cfg_timeFormat = styles[index].key
        }
    }

    FormRow {
        label: i18n("Lengths of time:")
        labelOnTop: true

        PlasmaComponents3.ComboBox {
            id: durationBox
            readonly property var styles: [
                { key: "words", name: i18n("In words") },
                { key: "short", name: i18n("Short") },
                { key: "clock", name: i18n("As a clock") }
            ]
            model: styles.map(st => st.name + "  ·  " + tab.durationExample(st.key))
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            // Picking an entry replaces a binding of the index, so it is set here:
            // also for a value that was reset to its default
            function sync() {
                currentIndex = Math.max(0, styles.findIndex(st => st.key === Looks.normalizeDurationStyle(tab.configRoot.cfg_durationFormat)));
            }
            Component.onCompleted: sync()
            Connections {
                target: tab.configRoot
                function onCfg_durationFormatChanged() {
                    durationBox.sync();
                }
            }
            onActivated: index => tab.configRoot.cfg_durationFormat = styles[index].key
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("Used for the screen time and the times of the applications everywhere in the widget. The panel has its own choice for the text it shows (Appearance > Panel).")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    SectionHeader {
        title: i18n("Sections")
    }

    FormRow {
        label: i18n("Dashboard:")

        PlasmaComponents3.Button {
            text: i18n("Reset the sections to the default")
            icon.name: "edit-undo"
            enabled: tab.configRoot.cfg_dashboardLayout !== ""
            onClicked: tab.configRoot.cfg_dashboardLayout = ""
        }
    }

    FormRow {
        label: i18n("Reports:")

        PlasmaComponents3.Button {
            text: i18n("Reset the sections to the default")
            icon.name: "edit-undo"
            enabled: tab.configRoot.cfg_reportsLayout !== ""
            onClicked: tab.configRoot.cfg_reportsLayout = ""
        }
    }
}
