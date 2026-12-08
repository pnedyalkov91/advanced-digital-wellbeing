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
import "../../js/db.js" as Db

// The usage history in an SQLite database (QtQuick.LocalStorage), used by the
// store and by the Backup page of the settings.
//
// It is always loaded through a Loader: where the Qt module QtQuick.LocalStorage
// is not installed, the Loader fails and the store keeps the history in the Plasma
// configuration as before (see UsageStore). Nothing else imports the module.
//
// The database is a file of plasmashell's own QML offline storage, shared by every
// QML engine of the process, so the widget and its settings dialog open the same
// one. Calls are synchronous; each of them is one short transaction.
Item {
    id: backend
    visible: false

    readonly property string name: "advanced-digital-wellbeing"
    readonly property bool ready: _db !== null

    property var _db: null

    // Opens the database. `create`: make the tables when they are not there (the
    // store does; the settings dialog only looks, so that opening a database that
    // is not the store's never creates tables in it).
    // Returns true when the database is open and has the tables of this widget.
    function open(create) {
        if (_db !== null) {
            return true
        }
        try {
            var handle = LocalStorage.openDatabaseSync(name, "", "Advanced Digital Wellbeing usage history", 50 * 1024 * 1024)
            if (create === true) {
                handle.transaction(function (tx) {
                    Db.create(tx)
                })
            }
            var version = 0
            handle.readTransaction(function (tx) {
                version = Db.schemaVersion(tx)
            })
            if (version === 0) {
                return false
            }
            if (version > Db.SCHEMA_VERSION) {
                // Written by a newer widget; reading it as this one could lose data
                console.warn("DigitalWellbeing: the history database is from a newer version of the widget")
                return false
            }
            _db = handle
            return true
        } catch (e) {
            console.warn("DigitalWellbeing: could not open the history database:", e)
            return false
        }
    }

    // { days, months, categories, lastSeen }, or null when it could not be read.
    function readAll() {
        if (_db === null) {
            return null
        }
        try {
            var out = null
            _db.readTransaction(function (tx) {
                out = Db.readAll(tx)
            })
            if (out !== null && out.skipped > 0) {
                console.warn("DigitalWellbeing: " + out.skipped + " unreadable rows of the history database were left out")
            }
            return out
        } catch (e) {
            console.warn("DigitalWellbeing: could not read the history:", e)
            return null
        }
    }

    // Writes what changed (see Db.save). True when it was written; a failed
    // transaction is rolled back, so nothing is half written.
    function save(changes) {
        return _write(function (tx) {
            Db.save(tx, changes)
        })
    }

    // Replaces the whole history: { days, months, categories }.
    function replaceAll(history) {
        return _write(function (tx) {
            Db.replaceAll(tx, history)
        })
    }

    // { days, months } stored, or null.
    function counts() {
        if (_db === null) {
            return null
        }
        try {
            var out = null
            _db.readTransaction(function (tx) {
                out = Db.counts(tx)
            })
            return out
        } catch (e) {
            return null
        }
    }

    function _write(work) {
        if (_db === null) {
            return false
        }
        // `done` is only set when the work ran to its end: whether an error in the
        // transaction is thrown to the caller or only rolls it back, a write that did
        // not finish is never reported as saved
        var done = false
        try {
            _db.transaction(function (tx) {
                work(tx)
                done = true
            })
        } catch (e) {
            console.warn("DigitalWellbeing: could not write the history:", e)
            return false
        }
        return done
    }
}
