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
//   sessions ( id, day, started, ended, planned, secs, completed, apps, task_id )
//       one row per focus session that was finished or stopped after a minute.
//       day "2026-12-21", started / ended in ms since epoch, planned (the length it
//       was set to) and secs (the time really run) in seconds, completed 1 (ran to
//       its end) or 0 (stopped), apps a JSON list
//       [{ key, name, secs }] of the most used applications (application ids only;
//       window titles are never read). task_id (schema 2) the task the session was for,
//       NULL for none; only the number is kept with the session, never the title.
//   tasks    ( id, title, done, created, finished )                        (schema 2)
//       the person's own to-do list of the Focus tab: the title they typed, whether it is
//       done, and when it was made and finished (ms since epoch, 0 = not finished).
//       Kept in this database only; not exported with the settings.
//   tasks also has, from schema 4, ext_uid and ext_title: for a task that was imported from
//       a calendar file (see ical.js) the UID of the to-do in that file and the title it had
//       there, NULL for a task of the person's own.
//   ext_skipped ( uid )                                                       (schema 4)
//       the UIDs of imported tasks that the person deleted, so that an import does not bring
//       them back. At most MAX_SKIPPED.
//   tasks also has, from schema 5, due and ext_due: the optional due date (YYYY-MM-DD, a
//       day without a time) and the one that the calendar file last gave.
//   sounds   ( id, title, source, online, added )                           (schema 3)
//       the playlist of the Sounds sub-tab: a name, the file (file:// address) or the
//       internet address the person added, whether it is an internet address, and when.
//       Nothing is added by the widget itself. Kept in this database only; not exported.
//   breaks   ( id, day, started, ended, planned, secs, completed, kind )
//       one row per break that ran for a minute or more, for the statistics. kind "short",
//       "long" or "flow" (earned by a Flowmodoro session); the other columns are as for
//       sessions. The table was added without a new schema version: an older widget
//       does not look at it.
//   kv       ( key, value )
//       schema   the schema version
//       state    the timer, as JSON (see focus.js), changed only through commit()
//       tick     when the timer last ran, ms (heartbeat: tells how long the computer was off)
//       apps     the applications of the focus session that is running, so a restart of
//                the shell does not lose them
//       task     the task that the focus sessions are for now (an id; absent for none)
//       tasksrev counts every change of the tasks and of that choice, so that a second
//                widget can tell cheaply that it has to read them again

var SCHEMA_VERSION = 5

// How many tasks can be stored, and how long a title can be
var MAX_TASKS = 200
var MAX_TITLE = 120

// How many deleted imported tasks are remembered, and how many to-dos one import reads
var MAX_SKIPPED = 2000
var MAX_IMPORT = 2000

// How many sounds the playlist can hold, and how long an address can be
var MAX_SOUNDS = 50
var MAX_SOURCE = 2000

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
    "CREATE TABLE IF NOT EXISTS kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)",
    "CREATE TABLE IF NOT EXISTS breaks (" +
        "id INTEGER PRIMARY KEY AUTOINCREMENT, " +
        "day TEXT NOT NULL, " +
        "started INTEGER NOT NULL UNIQUE, " +
        "ended INTEGER NOT NULL, " +
        "planned INTEGER NOT NULL, " +
        "secs INTEGER NOT NULL, " +
        "completed INTEGER NOT NULL, " +
        "kind TEXT NOT NULL)",
    "CREATE INDEX IF NOT EXISTS breaks_day ON breaks (day)"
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
    // The tables above are those of schema 1; a database with no version is a new one
    var version = Number(_getKv(tx, "schema"))
    if (!(version > 0)) {
        version = 1
    }
    if (version < 2) {
        migrateTo2(tx)
        version = 2
    }
    if (version < 3) {
        migrateTo3(tx)
        version = 3
    }
    if (version < 4) {
        migrateTo4(tx)
        version = 4
    }
    if (version < 5) {
        migrateTo5(tx)
        version = 5
    }
    _setKv(tx, "schema", version)
    // The focus length of a task, added without a new schema version: an older widget
    // names the columns it uses, and does not look at this one
    if (hasTasks(tx) && !hasMinutes(tx)) {
        tx.executeSql("ALTER TABLE tasks ADD COLUMN minutes INTEGER")
    }
    // From when the focused time counts against a task's length (ms), added the same
    // way. Tasks that had a length before start counting now.
    if (hasTasks(tx) && !hasSince(tx)) {
        tx.executeSql("ALTER TABLE tasks ADD COLUMN since INTEGER")
        tx.executeSql("UPDATE tasks SET since = ? WHERE minutes IS NOT NULL", [Date.now()])
    }
    // Where an imported task comes from ("file" or "akonadi") and whether the person has
    // hidden it, added the same way
    if (hasTasks(tx) && !hasHidden(tx)) {
        tx.executeSql("ALTER TABLE tasks ADD COLUMN hidden INTEGER")
        tx.executeSql("ALTER TABLE tasks ADD COLUMN source TEXT")
    }
    // Whether an imported task has been deleted where it came from
    if (hasTasks(tx) && !hasGone(tx)) {
        tx.executeSql("ALTER TABLE tasks ADD COLUMN gone INTEGER")
    }
}

function hasGone(tx) {
    var sql = _all(tx, "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'tasks'")
    return sql.length > 0 && /\bgone\b/.test(String(sql[0].sql))
}

function hasHidden(tx) {
    var sql = _all(tx, "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'tasks'")
    return sql.length > 0 && /\bhidden\b/.test(String(sql[0].sql))
}

function hasSince(tx) {
    var sql = _all(tx, "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'tasks'")
    return sql.length > 0 && /\bsince\b/.test(String(sql[0].sql))
}

function hasMinutes(tx) {
    var sql = _all(tx, "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'tasks'")
    return sql.length > 0 && /\bminutes\b/.test(String(sql[0].sql))
}

// Schema 1 -> 2: the tasks, and the task of a session
function migrateTo2(tx) {
    var sql = _all(tx, "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'sessions'")
    if (sql.length > 0 && String(sql[0].sql).indexOf("task_id") < 0) {
        tx.executeSql("ALTER TABLE sessions ADD COLUMN task_id INTEGER")
    }
    tx.executeSql("CREATE TABLE IF NOT EXISTS tasks (" +
        "id INTEGER PRIMARY KEY AUTOINCREMENT, " +
        "title TEXT NOT NULL, " +
        "done INTEGER NOT NULL DEFAULT 0, " +
        "created INTEGER NOT NULL, " +
        "finished INTEGER NOT NULL DEFAULT 0)")
    tx.executeSql("CREATE INDEX IF NOT EXISTS sessions_task ON sessions (task_id)")
}

// Schema 2 -> 3: the playlist of the Sounds sub-tab
function migrateTo3(tx) {
    tx.executeSql("CREATE TABLE IF NOT EXISTS sounds (" +
        "id INTEGER PRIMARY KEY AUTOINCREMENT, " +
        "title TEXT NOT NULL, " +
        "source TEXT NOT NULL, " +
        "online INTEGER NOT NULL DEFAULT 0, " +
        "added INTEGER NOT NULL)")
}

// Schema 3 -> 4: tasks that come from a calendar file
function migrateTo4(tx) {
    var sql = _all(tx, "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'tasks'")
    if (sql.length > 0 && String(sql[0].sql).indexOf("ext_uid") < 0) {
        tx.executeSql("ALTER TABLE tasks ADD COLUMN ext_uid TEXT")
        tx.executeSql("ALTER TABLE tasks ADD COLUMN ext_title TEXT")
    }
    tx.executeSql("CREATE UNIQUE INDEX IF NOT EXISTS tasks_ext ON tasks (ext_uid) WHERE ext_uid IS NOT NULL")
    tx.executeSql("CREATE TABLE IF NOT EXISTS ext_skipped (uid TEXT PRIMARY KEY)")
}

// Schema 4 -> 5: the optional due date of a task (YYYY-MM-DD), and the one that the
// calendar file last gave, to tell whether the person has changed it since
function migrateTo5(tx) {
    if (hasTasks(tx) && !hasDue(tx)) {
        tx.executeSql("ALTER TABLE tasks ADD COLUMN due TEXT")
        tx.executeSql("ALTER TABLE tasks ADD COLUMN ext_due TEXT")
    }
}

function hasDue(tx) {
    var sql = _all(tx, "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'tasks'")
    return sql.length > 0 && /\bdue\b/.test(String(sql[0].sql))
}

function hasExt(tx) {
    return _all(tx, "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'ext_skipped'").length > 0
}

function hasSounds(tx) {
    return _all(tx, "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sounds'").length > 0
}

// Does this database have the tasks (schema 2)? A database of schema 1 that the settings
// page only looks at has not been changed yet.
function hasTasks(tx) {
    return _all(tx, "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'tasks'").length > 0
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

// Saves a focus session: { day, started, ended, planned, secs, completed, apps, task }
// (apps is a list, task the id of its task or 0). A session with the same start is already there: it is left alone.
function addSession(tx, s) {
    var task = Math.floor(Number(s.task))
    tx.executeSql("INSERT OR IGNORE INTO sessions (day, started, ended, planned, secs, completed, apps, task_id) VALUES (?, ?, ?, ?, ?, ?, ?, ?)", [
        String(s.day),
        Math.floor(s.started),
        Math.floor(s.ended),
        Math.round(s.planned / 1000),
        Math.max(0, Math.round(s.secs)),
        s.completed ? 1 : 0,
        JSON.stringify(Array.isArray(s.apps) ? s.apps : []),
        task > 0 ? task : null
    ])
}

// Saves a break: { day, started, ended, planned, secs, completed, kind }. One with the
// same start is already there: it is left alone.
function addBreak(tx, b) {
    tx.executeSql("INSERT OR IGNORE INTO breaks (day, started, ended, planned, secs, completed, kind) VALUES (?, ?, ?, ?, ?, ?, ?)", [
        String(b.day),
        Math.floor(b.started),
        Math.floor(b.ended),
        Math.round(b.planned / 1000),
        Math.max(0, Math.round(b.secs)),
        b.completed ? 1 : 0,
        b.kind === "long" || b.kind === "flow" ? b.kind : "short"
    ])
}

// Is the table of the breaks there? A database that was only looked at may not have it.
function hasBreaks(tx) {
    return _all(tx, "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'breaks'").length > 0
}

// The breaks of the period for the statistics: [{ day, started, secs, rest }]
function breaks(tx, first, last) {
    if (!hasBreaks(tx)) {
        return []
    }
    return _all(tx, "SELECT day, started, secs, kind FROM breaks WHERE day >= ? AND day <= ? ORDER BY started", [first, last]).map(function (row) {
        return { day: String(row.day), started: Number(row.started), secs: Number(row.secs), rest: String(row.kind) }
    })
}

// Changes the timer, and records the session that ended with the change, in one
// transaction, but only if the stored timer is still the one the change was made
// from (`expectedRev` is its rev). With two widgets (a panel each) both see a phase
// end; the first one's change is stored and the second one gets false, so the session
// is recorded and the notification sent once. A database with no timer yet is rev 0.
// `tickMs` (ms since epoch, 0 for none) is stored as the time the timer last ran, in the
// same transaction: a timer that starts must not find an old time from the last session
// there when the shell restarts, or all the time between would be taken for a gap.
// `rest` (or nothing) is the break that ended with the change, recorded the same way.
function commit(tx, expectedRev, state, session, tickMs, rest) {
    var stored = readState(tx)
    var storedRev = stored !== null && isFinite(Number(stored.rev)) ? Number(stored.rev) : 0
    if (storedRev !== expectedRev) {
        return false
    }
    _setKv(tx, "state", JSON.stringify(state))
    if (session) {
        addSession(tx, session)
    }
    if (rest) {
        addBreak(tx, rest)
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

// The sessions of the period with what the statistics need: [{ day, started, planned,
// secs, task }] (planned in seconds, 0 for a Flowmodoro session)
function sessions(tx, first, last) {
    var sql = hasTasks(tx) ?
        "SELECT s.day, s.started, s.planned, s.secs, t.title AS title FROM sessions s LEFT JOIN tasks t ON t.id = s.task_id WHERE s.day >= ? AND s.day <= ? ORDER BY s.started" :
        "SELECT day, started, planned, secs, NULL AS title FROM sessions WHERE day >= ? AND day <= ? ORDER BY started"
    return _all(tx, sql, [first, last]).map(function (row) {
        return { day: String(row.day), started: Number(row.started), planned: Number(row.planned), secs: Number(row.secs), task: row.title ? String(row.title) : "" }
    })
}

// The stored applications of every session of the period, each one the text of a
// list (focus.js parseApps reads it)
function appLists(tx, first, last) {
    return _all(tx, "SELECT apps FROM sessions WHERE day >= ? AND day <= ? AND apps <> '[]'", [first, last]).map(function (row) {
        return row.apps
    })
}

// The latest sessions, newest first: [{ started, ended, secs, completed, task, taskId }],
// task being the title of the session's task ("" and 0 for none, or when it was deleted)
function recent(tx, limit) {
    var sql = hasTasks(tx) ?
        "SELECT s.started, s.ended, s.secs, s.completed, t.id AS tid, t.title AS title FROM sessions s LEFT JOIN tasks t ON t.id = s.task_id ORDER BY s.started DESC LIMIT ?" :
        "SELECT started, ended, secs, completed, 0 AS tid, NULL AS title FROM sessions ORDER BY started DESC LIMIT ?"
    return _all(tx, sql, [Math.max(1, Math.floor(limit))]).map(function (row) {
        return { started: Number(row.started), ended: Number(row.ended), secs: Number(row.secs), completed: Number(row.completed) === 1, task: row.title ? String(row.title) : "", taskId: Number(row.tid) || 0 }
    })
}

// Gives the session that started at `started` another task (0 for none); false when the
// session or the task is not there
function setSessionTask(tx, started, id) {
    id = Math.floor(Number(id)) || 0
    if (id > 0 && _all(tx, "SELECT id FROM tasks WHERE id = ?", [id]).length === 0) {
        return false
    }
    var rs = tx.executeSql("UPDATE sessions SET task_id = ? WHERE started = ?", [id > 0 ? id : null, Math.floor(started)])
    if (rs.rowsAffected > 0) {
        _bump(tx)
    }
    return rs.rowsAffected > 0
}

// Deletes the sessions before day `cutoff` (the retention of the General settings);
// returns how many
function pruneBefore(tx, cutoff) {
    if (hasBreaks(tx)) {
        tx.executeSql("DELETE FROM breaks WHERE day < ?", [cutoff])
    }
    return tx.executeSql("DELETE FROM sessions WHERE day < ?", [cutoff]).rowsAffected
}

// Deletes every session and break (the timer itself is kept)
function deleteSessions(tx) {
    if (hasBreaks(tx)) {
        tx.executeSql("DELETE FROM breaks")
    }
    tx.executeSql("DELETE FROM sessions")
}

// { sessions, tasks, sounds }
function counts(tx) {
    return {
        sessions: Number(_all(tx, "SELECT COUNT(*) AS n FROM sessions")[0].n),
        tasks: hasTasks(tx) ? Number(_all(tx, "SELECT COUNT(*) AS n FROM tasks")[0].n) : 0,
        sounds: hasSounds(tx) ? Number(_all(tx, "SELECT COUNT(*) AS n FROM sounds")[0].n) : 0
    }
}

// Tasks ------------------------------------------------------------------------------

function _bump(tx) {
    _setKv(tx, "tasksrev", (Number(_getKv(tx, "tasksrev")) || 0) + 1)
}

// What a title can be: the text with the white space made single, cut to MAX_TITLE;
// "" when nothing is left
function cleanTitle(text) {
    var t = String(text === undefined || text === null ? "" : text).replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\s+/g, " ").trim()
    return t.length > MAX_TITLE ? t.slice(0, MAX_TITLE).trim() : t
}

// The counter that changes with every change of the tasks (0 when there is none yet)
function readTasksRev(tx) {
    return Number(_getKv(tx, "tasksrev")) || 0
}

// A due date as it is stored: "YYYY-MM-DD" of a day that exists, or "" (none)
function cleanDue(text) {
    var m = /^(\d{4})-(\d\d)-(\d\d)$/.exec(String(text === undefined || text === null ? "" : text))
    if (m === null) {
        return ""
    }
    var d = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])))
    return d.getUTCFullYear() === Number(m[1]) && d.getUTCMonth() === Number(m[2]) - 1 && d.getUTCDate() === Number(m[3]) && Number(m[1]) >= 1970 ? m[0] : ""
}

// All tasks: the open ones by due date (those without one last, in the order they were
// made), then the done ones, the latest first:
// [{ id, title, done, created, finished, due, minutes, imported, source, hidden, sessions,
// secs }] where `due` is "YYYY-MM-DD" or "", `minutes` is the focus length of the task
// (0: that of the settings), `source` says where an imported task comes from ("akonadi",
// "file", "" when unknown or not imported), a `hidden` one is not shown in the lists, and
// `sessions` and `secs` are the focus sessions that were for the task and the time they
// ran
function tasks(tx) {
    // (a database that the settings page only looks at may not have the column yet)
    var due = hasDue(tx) ? "t.due" : "NULL"
    var minutes = hasMinutes(tx) ? "t.minutes" : "NULL"
    var since = hasSince(tx) ? "COALESCE(t.since, 0)" : "0"
    var shown = hasHidden(tx) ? "t.hidden AS hidden, t.source AS source, " : "0 AS hidden, NULL AS source, "
    shown += hasGone(tx) ? "t.gone AS gone, " : "0 AS gone, "
    return _all(tx, "SELECT t.id AS id, t.title AS title, t.done AS done, t.created AS created, t.finished AS finished, t.ext_uid IS NOT NULL AS ext, " + shown +
        due + " AS due, " + minutes + " AS minutes, COUNT(s.id) AS n, COALESCE(SUM(s.secs), 0) AS secs, " +
        "COALESCE(SUM(CASE WHEN s.ended > " + since + " THEN s.secs ELSE 0 END), 0) AS spent " +
        "FROM tasks t LEFT JOIN sessions s ON s.task_id = t.id GROUP BY t.id " +
        "ORDER BY t.done, CASE WHEN t.done = 0 AND " + due + " IS NULL THEN 1 ELSE 0 END, CASE t.done WHEN 0 THEN " + due + " END, " +
        "CASE t.done WHEN 0 THEN t.id ELSE -t.finished END, t.id DESC").map(function (row) {
        // `left`: what of the task's own length has not been focused yet, in seconds
        var own = cleanMinutes(row.minutes)
        var left = own > 0 ? Math.max(0, own * 60 - (Number(row.spent) || 0)) : 0
        return { id: Number(row.id), title: String(row.title), done: Number(row.done) === 1, created: Number(row.created), finished: Number(row.finished), due: cleanDue(row.due), minutes: own, left: left, imported: Number(row.ext) === 1, source: String(row.source || ""), hidden: Number(row.hidden) === 1, gone: Number(row.gone) === 1, sessions: Number(row.n) || 0, secs: Number(row.secs) || 0 }
    })
}

// How many tasks there are in the lists (hidden ones do not count against MAX_TASKS)
function _shownCount(tx) {
    return Number(_all(tx, "SELECT COUNT(*) AS n FROM tasks" + (hasHidden(tx) ? " WHERE COALESCE(hidden, 0) = 0" : ""))[0].n)
}

// Adds a task; its id, or 0 when the title is empty or there are MAX_TASKS already
function addTask(tx, title, now, due) {
    var clean = cleanTitle(title)
    if (clean === "") {
        return 0
    }
    if (_shownCount(tx) >= MAX_TASKS) {
        return 0
    }
    var rs = tx.executeSql("INSERT INTO tasks (title, done, created, finished) VALUES (?, 0, ?, 0)", [clean, Math.floor(now)])
    if (!(rs.rowsAffected > 0)) {
        return 0
    }
    var id = Number(_all(tx, "SELECT MAX(id) AS id FROM tasks")[0].id)
    if (cleanDue(due) !== "") {
        tx.executeSql("UPDATE tasks SET due = ? WHERE id = ?", [cleanDue(due), id])
    }
    _bump(tx)
    return id
}

// Sets or (with "") removes the due date of a task; false for a date that is not one, or
// when the task is not there
function setTaskDue(tx, id, due) {
    var clean = cleanDue(due)
    if (clean === "" && String(due || "") !== "") {
        return false
    }
    var rs = tx.executeSql("UPDATE tasks SET due = ? WHERE id = ?", [clean === "" ? null : clean, Math.floor(id)])
    if (rs.rowsAffected > 0) {
        _bump(tx)
    }
    return rs.rowsAffected > 0
}

// A focus length of a task: whole minutes up to 180 (the longest a focus session can
// be), or 0 for none
function cleanMinutes(minutes) {
    var n = Math.round(Number(minutes))
    return isFinite(n) && n > 0 ? Math.min(180, n) : 0
}

// Sets (or with 0 removes) the focus length of a task
function setTaskMinutes(tx, id, minutes) {
    var clean = cleanMinutes(minutes)
    var rs
    if (!hasSince(tx)) {
        rs = tx.executeSql("UPDATE tasks SET minutes = ? WHERE id = ?", [clean > 0 ? clean : null, Math.floor(id)])
    } else if (clean > 0) {
        // A task that gets a length starts counting now; a changed length keeps what
        // was already focused
        rs = tx.executeSql("UPDATE tasks SET since = CASE WHEN minutes IS NULL THEN ? ELSE since END, minutes = ? WHERE id = ?", [Date.now(), clean, Math.floor(id)])
    } else {
        rs = tx.executeSql("UPDATE tasks SET minutes = NULL, since = NULL WHERE id = ?", [Math.floor(id)])
    }
    if (rs.rowsAffected > 0) {
        _bump(tx)
    }
    return rs.rowsAffected > 0
}

// Changes the title of a task; false when it is empty or the task is not there
function renameTask(tx, id, title) {
    var clean = cleanTitle(title)
    if (clean === "") {
        return false
    }
    var rs = tx.executeSql("UPDATE tasks SET title = ? WHERE id = ?", [clean, Math.floor(id)])
    if (rs.rowsAffected > 0) {
        _bump(tx)
    }
    return rs.rowsAffected > 0
}

// Marks a task done (at `now`) or open again
function setTaskDone(tx, id, done, now) {
    // A task that is taken up again has its whole length ahead of it
    if (!done && hasSince(tx)) {
        tx.executeSql("UPDATE tasks SET since = ? WHERE id = ? AND done = 1", [Math.floor(now), Math.floor(id)])
    }
    var rs = tx.executeSql("UPDATE tasks SET done = ?, finished = ? WHERE id = ?", [done ? 1 : 0, done ? Math.floor(now) : 0, Math.floor(id)])
    if (rs.rowsAffected > 0) {
        _bump(tx)
    }
    return rs.rowsAffected > 0
}

// Hides an imported task from the lists, or shows it again. It stays in the database (and
// where it came from is not touched), so the next import leaves it hidden.
function setTaskHidden(tx, id, hidden) {
    var rs = tx.executeSql("UPDATE tasks SET hidden = ? WHERE id = ? AND ext_uid IS NOT NULL", [hidden ? 1 : null, Math.floor(id)])
    if (rs.rowsAffected > 0) {
        if (hidden && readActiveTask(tx) === Math.floor(id)) {
            var state = readState(tx)
            // A focus session that is going on still counts for it
            if (!(state && state.phase === "focus")) {
                _setKv(tx, "task", 0)
            }
        }
        _bump(tx)
    }
    return rs.rowsAffected > 0
}

// Hides the imported tasks that match `where`
function _hideImported(tx, where, args) {
    return tx.executeSql("UPDATE tasks SET hidden = 1 WHERE ext_uid IS NOT NULL AND COALESCE(hidden, 0) = 0 AND " + where, args).rowsAffected
}

// The tasks that can be deleted: those of the person's own, and imported ones that are
// deleted where they came from
var DELETABLE = "(ext_uid IS NULL OR COALESCE(gone, 0) = 1)"

// Deletes such a task; its sessions stay, without a task: the title is gone everywhere.
// Any other imported task is only hidden.
function deleteTask(tx, id) {
    id = Math.floor(id)
    if (_all(tx, "SELECT id FROM tasks WHERE id = ? AND NOT " + DELETABLE, [id]).length > 0) {
        setTaskHidden(tx, id, true)
        return
    }
    tx.executeSql("UPDATE sessions SET task_id = NULL WHERE task_id = ?", [id])
    tx.executeSql("DELETE FROM tasks WHERE id = ?", [id])
    if (readActiveTask(tx) === id) {
        _setKv(tx, "task", 0)
    }
    _bump(tx)
}

// Clears the done tasks from the list: the deletable ones are deleted, other imported
// ones hidden
function clearDoneTasks(tx) {
    var own = "done = 1 AND COALESCE(hidden, 0) = 0 AND " + DELETABLE
    _hideImported(tx, "done = 1 AND COALESCE(gone, 0) = 0", [])
    tx.executeSql("UPDATE sessions SET task_id = NULL WHERE task_id IN (SELECT id FROM tasks WHERE " + own + ")")
    tx.executeSql("DELETE FROM tasks WHERE " + own)
    _bump(tx)
}

// Deletes every task (the sessions stay, without a task)
function deleteAllTasks(tx) {
    if (!hasTasks(tx)) {
        return
    }
    tx.executeSql("UPDATE sessions SET task_id = NULL")
    tx.executeSql("DELETE FROM tasks")
    if (hasExt(tx)) {
        // a fresh start: everything can be imported again
        tx.executeSql("DELETE FROM ext_skipped")
    }
    _setKv(tx, "task", 0)
    _bump(tx)
}

// Deletes the deletable done tasks that were finished before `ms` (the retention of the
// history) and hides the other imported ones
function pruneTasksBefore(tx, ms) {
    if (!hasHidden(tx)) {
        return 0
    }
    var changed = _hideImported(tx, "done = 1 AND finished > 0 AND finished < ? AND COALESCE(gone, 0) = 0", [Math.floor(ms)])
    var own = "done = 1 AND finished > 0 AND finished < ? AND " + DELETABLE
    tx.executeSql("UPDATE sessions SET task_id = NULL WHERE task_id IN (SELECT id FROM tasks WHERE " + own + ")", [Math.floor(ms)])
    var rs = tx.executeSql("DELETE FROM tasks WHERE " + own, [Math.floor(ms)])
    if (changed + rs.rowsAffected > 0) {
        _bump(tx)
    }
    return rs.rowsAffected
}

// Tasks from a calendar file: `items` is what ical.js parse() returns, [{ uid, title, done }].
// - a to-do that is not here yet and is open becomes a task (unless there are MAX_TASKS
//   already). One that an earlier version of the widget deleted comes back hidden.
// - one that is here and is now finished in the file is marked done (never the other way
//   round: the widget changes nothing in the file, and a task that the person finished
//   here stays done)
// - one whose title changed in the file gets the new title, unless the person renamed it,
//   and the same for its due date
// `there` is null, or what a complete scan of KDE PIM saw: { uids, unknownToo } (see
// _markGone).
// Returns { added, completed, renamed, redated, skipped, full, gone }.
function importTasks(tx, items, now, there) {
    var result = { added: 0, completed: 0, renamed: 0, redated: 0, skipped: 0, full: false, gone: 0 }
    if (!hasExt(tx) || !Array.isArray(items)) {
        return result
    }
    var count = _shownCount(tx)
    var changed = false
    for (var i = 0; i < items.length && i < MAX_IMPORT; i++) {
        var uid = String(items[i] && items[i].uid !== undefined ? items[i].uid : "")
        var title = cleanTitle(items[i] ? items[i].title : "")
        if (uid === "" || uid.length > 500 || title === "") {
            continue
        }
        var done = items[i].done === true
        var due = cleanDue(items[i].due)
        var source = items[i].source === "akonadi" || items[i].source === "file" ? items[i].source : ""
        var rows = _all(tx, "SELECT id, title, done, ext_title, due, ext_due, source, hidden FROM tasks WHERE ext_uid = ?", [uid])
        if (rows.length > 0) {
            var row = rows[0]
            var hidden = Number(row.hidden) === 1
            // A task of both is one of KDE PIM
            if (source !== "" && String(row.source || "") !== source && (source === "akonadi" || !row.source)) {
                tx.executeSql("UPDATE tasks SET source = ? WHERE id = ?", [source, Number(row.id)])
                changed = true
            }
            if (done && Number(row.done) !== 1) {
                tx.executeSql("UPDATE tasks SET done = 1, finished = ? WHERE id = ?", [Math.floor(now), Number(row.id)])
                if (hidden) {
                    changed = true
                } else {
                    result.completed++
                }
            }
            if (String(row.ext_title) !== title) {
                var untouched = String(row.title) === String(row.ext_title)
                tx.executeSql("UPDATE tasks SET ext_title = ?, title = ? WHERE id = ?", [title, untouched ? title : String(row.title), Number(row.id)])
                if (untouched) {
                    result.renamed++
                }
            }
            var given = String(row.ext_due || "")
            if (given !== due) {
                var own = String(row.due || "")
                var follows = own === given
                tx.executeSql("UPDATE tasks SET ext_due = ?, due = ? WHERE id = ?", [due || null, (follows ? due : own) || null, Number(row.id)])
                if (follows) {
                    result.redated++
                }
            }
            continue
        }
        if (done) {
            continue
        }
        var deleted = _all(tx, "SELECT uid FROM ext_skipped WHERE uid = ?", [uid]).length > 0
        if (!deleted && count >= MAX_TASKS) {
            result.full = true
            continue
        }
        tx.executeSql("INSERT INTO tasks (title, done, created, finished, ext_uid, ext_title, due, ext_due, source, hidden) VALUES (?, 0, ?, 0, ?, ?, ?, ?, ?, ?)", [title, Math.floor(now), uid, title, due || null, due || null, source || null, deleted ? 1 : null])
        if (deleted) {
            tx.executeSql("DELETE FROM ext_skipped WHERE uid = ?", [uid])
            result.skipped++
            changed = true
        } else {
            count++
            result.added++
        }
    }
    if (there && _markGone(tx, items, there, result)) {
        changed = true
    }
    if (changed || result.added + result.completed + result.renamed + result.redated > 0) {
        _bump(tx)
    }
    return result
}

// Notes which tasks of KDE PIM are no longer there (and which are back). `there.uids` are
// all its to-dos; a task that is among `items` (a calendar file has it) is there too.
// With `there.unknownToo` imported tasks without a noted source count as KDE PIM's. True
// when a task changed; result.gone counts the newly gone ones.
function _markGone(tx, items, there, result) {
    var found = {}
    for (var i = 0; i < there.uids.length; i++) {
        found["$" + there.uids[i]] = true
    }
    for (var k = 0; k < items.length; k++) {
        if (items[k]) {
            found["$" + items[k].uid] = true
        }
    }
    var rows = _all(tx, "SELECT id, ext_uid, gone FROM tasks WHERE ext_uid IS NOT NULL AND (source = 'akonadi'" + (there.unknownToo ? " OR source IS NULL" : "") + ")")
    var changed = false
    for (var r = 0; r < rows.length; r++) {
        var gone = found["$" + rows[r].ext_uid] !== true
        if (gone !== (Number(rows[r].gone) === 1)) {
            tx.executeSql("UPDATE tasks SET gone = ? WHERE id = ?", [gone ? 1 : null, Number(rows[r].id)])
            result.gone += gone ? 1 : 0
            changed = true
        }
    }
    return changed
}

// Sounds -----------------------------------------------------------------------------

// What a sound can be, or "" if it cannot: an internet address (http or https, no spaces)
// when `online`, otherwise a file:// address (its spaces become %20). Nothing else is
// accepted (no javascript:, ftp:, relative paths, ...).
function cleanSource(text, online) {
    var t = String(text === undefined || text === null ? "" : text).trim()
    if (!online) {
        // A file dialog leaves the spaces of a file name as they are in the address it
        // gives ("file:///.../My Song.mp3"): encode them instead of refusing the file
        t = t.replace(/[ \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]/g, function (c) {
            return encodeURIComponent(c)
        })
    }
    if (t === "" || t.length > MAX_SOURCE || /[\s\u0000-\u001f\u007f]/.test(t)) {
        return ""
    }
    if (online) {
        return /^https?:\/\/[^\/?#]+/i.test(t) ? t : ""
    }
    return /^file:\/\/\/[^]+/i.test(t) ? t : ""
}

// A name for a sound whose person gave none: the file name without its ending, or the
// host of the address
function defaultSoundTitle(source) {
    var t = String(source)
    var m = /^https?:\/\/([^\/?#:]+)/i.exec(t)
    if (m) {
        return m[1]
    }
    var name = t.replace(/[?#].*$/, "").split("/").pop()
    try {
        name = decodeURIComponent(name)
    } catch (e) {
    }
    name = name.replace(/\.[A-Za-z0-9]{1,5}$/, "")
    return cleanTitle(name)
}

// The playlist, in the order it was made:
// [{ id, title, source, online, added }]
function sounds(tx) {
    if (!hasSounds(tx)) {
        return []
    }
    return _all(tx, "SELECT id, title, source, online, added FROM sounds ORDER BY id").map(function (row) {
        return { id: Number(row.id), title: String(row.title), source: String(row.source), online: Number(row.online) === 1, added: Number(row.added) }
    })
}

// Adds a sound. Its id, or 0 when the address is not one (see cleanSource) or there are
// MAX_SOUNDS already. An empty title becomes the file name or the host.
function addSound(tx, title, source, online, now) {
    var clean = cleanSource(source, online)
    if (clean === "") {
        return 0
    }
    var name = cleanTitle(title)
    if (name === "") {
        name = defaultSoundTitle(clean)
    }
    if (name === "") {
        name = "?"
    }
    var rs = tx.executeSql("INSERT INTO sounds (title, source, online, added) SELECT ?, ?, ?, ? WHERE (SELECT COUNT(*) FROM sounds) < ?", [name, clean, online ? 1 : 0, Math.floor(now), MAX_SOUNDS])
    if (!(rs.rowsAffected > 0)) {
        return 0
    }
    _bump(tx)
    return Number(_all(tx, "SELECT MAX(id) AS id FROM sounds")[0].id)
}

function renameSound(tx, id, title) {
    var clean = cleanTitle(title)
    if (clean === "") {
        return false
    }
    var rs = tx.executeSql("UPDATE sounds SET title = ? WHERE id = ?", [clean, Math.floor(id)])
    if (rs.rowsAffected > 0) {
        _bump(tx)
    }
    return rs.rowsAffected > 0
}

function deleteSound(tx, id) {
    tx.executeSql("DELETE FROM sounds WHERE id = ?", [Math.floor(id)])
    _bump(tx)
}

// Deletes the whole playlist
function deleteAllSounds(tx) {
    if (!hasSounds(tx)) {
        return
    }
    tx.executeSql("DELETE FROM sounds")
    _bump(tx)
}

// The task the sessions are for now: an id, 0 for none
function readActiveTask(tx) {
    return Math.floor(Number(_getKv(tx, "task"))) || 0
}

function writeActiveTask(tx, id) {
    _setKv(tx, "task", Math.max(0, Math.floor(id) || 0))
    _bump(tx)
}
