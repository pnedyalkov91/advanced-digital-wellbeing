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

// Why the tasks of KDE PIM could not be read, in words (the codes of akonadi.js)
QtObject {
    function text(code) {
        if (code === "noakonadi") {
            return i18n("No KDE PIM (Akonadi) data was found on this computer. Add your tasks or your account in KOrganizer, Kontact or Zanshin first.");
        }
        if (code === "notrunning") {
            return i18n("KDE PIM (Akonadi) is not running, so its tasks cannot be read now. Open Kontact, KOrganizer or Zanshin and try again.");
        }
        if (code === "noclient") {
            return i18n("The program that reads Akonadi's database (mariadb, mysql or psql) was not found.");
        }
        if (code === "nosqlite") {
            return i18n("Reading KDE PIM needs the “sqlite3” command, which was not found. Install it with your package manager (the package is usually called sqlite3 or sqlite).");
        }
        return i18n("Akonadi's database could not be read.");
    }
}
