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

// SQL for the Focus tab (the database itself is opened by FocusBackend.qml).
//
// Like db.js, nothing in here opens a database or touches Plasma: every function
// takes `tx`, the transaction object of QtQuick.LocalStorage (`tx.executeSql(sql,
// values)` returning { rows: { length, item(i) }, rowsAffected }), so it can be tested
// outside of Plasma with any SQLite that offers the same call.
//
// The Focus data is a database of its own ("advanced-digital-wellbeing-focus"), apart
// from the usage history: the usage history database refuses to be opened by code that
// does not know its schema, and what is typed into a focus timer or a task is more
// personal than the time in an application, so it can be exported, kept and deleted on
// its own.
//
//   sessions ( id, day, started, ended, planned, secs, completed, apps )
//       one row per focus session that was finished or stopped after a minute.
//       day "2026-12-21", started / ended in ms since epoch, planned (the length it
//       was set to) and secs (the time really run) in seconds, completed 1 (ran to
//       its end) or 0 (stopped), apps a JSON list
//       [{ key, name, secs }] of the most used applications (application ids only;
//       window titles are never read)
//   kv       ( key, value )
//       schema   the schema version
//       state    the timer, as JSON (see focus.js), changed only through commit()
//       tick     when the timer last ran, ms (heartbeat: tells how long the computer was off)
//       apps     the applications of the focus session that is running, so a restart of
//                the shell does not lose them

var SCHEMA_VERSION = 1

var STATEMENTS = [
    "CREATE TABLE IF NOT EXISTS sessions (" +
        "id INTEGER PRIMARY KEY AUTOINCREMENT, " +
        "day TEXT NOT NULL, " +
        "started INTEGER NOT NULL UNIQUE, " +
        "ended INTEGER NOT NULL, " +
        "planned INTEGER NOT NULL, " +
        "secs INTEGER NOT NULL, " +
        "completed INTEGER NOT NULL, " +
        "apps TEXT NOT NULL DEFAULT '[]')",
    "CREATE INDEX IF NOT EXISTS sessions_day ON sessions (day)",
    "CREATE TABLE IF NOT EXISTS kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)"
]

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

function _json(text) {
    try {
        var value = JSON.parse(text)
        return value !== null && typeof value === "object" && !Array.isArray(value) ? value : null
    } catch (e) {
        return null
    }
}

function _number(value) {
    var n = Number(value)
    return isFinite(n) && n > 0 ? n : 0
}

// Does this database have the tables of the Focus tab?
function exists(tx) {
    return _all(tx, "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sessions'").length > 0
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

// The timer as stored (an object, see focus.js normalizeState), or null
function readState(tx) {
    var text = _getKv(tx, "state")
    return text === null ? null : _json(text)
}

function readTick(tx) {
    return _number(_getKv(tx, "tick"))
}

function writeTick(tx, ms) {
    _setKv(tx, "tick", Math.floor(ms))
}

// { id, apps } of the running focus session, or null
function readApps(tx) {
    var text = _getKv(tx, "apps")
    return text === null ? null : _json(text)
}

function writeApps(tx, value) {
    _setKv(tx, "apps", JSON.stringify(value))
}

// Saves a focus session: { day, started, ended, planned, secs, completed, apps }
// (apps is a list). A session with the same start is already there: it is left alone.
function addSession(tx, s) {
    tx.executeSql("INSERT OR IGNORE INTO sessions (day, started, ended, planned, secs, completed, apps) VALUES (?, ?, ?, ?, ?, ?, ?)", [
        String(s.day),
        Math.floor(s.started),
        Math.floor(s.ended),
        Math.round(s.planned / 1000),
        Math.max(0, Math.round(s.secs)),
        s.completed ? 1 : 0,
        JSON.stringify(Array.isArray(s.apps) ? s.apps : [])
    ])
}

// Changes the timer, and records the session that ended with the change, in one
// transaction, but only if the stored timer is still the one the change was made
// from (`expectedRev` is its rev). With two widgets (a panel each) both see a phase
// end; the first one's change is stored and the second one gets false, so the session
// is recorded and the notification sent once. A database with no timer yet is rev 0.
// `tickMs` (ms since epoch, 0 for none) is stored as the time the timer last ran, in the
// same transaction: a timer that starts must not find an old time from the last session
// there when the shell restarts, or all the time between would be taken for a gap.
function commit(tx, expectedRev, state, session, tickMs) {
    var stored = readState(tx)
    var storedRev = stored !== null && isFinite(Number(stored.rev)) ? Number(stored.rev) : 0
    if (storedRev !== expectedRev) {
        return false
    }
    _setKv(tx, "state", JSON.stringify(state))
    if (session) {
        addSession(tx, session)
    }
    if (tickMs > 0) {
        writeTick(tx, tickMs)
    }
    return true
}

// { count, completed, secs } of the sessions from day `first` to day `last` (day keys)
function stats(tx, first, last) {
    var rows = _all(tx, "SELECT COUNT(*) AS n, COALESCE(SUM(completed), 0) AS c, COALESCE(SUM(secs), 0) AS s FROM sessions WHERE day >= ? AND day <= ?", [first, last])
    var row = rows.length > 0 ? rows[0] : { n: 0, c: 0, s: 0 }
    return { count: Number(row.n) || 0, completed: Number(row.c) || 0, secs: Number(row.s) || 0 }
}

// The stored applications of every session of the period, each one the text of a
// list (focus.js parseApps reads it)
function appLists(tx, first, last) {
    return _all(tx, "SELECT apps FROM sessions WHERE day >= ? AND day <= ? AND apps <> '[]'", [first, last]).map(function (row) {
        return row.apps
    })
}

// The latest sessions, newest first: [{ started, ended, secs, completed }]
function recent(tx, limit) {
    return _all(tx, "SELECT started, ended, secs, completed FROM sessions ORDER BY started DESC LIMIT ?", [Math.max(1, Math.floor(limit))]).map(function (row) {
        return { started: Number(row.started), ended: Number(row.ended), secs: Number(row.secs), completed: Number(row.completed) === 1 }
    })
}

// Deletes the sessions before day `cutoff` (the retention of the General settings);
// returns how many
function pruneBefore(tx, cutoff) {
    return tx.executeSql("DELETE FROM sessions WHERE day < ?", [cutoff]).rowsAffected
}

// Deletes every session (the timer itself is kept)
function deleteSessions(tx) {
    tx.executeSql("DELETE FROM sessions")
}

function counts(tx) {
    return { sessions: Number(_all(tx, "SELECT COUNT(*) AS n FROM sessions")[0].n) }
}
