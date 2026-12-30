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
import "../../js/focusdb.js" as Db

// The database of the Focus tab (QtQuick.LocalStorage): the timer, the focus
// sessions and the tasks. Used by FocusEngine and by the Focus settings page (to delete the sessions).
//
// Like SqlBackend it is always loaded through a Loader: where the Qt module
// QtQuick.LocalStorage is not installed the Loader fails, and the timer still works,
// only without a history and without surviving a restart of the shell.
//
// It is a database of its own, not the one of the usage history (see js/focusdb.js for
// why). Calls are synchronous; each of them is one short transaction.
Item {
    id: backend
    visible: false

    readonly property string name: "advanced-digital-wellbeing-focus"
    readonly property bool ready: _db !== null

    property var _db: null
    // The tables have been made or brought up to date by this object
    property bool _created: false

    // Opens the database. `create`: make the tables when they are not there (the
    // engine does; the settings dialog only looks). True when it is open and has the
    // tables of this widget.
    function open(create) {
        if (_db !== null) {
            // Opened only to look, and now to change: bring the tables up to date first
            return create !== true || _created || _write(function (tx) {
                Db.create(tx)
                _created = true
                return true
            })
        }
        try {
            var handle = LocalStorage.openDatabaseSync(name, "", "Advanced Digital Wellbeing focus sessions", 10 * 1024 * 1024)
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
                // Written by a newer widget; using it as this one could lose data
                console.warn("DigitalWellbeing: the focus database is from a newer version of the widget")
                return false
            }
            _db = handle
            _created = create === true
            return true
        } catch (e) {
            console.warn("DigitalWellbeing: could not open the focus database:", e)
            return false
        }
    }

    // The timer as stored (an object), or null
    function readState() {
        return _read(function (tx) {
            return Db.readState(tx)
        }, null)
    }

    // When the timer last ran, ms; 0 when never
    function readTick() {
        return _read(function (tx) {
            return Db.readTick(tx)
        }, 0)
    }

    function writeTick(ms) {
        return _write(function (tx) {
            Db.writeTick(tx, ms)
            return true
        })
    }

    // { id, apps } of the focus session that was running, or null
    function readApps() {
        return _read(function (tx) {
            return Db.readApps(tx)
        }, null)
    }

    function writeApps(value) {
        return _write(function (tx) {
            Db.writeApps(tx, value)
            return true
        })
    }

    // Stores `state` and the finished `session` or break `rest` (or null) if the stored
    // timer still has revision `expectedRev` (see Db.commit); `tickMs` is when it ran
    // last (0 for no change). True when it was stored.
    function commit(expectedRev, state, session, tickMs, rest) {
        return _write(function (tx) {
            return Db.commit(tx, expectedRev, state, session, tickMs, rest)
        })
    }

    // { count, completed, secs } from day `first` to day `last` (YYYY-MM-DD)
    function stats(first, last) {
        return _read(function (tx) {
            return Db.stats(tx, first, last)
        }, { count: 0, completed: 0, secs: 0 })
    }

    // The sessions of the period, for the statistics
    function sessions(first, last) {
        return _read(function (tx) {
            return Db.sessions(tx, first, last)
        }, [])
    }

    // The breaks of the period, for the statistics
    function breaks(first, last) {
        return _read(function (tx) {
            return Db.breaks(tx, first, last)
        }, [])
    }

    // The stored applications of every session of the period: a list of texts
    function appLists(first, last) {
        return _read(function (tx) {
            return Db.appLists(tx, first, last)
        }, [])
    }

    // The latest `limit` sessions, newest first
    function recent(limit) {
        return _read(function (tx) {
            return Db.recent(tx, limit)
        }, [])
    }

    // Deletes the sessions before day `cutoff`; true when it ran
    function pruneBefore(cutoff) {
        return _write(function (tx) {
            Db.pruneBefore(tx, cutoff)
            return true
        })
    }

    // Deletes every session; the timer is kept. True when it ran
    function deleteSessions() {
        return _write(function (tx) {
            Db.deleteSessions(tx)
            return true
        })
    }

    // ── Tasks ─────────────────────────────────────────────────

    // All tasks: [{ id, title, done, created, finished, due, sessions, secs }], see Db.tasks
    function tasks() {
        return _read(function (tx) {
            return Db.tasks(tx)
        }, [])
    }

    // Changes whenever a task or the chosen task changes (a second widget reads it
    // to know that it has to read them again)
    function tasksRev() {
        return _read(function (tx) {
            return Db.readTasksRev(tx)
        }, 0)
    }

    // The id of the task the sessions are for now, 0 for none
    function activeTask() {
        return _read(function (tx) {
            return Db.readActiveTask(tx)
        }, 0)
    }

    function writeActiveTask(id) {
        return _write(function (tx) {
            Db.writeActiveTask(tx, id)
            return true
        })
    }

    // Adds a task, with a due date or ""; its id, 0 when it was not added (empty title,
    // too many tasks)
    function addTask(title, due) {
        var id = 0
        var ok = _write(function (tx) {
            id = Db.addTask(tx, title, Date.now(), due)
            return true
        })
        return ok ? id : 0
    }

    function renameTask(id, title) {
        return _write(function (tx) {
            return Db.renameTask(tx, id, title)
        })
    }

    function setTaskDue(id, due) {
        return _write(function (tx) {
            return Db.setTaskDue(tx, id, due)
        })
    }

    function setTaskMinutes(id, minutes) {
        return _write(function (tx) {
            return Db.setTaskMinutes(tx, id, minutes)
        })
    }

    // Gives the session that started at `started` another task (0 for none)
    function setSessionTask(started, id) {
        return _write(function (tx) {
            return Db.setSessionTask(tx, started, id)
        })
    }

    function setTaskDone(id, done) {
        return _write(function (tx) {
            return Db.setTaskDone(tx, id, done, Date.now())
        })
    }

    function deleteTask(id) {
        return _write(function (tx) {
            Db.deleteTask(tx, id)
            return true
        })
    }

    function setTaskHidden(id, hidden) {
        return _write(function (tx) {
            return Db.setTaskHidden(tx, id, hidden)
        })
    }

    function clearDoneTasks() {
        return _write(function (tx) {
            Db.clearDoneTasks(tx)
            return true
        })
    }

    // Puts the to-dos of a calendar file among the tasks (see Db.importTasks); the result
    // { added, completed, renamed, skipped, full }, or null when the database refused
    function importTasks(items, there) {
        var result = null
        var ok = _write(function (tx) {
            result = Db.importTasks(tx, items, Date.now(), there)
            return true
        })
        return ok ? result : null
    }

    // Deletes every task (the sessions stay, without a task). True when it ran
    function deleteAllTasks() {
        return _write(function (tx) {
            Db.deleteAllTasks(tx)
            return true
        })
    }

    // Deletes the done tasks that were finished before `ms`; true when it ran
    function pruneTasksBefore(ms) {
        return _write(function (tx) {
            Db.pruneTasksBefore(tx, ms)
            return true
        })
    }

    // ── Sounds ────────────────────────────────────────────────

    // The playlist: [{ id, title, source, online, added }], see Db.sounds
    function sounds() {
        return _read(function (tx) {
            return Db.sounds(tx)
        }, [])
    }

    // Adds a sound; its id, 0 when it was not added (not a file or an address, too many)
    function addSound(title, source, online) {
        var id = 0
        var ok = _write(function (tx) {
            id = Db.addSound(tx, title, source, online, Date.now())
            return true
        })
        return ok ? id : 0
    }

    function renameSound(id, title) {
        return _write(function (tx) {
            return Db.renameSound(tx, id, title)
        })
    }

    function deleteSound(id) {
        return _write(function (tx) {
            Db.deleteSound(tx, id)
            return true
        })
    }

    // Deletes the whole playlist; true when it ran
    function deleteAllSounds() {
        return _write(function (tx) {
            Db.deleteAllSounds(tx)
            return true
        })
    }

    // { sessions, tasks, sounds }, or null
    function counts() {
        return _read(function (tx) {
            return Db.counts(tx)
        }, null)
    }

    function _read(work, fallback) {
        if (_db === null) {
            return fallback
        }
        try {
            var out = fallback
            _db.readTransaction(function (tx) {
                out = work(tx)
            })
            return out
        } catch (e) {
            console.warn("DigitalWellbeing: could not read the focus database:", e)
            return fallback
        }
    }

    // Runs `work(tx)` in one transaction and returns its answer (true or false). A
    // transaction that did not run to its end is rolled back and answers false, whether
    // an error is thrown to the caller or only rolls it back.
    function _write(work) {
        if (_db === null) {
            return false
        }
        var done = false
        var answer = false
        try {
            _db.transaction(function (tx) {
                answer = work(tx)
                done = true
            })
        } catch (e) {
            console.warn("DigitalWellbeing: could not write the focus database:", e)
            return false
        }
        return done && answer === true
    }
}
