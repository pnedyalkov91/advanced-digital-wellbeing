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
import "../../js/usage.js" as Usage

// A task as an entry of a list: "Read article · 12m left · Due today". The time is what
// is left of the task's own length (the length itself when tasks are not marked done by
// time); a task without one shows only its date, when it has one. Use one instance.
QtObject {
    property DurationFormat duration: DurationFormat {}
    property DueFormat dueDate: DueFormat {}

    function time(task, autoDone) {
        if (!task || task.done || !(task.minutes > 0)) {
            return "";
        }
        if (autoDone && task.left > 0) {
            return i18n("%1 left", duration.text(Math.ceil(task.left / 60) * 60));
        }
        return i18n("%1-minute timer", task.minutes);
    }

    function text(task, today, autoDone) {
        return [task.title, time(task, autoDone), task.done ? "" : dueDate.text(task.due, today)].filter(part => part !== "").join(" · ");
    }
}
