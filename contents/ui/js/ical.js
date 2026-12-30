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

// Reads the to-dos (VTODO) out of iCalendar text (RFC 5545, the .ics files of KOrganizer,
// Akonadi's iCal resources, Thunderbird, Nextcloud, ...). Pure functions: nothing in here
// reads a file or touches Plasma. Only what the Focus tab needs is read: the UID, the
// title (SUMMARY), the day it is due (DUE) and whether the to-do is finished. Everything else in the text (the
// notes, the people, the places, the alarms) is ignored and never kept.

// The text with its folded lines joined (a line that starts with a space or tab goes on
// the one before) and split into lines
function unfold(text) {
    return String(text === undefined || text === null ? "" : text).replace(/\r\n/g, "\n").replace(/\r/g, "\n").replace(/\n[ \t]/g, "").split("\n")
}

// The text value of iCalendar: \n, \N, \, \; and \\
function unescapeText(value) {
    return String(value).replace(/\\([nN,;\\])/g, function (m, c) {
        return c === "n" || c === "N" ? " " : c
    })
}

// "NAME;PARAM=x:value" -> { name: "NAME", value: "value" }, or null. The ":" inside a
// quoted parameter does not end the name.
function splitLine(line) {
    var inQuote = false
    for (var i = 0; i < line.length; i++) {
        var c = line.charAt(i)
        if (c === "\"") {
            inQuote = !inQuote
        } else if (c === ":" && !inQuote) {
            var head = line.slice(0, i)
            var semi = head.indexOf(";")
            return { name: (semi >= 0 ? head.slice(0, semi) : head).trim().toUpperCase(), value: line.slice(i + 1) }
        }
    }
    return null
}

// The day of a DUE value as "YYYY-MM-DD", "" when it has none. "20261231" and a time
// without "Z" give the day as written; a time in UTC ("...Z") gives the day it is here.
function dueDay(value) {
    var m = /^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)(Z)?)?$/.exec(String(value).trim())
    if (m === null) {
        return ""
    }
    var y = Number(m[1]), mo = Number(m[2]) - 1, d = Number(m[3])
    var check = new Date(Date.UTC(y, mo, d))
    if (check.getUTCFullYear() !== y || check.getUTCMonth() !== mo || check.getUTCDate() !== d) {
        return ""
    }
    if (m[7] !== "Z") {
        return m[1] + "-" + m[2] + "-" + m[3]
    }
    var at = new Date(Date.UTC(y, mo, d, Number(m[4]), Number(m[5]), Number(m[6])))
    var two = function (n) {
        return n < 10 ? "0" + n : "" + n
    }
    return at.getFullYear() + "-" + two(at.getMonth() + 1) + "-" + two(at.getDate())
}

// The to-dos of the text: [{ uid, title, done, due }] (no `due` for a to-do without one). A to-do without a UID or without a title
// is left out. Several entries with one UID (a repeating to-do with changed occurrences)
// count as one: open when any of them is open, titled as the first.
// "Done" is STATUS COMPLETED or CANCELLED, a COMPLETED time, or PERCENT-COMPLETE 100.
function parse(text) {
    var lines = unfold(text)
    var found = []
    var current = null
    var depth = 0
    for (var i = 0; i < lines.length; i++) {
        var p = splitLine(lines[i])
        if (p === null) {
            continue
        }
        if (p.name === "BEGIN") {
            var what = p.value.trim().toUpperCase()
            if (current !== null) {
                // VALARM and the like inside the to-do: their properties are not the to-do's
                depth++
            } else if (what === "VTODO") {
                current = { uid: "", title: "", status: "", completed: false, percent: 0, due: "" }
                depth = 0
            }
        } else if (p.name === "END") {
            if (current !== null) {
                if (depth > 0) {
                    depth--
                } else if (p.value.trim().toUpperCase() === "VTODO") {
                    found.push(current)
                    current = null
                }
            }
        } else if (current !== null && depth === 0) {
            if (p.name === "UID") {
                current.uid = p.value.trim()
            } else if (p.name === "SUMMARY") {
                current.title = unescapeText(p.value)
            } else if (p.name === "DUE") {
                current.due = dueDay(p.value)
            } else if (p.name === "STATUS") {
                current.status = p.value.trim().toUpperCase()
            } else if (p.name === "COMPLETED") {
                current.completed = p.value.trim() !== ""
            } else if (p.name === "PERCENT-COMPLETE") {
                current.percent = Number(p.value) || 0
            }
        }
    }
    var out = []
    var byUid = {}
    for (var k = 0; k < found.length; k++) {
        var t = found[k]
        var title = t.title.replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\s+/g, " ").trim()
        if (t.uid === "" || title === "" || t.uid.length > 500) {
            continue
        }
        var done = t.status === "COMPLETED" || t.status === "CANCELLED" || t.completed || t.percent >= 100
        if (Object.prototype.hasOwnProperty.call(byUid, t.uid)) {
            var first = out[byUid[t.uid]]
            first.done = first.done && done
        } else {
            byUid[t.uid] = out.length
            var item = { uid: t.uid, title: title, done: done }
            if (t.due !== "") {
                item.due = t.due
            }
            out.push(item)
        }
    }
    return out
}

// Which files are read -------------------------------------------------------------------

var MAX_SOURCES = 10
var MAX_FILES = 200
var MAX_FILE_BYTES = 1048576
var MAX_OUTPUT_BYTES = 40000000

// One path of a source: absolute, no control characters, not absurdly long; "" if not
function cleanPath(text) {
    var t = String(text === undefined || text === null ? "" : text).trim()
    if (t.indexOf("file://") === 0) {
        try {
            t = decodeURIComponent(t.slice(7))
        } catch (e) {
            return ""
        }
    }
    if (t.length < 2 || t.length > 1000 || t.charAt(0) !== "/" || /[\u0000-\u001f\u007f]/.test(t)) {
        return ""
    }
    return t.length > 1 && t.charAt(t.length - 1) === "/" ? t.replace(/\/+$/, "") : t
}

// The setting (a JSON list of paths as text) -> a clean list: no duplicates, at most MAX_SOURCES
function cleanSources(text) {
    var list = []
    try {
        var v = JSON.parse(String(text))
        list = Array.isArray(v) ? v : []
    } catch (e) {
        list = []
    }
    var out = []
    for (var i = 0; i < list.length && out.length < MAX_SOURCES; i++) {
        var p = cleanPath(list[i])
        if (p !== "" && out.indexOf(p) < 0) {
            out.push(p)
        }
    }
    return out
}

// The shell command that reads the sources: a folder gives the .ics files in it (up to 3
// levels down, at most MAX_FILES), a file is read as it is. It only reads. The output has
// a line "F <path in base64> <content in base64>" for each file and "M <path in base64>"
// for a source that is not there. `quote` makes text safe for the shell.
function readCommand(sources, quote) {
    var parts = [
        "emit() { while IFS= read -r f; do [ -r \"$f\" ] || continue; printf 'F %s ' \"$(printf '%s' \"$f\" | base64 | tr -d '\\n')\"; head -c " + MAX_FILE_BYTES + " -- \"$f\" | base64 | tr -d '\\n'; printf '\\n'; done; }"
    ]
    for (var i = 0; i < sources.length; i++) {
        var q = quote(sources[i])
        parts.push("if [ -d " + q + " ]; then find " + q + " -maxdepth 3 -type f -name '*.ics' 2>/dev/null | head -n " + MAX_FILES + " | emit; " +
            "elif [ -f " + q + " ]; then printf '%s\\n' " + q + " | emit; " +
            "else printf 'M %s\\n' \"$(printf '%s' " + q + " | base64 | tr -d '\\n')\"; fi")
    }
    return "{ " + parts.join("; ") + "; } | head -c " + MAX_OUTPUT_BYTES
}

// Adds the to-dos of `text` to the result; one that is there already (the same UID) stays
// open unless both are finished. `source` says where the text came from: "file" or
// "akonadi"; a to-do of both is one of KDE PIM.
function _merge(result, byUid, text, source) {
    var items = parse(text)
    for (var k = 0; k < items.length; k++) {
        var it = items[k]
        if (Object.prototype.hasOwnProperty.call(byUid, it.uid)) {
            var first = result.items[byUid[it.uid]]
            first.done = first.done && it.done
            if (!first.due && it.due) {
                first.due = it.due
            }
            if (source === "akonadi") {
                first.source = source
            }
        } else {
            it.source = source
            byUid[it.uid] = result.items.length
            result.items.push(it)
        }
    }
    return items
}

// What readCommand printed -> { files, fileTodos, missing: [path], unreadable,
// akonadi: null, items: [{ uid, title, done, due, source }] }. `decode` turns base64 into
// text (null when it cannot). addAkonadi then adds the to-dos of KDE PIM.
function readOutput(stdout, decode) {
    var result = { files: 0, fileTodos: 0, missing: [], unreadable: 0, items: [], akonadi: null }
    var byUid = {}
    var fileUids = {}
    var lines = String(stdout).split("\n")
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim()
        if (line.indexOf("M ") === 0) {
            var m = decode(line.slice(2).trim())
            if (m !== null) {
                result.missing.push(m)
            }
        } else if (line.indexOf("F ") === 0) {
            var sp = line.indexOf(" ", 2)
            var body = sp < 0 ? null : decode(line.slice(sp + 1).trim())
            if (body === null) {
                result.unreadable++
                continue
            }
            result.files++
            var items = _merge(result, byUid, body, "file")
            for (var f = 0; f < items.length; f++) {
                fileUids["$" + items[f].uid] = true
            }
        }
    }
    result.fileTodos = Object.keys(fileUids).length
    return result
}

// Adds what AkonadiReader found ({ ok, error, lists, texts, unread }) to a result of
// readOutput, and sets its `akonadi`: { ok, error, lists, todos, open, uids, unread }
function addAkonadi(result, pim) {
    var byUid = {}
    for (var i = 0; i < result.items.length; i++) {
        byUid[result.items[i].uid] = i
    }
    var error = pim.ok ? "" : ["noakonadi", "notrunning", "noclient", "nosqlite"].indexOf(pim.error) >= 0 ? pim.error : "unreadable"
    result.akonadi = { ok: pim.ok === true, error: error, lists: pim.lists || 0, todos: 0, open: 0, uids: [], unread: pim.unread || 0 }
    var seen = {}
    for (var t = 0; t < pim.texts.length; t++) {
        var found = _merge(result, byUid, pim.texts[t], "akonadi")
        // an entry without a UID or a title: not known which task it is
        if (found.length === 0) {
            result.akonadi.unread++
        }
        for (var a = 0; a < found.length; a++) {
            if (Object.prototype.hasOwnProperty.call(seen, found[a].uid)) {
                continue
            }
            seen[found[a].uid] = true
            result.akonadi.uids.push(found[a].uid)
            result.akonadi.todos++
            if (!found[a].done) {
                result.akonadi.open++
            }
        }
    }
    return result
}
