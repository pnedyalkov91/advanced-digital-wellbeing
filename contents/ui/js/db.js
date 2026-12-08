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

.pragma library
.import "usage.js" as Usage

// SQL for the usage history (the database itself is opened by SqlBackend.qml).
//
// Nothing in here opens a database or touches Plasma: every function takes `tx`,
// the transaction object of QtQuick.LocalStorage (`tx.executeSql(sql, values)`
// returning { rows: { length, item(i) }, rowsAffected }), so the logic can be
// tested outside of Plasma with any SQLite that offers the same call.
//
// A day or a month is one row holding the record of usage.js as JSON, so the rest
// of the widget keeps working on the same objects as before. Only the days that
// changed are written, which is the point: the widget used to rewrite the whole
// recent history into the Plasma configuration every few seconds.
//
//   days   ( day   TEXT PRIMARY KEY, data TEXT )   "2026-12-08" -> day record
//   months ( month TEXT PRIMARY KEY, data TEXT )   "2026-11"    -> month record
//   kv     ( key   TEXT PRIMARY KEY, value TEXT )  schema, lastSeen, categories

var SCHEMA_VERSION = 1

// Most days one "computer was off" span can cover (see Usage.addOffTime)
var MAX_OFF_DAYS = 399

var STATEMENTS = [
    "CREATE TABLE IF NOT EXISTS days (day TEXT PRIMARY KEY, data TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS months (month TEXT PRIMARY KEY, data TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)"
]

function _has(obj, key) {
    return Object.prototype.hasOwnProperty.call(obj, key)
}

function _isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function _all(tx, sql, values) {
    var rs = tx.executeSql(sql, values || [])
    var out = []
    for (var i = 0; i < rs.rows.length; i++) {
        out.push(rs.rows.item(i))
    }
    return out
}

function _setKv(tx, key, value) {
    tx.executeSql("INSERT OR REPLACE INTO kv (key, value) VALUES (?, ?)", [key, String(value)])
}

function _getKv(tx, key) {
    var rows = _all(tx, "SELECT value FROM kv WHERE key = ?", [key])
    return rows.length > 0 ? rows[0].value : null
}

// Does this database have the tables of the widget? A database that was just
// created, or one that is not ours, has not.
function exists(tx) {
    return _all(tx, "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'kv'").length > 0
}

// Creates the tables when they are not there yet.
function create(tx) {
    for (var i = 0; i < STATEMENTS.length; i++) {
        tx.executeSql(STATEMENTS[i])
    }
    if (_getKv(tx, "schema") === null) {
        _setKv(tx, "schema", SCHEMA_VERSION)
    }
}

// The schema version of the database, 0 when it has none.
function schemaVersion(tx) {
    if (!exists(tx)) {
        return 0
    }
    var v = Number(_getKv(tx, "schema"))
    return isFinite(v) && v > 0 ? v : 0
}

// Parses what was stored; a row that is not an object is skipped (returns null).
function _parse(text) {
    try {
        var parsed = JSON.parse(text)
        return _isObject(parsed) ? parsed : null
    } catch (e) {
        return null
    }
}

// Everything that is stored: { days, months, categories, lastSeen, skipped }.
// `skipped` counts rows that could not be read (they are left out, not repaired).
function readAll(tx) {
    var out = { days: {}, months: {}, categories: {}, lastSeen: 0, skipped: 0 }
    var rows = _all(tx, "SELECT day, data FROM days")
    var i
    var rec
    for (i = 0; i < rows.length; i++) {
        rec = _parse(rows[i].data)
        if (rec !== null && rows[i].day !== "__proto__") {
            out.days[rows[i].day] = rec
        } else {
            out.skipped++
        }
    }
    rows = _all(tx, "SELECT month, data FROM months")
    for (i = 0; i < rows.length; i++) {
        rec = _parse(rows[i].data)
        if (rec !== null && rows[i].month !== "__proto__") {
            out.months[rows[i].month] = rec
        } else {
            out.skipped++
        }
    }
    var cats = _getKv(tx, "categories")
    if (cats !== null) {
        var parsed = _parse(cats)
        out.categories = parsed !== null ? parsed : {}
    }
    var seen = Number(_getKv(tx, "lastSeen"))
    out.lastSeen = isFinite(seen) && seen > 0 ? seen : 0
    return out
}

function _writeDay(tx, key, record) {
    tx.executeSql("INSERT OR REPLACE INTO days (day, data) VALUES (?, ?)", [key, JSON.stringify(record)])
}

// Writes what changed, in the transaction `tx`:
//   p.days        all day records of the widget (only the ones named below are written)
//   p.dirtyDays   keys of the days to write; a key that has no record any more
//                 is deleted from the database
//   p.allDays     true: write every day and delete the rows of days that are gone
//   p.months      the month records to store instead of the stored ones, or null
//                 to leave them
//   p.categories  { appKey: categoryId } to store, or null to leave it
//   p.lastSeen    ms since epoch of the last tick, or undefined to leave it
function save(tx, p) {
    var key
    if (p.allDays === true) {
        var stored = _all(tx, "SELECT day FROM days")
        for (var i = 0; i < stored.length; i++) {
            if (!_has(p.days, stored[i].day) || !p.days[stored[i].day]) {
                tx.executeSql("DELETE FROM days WHERE day = ?", [stored[i].day])
            }
        }
        for (key in p.days) {
            if (_has(p.days, key) && p.days[key]) {
                _writeDay(tx, key, p.days[key])
            }
        }
    } else {
        var dirty = p.dirtyDays || []
        for (var d = 0; d < dirty.length; d++) {
            if (_has(p.days, dirty[d]) && p.days[dirty[d]]) {
                _writeDay(tx, dirty[d], p.days[dirty[d]])
            } else {
                tx.executeSql("DELETE FROM days WHERE day = ?", [dirty[d]])
            }
        }
    }
    if (p.months !== null && p.months !== undefined) {
        tx.executeSql("DELETE FROM months")
        for (key in p.months) {
            if (_has(p.months, key) && p.months[key]) {
                tx.executeSql("INSERT OR REPLACE INTO months (month, data) VALUES (?, ?)", [key, JSON.stringify(p.months[key])])
            }
        }
    }
    if (p.categories !== null && p.categories !== undefined) {
        _setKv(tx, "categories", JSON.stringify(p.categories))
    }
    if (p.lastSeen !== undefined && p.lastSeen !== null) {
        _setKv(tx, "lastSeen", p.lastSeen)
    }
}

// Replaces the whole history: { days, months, categories } (imports, deleting).
function replaceAll(tx, history) {
    save(tx, {
        days: history.days || {},
        allDays: true,
        months: history.months || {},
        categories: history.categories || {}
    })
}

// How many days and months are stored, to check a copy.
function counts(tx) {
    return {
        days: Number(_all(tx, "SELECT COUNT(*) AS n FROM days")[0].n),
        months: Number(_all(tx, "SELECT COUNT(*) AS n FROM months")[0].n)
    }
}

// The day keys a span of "the computer was off" touches, from the day of
// `startMs` to the day of `endMs`; null when it is longer than MAX_OFF_DAYS (the
// span is clipped to its last days then, so write every day instead).
function daysOfSpan(startMs, endMs) {
    var key = Usage.dateKey(startMs)
    var last = Usage.dateKey(endMs)
    var out = []
    while (out.length <= MAX_OFF_DAYS) {
        out.push(key)
        if (key >= last) {
            return out
        }
        key = Usage.shiftDateKey(key, 1)
    }
    return null
}
