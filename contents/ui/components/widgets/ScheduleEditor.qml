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
import "../format"
import "../../js/usage.js" as Usage

// Edits a schedule: the days of the week a timer or goal runs on, and the time of
// day it starts and ends at. A scheduled timer has no amount of time of its own:
// the end time is what is shown and notified. Used by the widget and by the
// settings page, so they look and work alike.
//
// Days are checkboxes (English names, translatable) with a drop-down of common
// choices (Weekdays, Weekends, Every day) that sets them in one go.
//
//   load(schedule)  fills the editor from a schedule (null = no schedule)
//   schedule        the result: a schedule, or null when "Only on a schedule" is off
//   scheduled       whether "Only on a schedule" is checked (the owner then hides
//                   its own amount of time)
//   valid           false while the schedule is not usable (no day, the end
//                   is not after the start, or it covers every hour of every day);
//                   the owner should not save then
ColumnLayout {
    id: editor

    property bool scheduled: false
    property var days: [1, 2, 3, 4, 5]
    property int fromHour: 9
    property int toHour: 17

    // Every hour of every day has no end time, so it is not a schedule
    readonly property bool coversAll: days.length === 7 && fromHour === 0 && toHour === 24

    readonly property bool valid: !scheduled || (days.length > 0 && toHour > fromHour && !coversAll)
    readonly property var schedule: scheduled && valid ? Usage.normalizeSchedule({
        days: days,
        fromHour: fromHour,
        toHour: toHour
    }) : null

    spacing: Kirigami.Units.smallSpacing

    ScheduleFormat {
        id: fmt
    }

    function load(value) {
        var s = Usage.normalizeSchedule(value);
        scheduled = s !== null;
        if (s !== null) {
            days = s.days;
            fromHour = s.fromHour;
            toHour = s.toHour;
        } else {
            days = [1, 2, 3, 4, 5];
            fromHour = 9;
            toHour = 17;
        }
    }

    // Which drop-down entry matches the checked days: 0 = custom
    readonly property int presetIndex: sameDays(days, [1, 2, 3, 4, 5]) ? 1 : sameDays(days, [0, 6]) ? 2 : sameDays(days, [0, 1, 2, 3, 4, 5, 6]) ? 3 : 0
    readonly property var presetDays: [null, [1, 2, 3, 4, 5], [0, 6], [0, 1, 2, 3, 4, 5, 6]]

    function sameDays(a, b) {
        return a.length === b.length && a.every(d => b.indexOf(d) >= 0);
    }

    function toggleDay(day) {
        var next = days.slice();
        var at = next.indexOf(day);
        if (at >= 0) {
            next.splice(at, 1);
        } else {
            next.push(day);
        }
        days = next;
    }

    PlasmaComponents3.Switch {
        text: i18n("Only on a schedule")
        checked: editor.scheduled
        onToggled: editor.scheduled = checked
    }

    ColumnLayout {
        visible: editor.scheduled
        spacing: Kirigami.Units.smallSpacing
        Layout.fillWidth: true

        // Common choices
        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: i18n("Days:")
            }

            PlasmaComponents3.ComboBox {
                id: presetBox
                model: [i18nc("Custom choice of days", "Custom"), i18n("Weekdays"), i18n("Weekends"), i18n("Every day")]
                currentIndex: editor.presetIndex
                onActivated: index => {
                    if (index > 0) {
                        editor.days = editor.presetDays[index].slice();
                    }
                    // Show what the checkboxes say, not what was last picked
                    currentIndex = Qt.binding(() => editor.presetIndex);
                }
            }
        }

        // One checkbox per day, in the order the locale starts its week
        GridLayout {
            columns: 4
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true

            Repeater {
                model: fmt.orderedDays()

                delegate: PlasmaComponents3.CheckBox {
                    required property int modelData

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: fmt.dayName(modelData)
                    checked: editor.days.indexOf(modelData) >= 0
                    onToggled: editor.toggleDay(modelData)
                }
            }
        }

        // Hours the timer is active on those days
        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: i18n("Starts at")
            }

            PlasmaComponents3.SpinBox {
                from: 0
                to: 23
                editable: false
                value: editor.fromHour
                textFromValue: function (value) {
                    return fmt.hourText(value);
                }
                onValueModified: editor.fromHour = value
            }

            PlasmaComponents3.Label {
                text: i18n("Ends at")
            }

            PlasmaComponents3.SpinBox {
                from: 1
                to: 24
                editable: false
                value: editor.toHour
                textFromValue: function (value) {
                    return fmt.hourText(value);
                }
                onValueModified: editor.toHour = value
            }
        }

        PlasmaComponents3.Label {
            visible: editor.days.length === 0
            text: i18n("Pick at least one day.")
            color: Kirigami.Theme.negativeTextColor
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }

        PlasmaComponents3.Label {
            visible: editor.toHour <= editor.fromHour
            text: i18n("The end time must be after the start time.")
            color: Kirigami.Theme.negativeTextColor
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }

        PlasmaComponents3.Label {
            visible: editor.coversAll
            text: i18n("This covers every hour of every day, so there is no end time. Pick fewer days or hours.")
            wrapMode: Text.WordWrap
            color: Kirigami.Theme.negativeTextColor
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            Layout.fillWidth: true
        }

        PlasmaComponents3.Label {
            text: i18n("You get a notification shortly before the end time and when it arrives.")
            wrapMode: Text.WordWrap
            opacity: 0.75
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            Layout.fillWidth: true
        }
    }
}
