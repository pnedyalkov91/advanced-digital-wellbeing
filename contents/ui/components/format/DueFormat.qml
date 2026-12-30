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

import QtQml
import "../../look"
import "../../js/usage.js" as Usage

// Writes the due date of a task ("YYYY-MM-DD") as it stands today: "Due today",
// "Due tomorrow", "Overdue · 24 Dec" or "Due 3 Jan"; "" for none. Use one instance and
// call text(due, today).
QtObject {
    function date(due, today) {
        return Look.formatDate(Usage.parseDateKey(due), due.slice(0, 4) === today.slice(0, 4) ? "short" : "shortYear");
    }

    function overdue(due, today) {
        return due !== "" && today !== "" && due < today;
    }

    function text(due, today) {
        if (!due) {
            return "";
        }
        if (today !== "") {
            if (due === today) {
                return i18n("Due today");
            }
            if (due === Usage.shiftDateKey(today, 1)) {
                return i18n("Due tomorrow");
            }
        }
        return overdue(due, today) ? i18n("Overdue · %1", date(due, today)) : i18n("Due %1", date(due, today));
    }
}
