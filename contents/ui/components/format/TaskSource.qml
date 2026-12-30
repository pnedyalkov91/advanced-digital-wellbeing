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

// Where an imported task comes from, in words; "" for a task of the person's own
QtObject {
    function text(task) {
        if (!task || task.imported !== true) {
            return "";
        }
        if (task.gone === true) {
            return i18n("Deleted in KDE PIM (Akonadi)");
        }
        if (task.source === "akonadi") {
            return i18n("Imported from KDE PIM (Akonadi)");
        }
        return task.source === "file" ? i18n("Imported from a calendar file") : i18n("Imported from your calendar");
    }
}
