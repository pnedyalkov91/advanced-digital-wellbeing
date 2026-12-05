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
import "../../look"
import "../../js/usage.js" as Usage

// Text for schedules (see Usage.normalizeSchedule). Lives here, not in usage.js,
// because that file is a .pragma library and has no access to i18n.
QtObject {
    // Weekday names are English strings translated through i18n, not taken from
    // the system locale, so translators control them. 0 = Sunday.
    function dayName(day) {
        switch (day) {
        case 0:
            return i18nc("Day of the week", "Sunday");
        case 1:
            return i18nc("Day of the week", "Monday");
        case 2:
            return i18nc("Day of the week", "Tuesday");
        case 3:
            return i18nc("Day of the week", "Wednesday");
        case 4:
            return i18nc("Day of the week", "Thursday");
        case 5:
            return i18nc("Day of the week", "Friday");
        default:
            return i18nc("Day of the week", "Saturday");
        }
    }

    // Short form, for lists such as "Mon, Wed, Fri"
    function dayShortName(day) {
        switch (day) {
        case 0:
            return i18nc("Day of the week, short", "Sun");
        case 1:
            return i18nc("Day of the week, short", "Mon");
        case 2:
            return i18nc("Day of the week, short", "Tue");
        case 3:
            return i18nc("Day of the week, short", "Wed");
        case 4:
            return i18nc("Day of the week, short", "Thu");
        case 5:
            return i18nc("Day of the week, short", "Fri");
        default:
            return i18nc("Day of the week, short", "Sat");
        }
    }

    // Weekday numbers (0 = Sunday) in the order the locale starts its week
    function orderedDays() {
        var first = Qt.locale().firstDayOfWeek % 7;
        var out = [];
        for (var i = 0; i < 7; i++) {
            out.push((first + i) % 7);
        }
        return out;
    }

    // A whole hour as a time, written as the user chose (Appearance > Misc)
    function hourText(hour) {
        return Look.hourText(hour);
    }

    // The end time of a schedule as a clock time; 24:00 is shown as midnight
    function endText(schedule) {
        return hourText(schedule.toHour % 24);
    }

    function daysText(days) {
        var key = days.slice().sort(function (a, b) {
            return a - b;
        }).join(",");
        if (key === "0,1,2,3,4,5,6") {
            return i18n("Every day");
        }
        if (key === "1,2,3,4,5") {
            return i18n("Weekdays");
        }
        if (key === "0,6") {
            return i18n("Weekends");
        }
        return orderedDays().filter(function (d) {
            return days.indexOf(d) >= 0;
        }).map(dayShortName).join(", ");
    }

    // "Weekdays, 09:00–17:00"; no schedule means always
    function summary(schedule) {
        if (!schedule) {
            return i18n("Every day, all day");
        }
        var hours = schedule.fromHour === 0 && schedule.toHour === 24 ? i18n("all day") : hourText(schedule.fromHour) + "–" + hourText(schedule.toHour);
        return daysText(schedule.days) + ", " + hours;
    }

    // When an inactive schedule starts next: "Starts tomorrow at 09:00"
    function nextText(schedule, now) {
        var next = Usage.scheduleNext(schedule, now);
        if (next === null) {
            return "";
        }
        var tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
        var at = hourText(next.getHours());
        if (next.toDateString() === now.toDateString()) {
            return i18n("Starts today at %1", at);
        }
        if (next.toDateString() === tomorrow.toDateString()) {
            return i18n("Starts tomorrow at %1", at);
        }
        return i18n("Starts %1 at %2", dayName(next.getDay()), at);
    }
}
