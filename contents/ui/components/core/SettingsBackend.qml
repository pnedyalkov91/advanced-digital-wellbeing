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
import QtQuick.LocalStorage

// The copy of the settings, in a small database of its own (QtQuick.LocalStorage): one
// text. Plasma forgets the settings of a widget that is removed; this file stays. It is
// loaded through a Loader, as the other databases are (see FocusBackend.qml).
Item {
    visible: false

    readonly property string name: "advanced-digital-wellbeing-settings"

    function _open() {
        var db = LocalStorage.openDatabaseSync(name, "", "Advanced Digital Wellbeing settings", 1024 * 1024)
        db.transaction(function (tx) {
            tx.executeSql("CREATE TABLE IF NOT EXISTS kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
        })
        return db
    }

    // The stored text, "" when there is none, null when the database cannot be read
    function read() {
        try {
            var out = ""
            _open().readTransaction(function (tx) {
                var rows = tx.executeSql("SELECT value FROM kv WHERE key = 'settings'").rows
                out = rows.length > 0 ? rows.item(0).value : ""
            })
            return out
        } catch (e) {
            console.warn("DigitalWellbeing: could not read the saved settings:", e)
            return null
        }
    }

    function write(text) {
        try {
            _open().transaction(function (tx) {
                tx.executeSql("INSERT OR REPLACE INTO kv (key, value) VALUES ('settings', ?)", [text])
            })
            return true
        } catch (e) {
            console.warn("DigitalWellbeing: could not save the settings:", e)
            return false
        }
    }
}
