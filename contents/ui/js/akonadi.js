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

// Reading the to-dos that KDE PIM (Akonadi) keeps on this computer.
//
// QML cannot open another program's database, so the rows come from the database's own
// command-line tool (sqlite3, mariadb/mysql or psql), run through the shell by
// AkonadiReader.qml. Everything else happens here: the settings of Akonadi are parsed,
// the commands are put together and the bytes are decoded. It only reads: SQLite is
// opened read-only, the other two are only asked with SELECT, and nothing goes over the
// network.
//
//   1. configCommand()   -> parseConfig()   which database Akonadi uses
//   2. queryCommand()    -> parseRows()     the to-do entries
//   3. payloadCommands() -> parsePayloads() the few that are in files or compressed
//   4. collect()                            their text (iCalendar)

var TODO_MIME = "application/x-vnd.akonadi.calendar.todo"
var MAX_ROWS = 3000
var MAX_PAYLOAD = 1048576
// Longest command of step 3: the shell gets it as one argument, which Linux limits
var MAX_COMMAND = 60000
var XZ_MAGIC = "FD377A585A00"

var RC = "\"${XDG_CONFIG_HOME:-$HOME/.config}/akonadi/akonadiserverrc\""

// {hex} is the way each database writes bytes as hexadecimal digits
// An entry whose text is not there still gives a row, without bytes: a scan that could not
// read everything must not take the rest for deleted
var SQL = "SELECT COALESCE(p.storage, 0), COALESCE({hex}, ''), i.collectionid " +
    "FROM pimitemtable i " +
    "JOIN mimetypetable m ON m.id = i.mimetypeid " +
    "LEFT JOIN parttable p ON p.pimitemid = i.id AND p.parttypeid IN " +
    "(SELECT id FROM parttypetable WHERE ns = 'PLD' AND name = 'RFC822') " +
    "WHERE m.name = '" + TODO_MIME + "' " +
    "AND (p.data IS NULL OR length(p.data) <= " + MAX_PAYLOAD + ") " +
    "ORDER BY i.id DESC LIMIT " + MAX_ROWS

// Step 1: where Akonadi keeps its data, and its settings without any password
function configCommand() {
    return "rc=" + RC + "; printf 'D %s\\n' \"${XDG_DATA_HOME:-$HOME/.local/share}\"; " +
        "if [ -f \"$rc\" ]; then sed 's/^\\([[:space:]]*Password[[:space:]]*=\\).\\{1,\\}/\\1*/' \"$rc\"; fi"
}

// A value as QSettings writes it to an .ini file
function unescapeValue(text) {
    var t = String(text)
    if (t.length > 1 && t.charAt(0) === "\"" && t.charAt(t.length - 1) === "\"") {
        t = t.slice(1, -1)
    }
    return t.replace(/\\(x[0-9a-fA-F]{1,4}|[\s\S])/g, function (all, what) {
        if (what.length > 1) {
            return String.fromCharCode(parseInt(what.slice(1), 16))
        }
        return what === "n" ? "\n" : what === "t" ? "\t" : what === "r" ? "\r" : what
    })
}

// What step 1 printed -> { dataDir, sections: { name: { key: value } } } or null
function parseConfig(stdout) {
    var lines = String(stdout).split("\n")
    if (lines[0].indexOf("D /") !== 0) {
        return null
    }
    var cfg = { dataDir: lines[0].slice(2).replace(/\/+$/, ""), sections: {} }
    var section = ""
    for (var i = 1; i < lines.length; i++) {
        var line = lines[i].trim()
        if (line.charAt(0) === "[" && line.charAt(line.length - 1) === "]") {
            section = line.slice(1, -1)
            continue
        }
        var eq = line.indexOf("=")
        if (eq <= 0 || section === "__proto__") {
            continue
        }
        if (!Object.prototype.hasOwnProperty.call(cfg.sections, section)) {
            cfg.sections[section] = {}
        }
        cfg.sections[section][line.slice(0, eq).trim()] = unescapeValue(line.slice(eq + 1).trim())
    }
    return cfg
}

function _section(cfg, name) {
    return Object.prototype.hasOwnProperty.call(cfg.sections, name) ? cfg.sections[name] : {}
}

// QSettings writes a group that is really called "General" as [%General]
function driver(cfg) {
    var d = _section(cfg, "%General").Driver || _section(cfg, "General").Driver || ""
    return d === "QMYSQL" || d === "QPSQL" ? d : "QSQLITE"
}

// The shell lines that put a database password in the environment, read by the shell from
// Akonadi's own file so that it never stands on a command line
function _password(cfg, section, variable) {
    if (!_section(cfg, section).Password) {
        return ""
    }
    return variable + "=\"$(awk -v g='[" + section + "]' '$0==g{s=1;next} /^\\[/{s=0} " +
        "s && sub(/^[[:space:]]*Password[[:space:]]*=[[:space:]]*/,\"\"){sub(/^\"/,\"\"); sub(/\"$/,\"\"); " +
        "gsub(/\\\\\"/,\"\\\"\"); gsub(/\\\\\\\\/,\"\\\\\"); print; exit}' " + RC + ")\"; export " + variable + "; "
}

// Runs a database client: its rows go to the output, its complaint decides the code
function _client(run) {
    return "exec 3>&1; if err=$(timeout 30 " + run + " 2>&1 >&3); then echo K; else case \"$err\" in " +
        "*[Cc]onnect*|*[Ss]ocket*) echo 'E notrunning';; *) echo 'E unreadable';; esac; fi"
}

// Step 2: the command that prints "<storage>|<hex>|<collection>" lines, then "K", or
// "E <code>"
function queryCommand(cfg, quote) {
    var d = driver(cfg)
    var section = _section(cfg, d)
    if (d === "QMYSQL") {
        var args = " --no-defaults --batch --skip-column-names --default-character-set=utf8mb4 --connect-timeout=10"
        var socket = /UNIX_SOCKET=([^;]+)/.exec(section.Options || "")
        if (socket) {
            args += " " + quote("--socket=" + socket[1])
        } else {
            if (section.Host) {
                args += " " + quote("--host=" + section.Host)
            }
            if (section.Port) {
                args += " " + quote("--port=" + section.Port)
            }
        }
        if (section.User) {
            args += " " + quote("--user=" + section.User)
        }
        args += " " + quote("--execute=" + SQL.replace("{hex}", "HEX(p.data)")) + " " + quote(section.Name || "akonadi")
        return "c=$(command -v mariadb || command -v mysql); if [ -z \"$c\" ]; then echo 'E noclient'; else " +
            _password(cfg, d, "MYSQL_PWD") + _client("\"$c\"" + args) + "; fi"
    }
    if (d === "QPSQL") {
        var pg = " -X -A -t -w -F '|'"
        var options = [["-h", "Host"], ["-p", "Port"], ["-U", "User"]]
        for (var i = 0; i < options.length; i++) {
            if (section[options[i][1]]) {
                pg += " " + options[i][0] + " " + quote(section[options[i][1]])
            }
        }
        pg += " -d " + quote(section.Name || "akonadi") + " -c " + quote(SQL.replace("{hex}", "upper(encode(p.data, 'hex'))").replace("length(", "octet_length("))
        return "if ! command -v psql >/dev/null 2>&1; then echo 'E noclient'; else PGCLIENTENCODING=UTF8; export PGCLIENTENCODING; " +
            _password(cfg, d, "PGPASSWORD") + _client("psql" + pg) + "; fi"
    }
    var database = section.Name || _section(cfg, "QSQLITE3").Name || cfg.dataDir + "/akonadi/akonadi.db"
    return "db=" + quote(database) + "; if [ ! -f \"$db\" ]; then echo 'E noakonadi'; " +
        "elif ! command -v sqlite3 >/dev/null 2>&1; then echo 'E nosqlite'; " +
        "elif timeout 30 sqlite3 -readonly -batch -bail -noheader -init /dev/null -cmd '.timeout 5000' -separator '|' \"$db\" " +
        quote(SQL.replace("{hex}", "hex(p.data)")) + " 2>/dev/null; then echo K; else echo 'E unreadable'; fi"
}

// What step 2 printed -> { ok, error, rows: [{ storage, hex, collection }] }
function parseRows(stdout) {
    var result = { ok: false, error: "", rows: [] }
    var lines = String(stdout).split("\n")
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim()
        var m = /^([01])[|\t]([0-9A-Fa-f]*)[|\t](\d+)$/.exec(line)
        if (m !== null) {
            result.rows.push({ storage: Number(m[1]), hex: m[2].toUpperCase(), collection: m[3] })
        } else if (line === "K") {
            result.ok = true
        } else if (line.indexOf("E ") === 0) {
            result.error = line.slice(2).trim()
        }
    }
    if (!result.ok && result.error === "") {
        result.error = "unreadable"
    }
    return result
}

// The bytes written as hexadecimal digits, read as UTF-8
function decodeHex(hex) {
    var h = String(hex)
    if (h.length % 2 !== 0 || /[^0-9A-Fa-f]/.test(h)) {
        return null
    }
    try {
        return decodeURIComponent(h.replace(/../g, "%$&"))
    } catch (e) {
        // Not valid UTF-8: keep what is plain ASCII, mark the rest
        return h.replace(/../g, function (pair) {
            var n = parseInt(pair, 16)
            return n < 128 ? String.fromCharCode(n) : "\ufffd"
        })
    }
}

// An entry that is kept in a file of its own: the row holds the name of that file,
// <part id>_r<revision>, and the file is in a folder named after the last two digits
function _externalCall(index, name) {
    var m = /^([0-9]+)_r[0-9]+$/.exec(String(name))
    if (m === null) {
        return ""
    }
    var folder = m[1].length > 1 ? m[1].slice(-2) : "0" + m[1]
    return "e " + index + " " + folder + " " + name + "; "
}

// Step 3: commands that print "X <row> <hex>" for the rows whose text is in a file or
// compressed. None for most people.
function payloadCommands(rows, cfg, quote) {
    var head = "b=" + quote(cfg.dataDir + "/akonadi/file_db_data") + "; " +
        "x() { if command -v xz >/dev/null 2>&1; then xz --memlimit=64MiB -dcf; else cat; fi 2>/dev/null | head -c " + (MAX_PAYLOAD + 1) + " | od -An -v -tx1 | tr -d ' \\n'; }; " +
        "e() { for f in \"$b/$2/$3\" \"$b/$3\"; do if [ -f \"$f\" ]; then printf 'X %s ' \"$1\"; x < \"$f\"; echo; break; fi; done; }; " +
        "z() { printf 'X %s ' \"$1\"; printf %s \"$2\" | basenc --base16 -d 2>/dev/null | x; echo; }; "
    var commands = []
    var body = ""
    for (var i = 0; i < rows.length; i++) {
        var call = ""
        if (rows[i].storage === 1) {
            call = _externalCall(i, decodeHex(rows[i].hex))
        } else if (rows[i].hex.indexOf(XZ_MAGIC) === 0 && rows[i].hex.length < MAX_COMMAND / 2) {
            call = "z " + i + " " + rows[i].hex + "; "
        }
        if (call === "") {
            continue
        }
        if (body !== "" && head.length + body.length + call.length > MAX_COMMAND) {
            commands.push(head + body)
            body = ""
        }
        body += call
    }
    if (body !== "") {
        commands.push(head + body)
    }
    return commands
}

// Adds what one command of step 3 printed to `payloads` ({ row: hex })
function parsePayloads(stdout, payloads) {
    var lines = String(stdout).split("\n")
    for (var i = 0; i < lines.length; i++) {
        var m = /^X (\d+) ([0-9A-Fa-f]*)$/.exec(lines[i].trim())
        if (m !== null) {
            payloads[m[1]] = m[2].toUpperCase()
        }
    }
    return payloads
}

// -> { texts: [iCalendar text of one entry], lists: number of task lists,
// unread: entries that could not be read, at least 1 when there may be more than were
// asked for }
function collect(rows, payloads) {
    var texts = []
    var lists = {}
    var unread = rows.length >= MAX_ROWS ? 1 : 0
    for (var i = 0; i < rows.length; i++) {
        var row = rows[i]
        var hex = row.storage === 1 || row.hex.indexOf(XZ_MAGIC) === 0 ? payloads[i] : row.hex
        if (hex === undefined || hex.length > MAX_PAYLOAD * 2 || hex.indexOf(XZ_MAGIC) === 0) {
            unread++
            continue
        }
        var text = decodeHex(hex)
        if (text === null || text.indexOf("BEGIN:VTODO") < 0) {
            unread++
            continue
        }
        texts.push(text)
        lists["$" + row.collection] = true
    }
    return { texts: texts, lists: Object.keys(lists).length, unread: unread }
}
