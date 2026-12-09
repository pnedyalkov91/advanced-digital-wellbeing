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

// Pure data helpers for the Digital Wellbeing widget.
//
// Nothing in here touches Plasma or QML objects, so the logic can be unit
// tested outside of Plasma. Data shape (one entry per local calendar day):
//
//   { "2026-11-27": { total: 14820.5, apps: { "firefox": { name: "Firefox", secs: 9000.2 } },
//                     hours: { "9": { "firefox": 1800.5 } } } }
// `screen` ({ on, locked, off } seconds) splits the day by what the screen was
// doing: on = unlocked, locked, off = the computer was off, asleep or the
// session was not running (no ticks). Time before tracking began is not counted.
// `hours` (seconds per app for each hour of the day, local time) is kept for
// the last HOURLY_KEEP days; older days keep just the daily totals.
//
// Days older than DAILY_KEEP are folded into one record per month (same shape,
// keyed "YYYY-MM"), so very old history needs far less storage than daily data.
// A day lives either in the daily records or in its month record, never both.
//
// Storage is split by age (see splitArchive): the last RECENT_DAYS days are written
// often, older days are an archive that is only rewritten when it changes.

// Windows that can show up as "active" but are not applications the user uses.
var IGNORED_APPS = [
    "plasmashell",
    "org.kde.plasmashell",
    "krunner",
    "org.kde.krunner",
    "kscreenlocker_greet",
    "org.kde.kscreenlocker_greet",
    "ksmserver-logout-greeter"
]

// Lock detection. KDE's screen locker exposes org.freedesktop.ScreenSaver on
// the session bus (works on X11 and Wayland); fall back to logind's LockedHint.
// busctl prints "b true" / "b false", loginctl prints "yes" / "no".
var LOCK_COMMAND = "busctl --user call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver GetActive 2>/dev/null"
    + " || loginctl show-session \"$XDG_SESSION_ID\" -p LockedHint --value 2>/dev/null"

// Days that keep the per-hour split, so any recent day can be opened down to its
// hours in Reports. As long as the days themselves (a year and a leap day).
var HOURLY_KEEP = 366

// Days kept at full resolution, so every day of the current calendar year can be
// opened from the Year, Month and Week reports.
var DAILY_KEEP = 366

// Days (today included) in the record that is written every few seconds. Older days
// no longer change and are kept in the archive record, which is only rewritten when
// it changes; writing a year of days every ten seconds would be wasteful.
var RECENT_DAYS = 35

// Rolling periods, only used for the app lists (see appsForPeriod). The Reports
// tab uses calendar periods instead (see report).
var PERIODS = {
    today: { days: 1 },
    week: { days: 7 },
    month: { days: 30 },
    year: { months: 12 }
}

// Own-property test, for callers outside this file.
function has(obj, key) {
    return _has(obj, key)
}

function _has(obj, key) {
    return Object.prototype.hasOwnProperty.call(obj, key)
}

function _pad2(n) {
    return n < 10 ? "0" + n : "" + n
}

// Local-time "YYYY-MM-DD" key for a timestamp in milliseconds.
function dateKey(ms) {
    var d = new Date(ms)
    return d.getFullYear() + "-" + _pad2(d.getMonth() + 1) + "-" + _pad2(d.getDate())
}

// "YYYY-MM-DD" -> Date at local midnight.
function parseDateKey(key) {
    var p = String(key).split("-")
    return new Date(parseInt(p[0], 10), parseInt(p[1], 10) - 1, parseInt(p[2], 10))
}

// Calendar arithmetic on a key. Uses the Date(y, m, d) constructor so DST
// transitions can't skip or repeat a day.
function shiftDateKey(key, deltaDays) {
    var d = parseDateKey(key)
    return dateKey(new Date(d.getFullYear(), d.getMonth(), d.getDate() + deltaDays).getTime())
}

// Stable identity for an application: lowercase desktop-file id without the
// ".desktop" suffix. Keeps native and XWayland variants of an app together
// as far as the compositor reports the same id.
function normalizeAppId(id) {
    var s = String(id === undefined || id === null ? "" : id).trim().toLowerCase()
    if (s.length > 8 && s.slice(-8) === ".desktop") {
        s = s.slice(0, -8)
    }
    return s
}

function isIgnored(key) {
    return key === "" || IGNORED_APPS.indexOf(key) !== -1
}

// Parses stored JSON; anything that isn't a plain object becomes an empty store.
function parseStored(text) {
    try {
        var parsed = JSON.parse(text)
        if (parsed !== null && typeof parsed === "object" && !Array.isArray(parsed)) {
            return parsed
        }
    } catch (e) {
        // fall through
    }
    return {}
}

function totalFor(data, day) {
    return _has(data, day) && data[day] ? (data[day].total || 0) : 0
}

// Adds `secs` to an app on a day. Mutates `data`, returns the day's new total.
// `hour` (0-23, optional) also files the time under that hour of the day.
// With `noTotal` the day's total stays as it is: when several applications are
// counted at the same time the total is the time any of them was in use, and
// only the first of them adds to it.
function addUsage(data, day, appKey, appName, secs, hour, noTotal) {
    if (!(secs > 0)) {
        return totalFor(data, day)
    }
    if (!_has(data, day) || !data[day]) {
        data[day] = { total: 0, apps: {} }
    }
    var d = data[day]
    if (!_has(d.apps, appKey)) {
        d.apps[appKey] = { name: appName || appKey, secs: 0 }
    } else if (appName) {
        d.apps[appKey].name = appName
    }
    d.apps[appKey].secs += secs
    if (noTotal !== true) {
        d.total += secs
    }
    if (hour >= 0 && hour <= 23) {
        if (!d.hours || typeof d.hours !== "object") {
            d.hours = {}
        }
        var h = String(Math.floor(hour))
        if (!_has(d.hours, h)) {
            d.hours[h] = {}
        }
        d.hours[h][appKey] = (_has(d.hours[h], appKey) ? d.hours[h][appKey] : 0) + secs
    }
    return d.total
}

// Adds `secs` to the day's total only, with no application (and no hour) to credit:
// for when the applications are not monitored but the screen time is.
// Mutates `data`, returns the day's new total.
function addTotal(data, day, secs) {
    if (!(secs > 0)) {
        return totalFor(data, day)
    }
    if (!_has(data, day) || !data[day]) {
        data[day] = { total: 0, apps: {} }
    }
    data[day].total += secs
    return data[day].total
}

// Drops the per-hour split of days older than `keepDays` (today counts as day
// one). Returns true when anything was dropped.
function pruneHours(days, keepDays, todayKey) {
    var cutoff = shiftDateKey(todayKey, -(Math.max(1, keepDays) - 1))
    var dropped = false
    for (var k in days) {
        if (_has(days, k) && k < cutoff && days[k] && days[k].hours) {
            delete days[k].hours
            dropped = true
        }
    }
    return dropped
}

// Screen state ---------------------------------------------------------------

var SCREEN_KINDS = ["on", "locked", "off"]

// Adds `secs` of screen state `kind` ("on" | "locked" | "off") to a day.
function addScreenTime(data, day, kind, secs) {
    if (!(secs > 0) || SCREEN_KINDS.indexOf(kind) < 0) {
        return
    }
    if (!_has(data, day) || !data[day]) {
        data[day] = { total: 0, apps: {} }
    }
    var rec = data[day]
    if (!rec.screen || typeof rec.screen !== "object") {
        rec.screen = { on: 0, locked: 0, off: 0 }
    }
    rec.screen[kind] = (rec.screen[kind] || 0) + secs
}

// Files the span [startMs, endMs) as "off", split over the local days it covers.
// Spans longer than 400 days are clipped to their last 400 days.
function addOffTime(data, startMs, endMs) {
    if (!(endMs > startMs)) {
        return
    }
    var from = Math.max(startMs, endMs - 400 * 86400000)
    while (from < endMs) {
        var d = new Date(from)
        var next = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1).getTime()
        var to = Math.min(endMs, next)
        addScreenTime(data, dateKey(from), "off", (to - from) / 1000)
        from = to
    }
}

// Adds the screen seconds of one record into `acc` ({ on, locked, off }).
function _addScreen(acc, record) {
    if (record && record.screen) {
        for (var i = 0; i < SCREEN_KINDS.length; i++) {
            acc[SCREEN_KINDS[i]] += record.screen[SCREEN_KINDS[i]] || 0
        }
    }
}

// Screen state totals of a period: { on, locked, off, tracked }, tracked being
// their sum.
function screenForPeriod(days, months, todayKey, period) {
    var p = _period(period)
    var acc = { on: 0, locked: 0, off: 0 }
    var i
    if (p.months) {
        var first = shiftMonthKey(monthKey(todayKey), -(p.months - 1))
        for (var m in months) {
            if (_has(months, m) && m >= first) {
                _addScreen(acc, months[m])
            }
        }
        for (var d in days) {
            if (_has(days, d) && monthKey(d) >= first) {
                _addScreen(acc, days[d])
            }
        }
    } else {
        for (i = 0; i < p.days; i++) {
            var key = shiftDateKey(todayKey, -i)
            if (_has(days, key)) {
                _addScreen(acc, days[key])
            }
        }
    }
    acc.tracked = acc.on + acc.locked + acc.off
    return acc
}

// The day's screen time as the panel and the tooltip show it: the time the screen
// was on (unlocked), which is the "Screen on" figure of the Dashboard. It is more
// than the day's `total` (the time an application was in use), because the screen
// is also on while no application is in front (the desktop, the launcher, ...).
// Without screen data for the day (the screen time is not monitored, or the day was
// recorded before it was) the application total is all there is, so that is used.
function screenTimeToday(days, todayKey) {
    var rec = _has(days, todayKey) ? days[todayKey] : null
    if (rec && rec.screen) {
        var on = rec.screen.on || 0
        if (on + (rec.screen.locked || 0) + (rec.screen.off || 0) > 0) {
            return on
        }
    }
    return totalFor(days, todayKey)
}

// Categories -------------------------------------------------------------------
//
// Apps are grouped by the freedesktop main category in their .desktop file
// (the same groups as the application menu). `categories` maps an app key to a
// category id; apps without an entry count as "other".

// Display order of the ids, with the color and icon each group is drawn with.
var CATEGORY_IDS = ["internet", "multimedia", "development", "games", "graphics",
                    "office", "system", "utilities", "education", "science", "other"]
var CATEGORY_COLORS = {
    internet: "#3b82f6", multimedia: "#ef5350", development: "#ab47bc", games: "#66bb6a",
    graphics: "#ffa726", office: "#26c6da", system: "#8d6e63", utilities: "#ffca28",
    education: "#ec407a", science: "#26a69a", other: "#8a8f98"
}
var CATEGORY_ICONS = {
    internet: "applications-internet", multimedia: "applications-multimedia",
    development: "applications-development", games: "applications-games",
    graphics: "applications-graphics", office: "applications-office",
    system: "applications-system", utilities: "applications-utilities",
    education: "applications-education", science: "applications-science",
    other: "applications-other"
}

// First match wins: an app listed as both Network and Game (Steam) is a game.
var _CATEGORY_RULES = [
    ["games", ["Game"]],
    ["development", ["Development"]],
    ["graphics", ["Graphics"]],
    ["multimedia", ["AudioVideo", "Audio", "Video"]],
    ["office", ["Office"]],
    ["internet", ["Network"]],
    ["education", ["Education"]],
    ["science", ["Science"]],
    ["system", ["System", "Settings"]],
    ["utilities", ["Utility"]]
]

// "Network;WebBrowser;" (the Categories= value of a .desktop file) -> "internet"
function categoryFromDesktop(value) {
    var have = {}
    var parts = String(value || "").split(";")
    for (var i = 0; i < parts.length; i++) {
        have[parts[i].trim()] = true
    }
    for (var r = 0; r < _CATEGORY_RULES.length; r++) {
        for (var j = 0; j < _CATEGORY_RULES[r][1].length; j++) {
            if (_has(have, _CATEGORY_RULES[r][1][j])) {
                return _CATEGORY_RULES[r][0]
            }
        }
    }
    return "other"
}

function categoryOf(categories, appKey) {
    return categories && _has(categories, appKey) ? categories[appKey] : "other"
}

// Shell that puts the folders holding .desktop files into $1, $2, ...: the user's
// (~/.local/share), the system's (XDG_DATA_DIRS, usually /usr/share) and the
// Flatpak and Snap ones. Each has an "applications" folder inside, and earlier
// folders come first, so the user's own launcher wins over the system's.
var _DESKTOP_DIRS = "IFS=:; set -- \"${XDG_DATA_HOME:-$HOME/.local/share}\" ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    + " /var/lib/flatpak/exports/share \"$HOME/.local/share/flatpak/exports/share\" /var/lib/snapd/desktop; unset IFS; "

// Shell command that prints "<appKey><TAB><Categories= value>" for each key, or
// "<appKey><TAB>?" when no .desktop file is found. Keys must look like desktop
// file ids; others are left out, so nothing odd ever reaches the shell.
function categoryLookupCommand(keys) {
    var ids = []
    for (var i = 0; i < keys.length; i++) {
        if (/^[a-z0-9][a-z0-9._+-]*$/.test(keys[i])) {
            ids.push(keys[i])
        }
    }
    if (ids.length === 0) {
        return ""
    }
    return _DESKTOP_DIRS + "for id in " + ids.join(" ") + "; do f=; "
        + "for d; do f=$(find \"$d/applications\" -maxdepth 2 -iname \"$id.desktop\" 2>/dev/null | head -n 1); [ -n \"$f\" ] && break; done; "
        + "if [ -n \"$f\" ]; then printf '%s\\t%s\\n' \"$id\" \"$(grep -m1 '^Categories=' \"$f\" | cut -d= -f2-)\"; "
        + "else printf '%s\\t?\\n' \"$id\"; fi; done"
}

// Output of categoryLookupCommand -> { appKey: categoryId } for the apps whose
// .desktop file was found; the others are left out.
function parseCategoryOutput(stdout) {
    var out = {}
    var lines = String(stdout || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
        var tab = lines[i].indexOf("\t")
        if (tab > 0 && lines[i].slice(tab + 1) !== "?") {
            out[lines[i].slice(0, tab)] = categoryFromDesktop(lines[i].slice(tab + 1))
        }
    }
    return out
}

// Installed applications ---------------------------------------------------------
//
// The timer editor offers every application that has a launcher (.desktop file),
// not only those already used. An application's key is the same as everywhere
// else: its desktop-file id, lowercase, without ".desktop" (see normalizeAppId).

// awk program: for each .desktop file prints
// "<path><TAB><Name><TAB><Icon><TAB><first word of Exec>", leaving out launchers
// that are hidden or are not applications. Name is the one in the user's
// language when the file has it (-v l1=de_DE -v l2=de), else the plain one.
var _DESKTOP_AWK = "function flush() {"
    + " if (f != \"\" && found == 1 && type == \"Application\" && nd != \"true\" && hid != \"true\") {"
    + " name = (n1 != \"\") ? n1 : (n2 != \"\") ? n2 : n0;"
    + " if (name != \"\") print f \"\\t\" name \"\\t\" icon \"\\t\" ex } } "
    + "FNR == 1 { flush(); f = FILENAME; n0 = \"\"; n1 = \"\"; n2 = \"\"; icon = \"\"; ex = \"\"; nd = \"\"; hid = \"\"; type = \"\"; ok = 0; found = 0 } "
    + "{ sub(/\\r$/, \"\") } "
    + "/^\\[/ { ok = ($0 == \"[Desktop Entry]\"); if (ok == 1) found = 1; next } "
    + "ok == 1 { i = index($0, \"=\"); if (i == 0) next; k = substr($0, 1, i - 1); v = substr($0, i + 1); "
    + "if (k == \"Name\") n0 = v; "
    + "else if (l1 != \"\" && k == \"Name[\" l1 \"]\") n1 = v; "
    + "else if (l2 != \"\" && k == \"Name[\" l2 \"]\") n2 = v; "
    + "else if (k == \"Icon\") icon = v; "
    + "else if (k == \"Type\") type = v; "
    + "else if (k == \"NoDisplay\") nd = v; "
    + "else if (k == \"Hidden\") hid = v; "
    + "else if (k == \"Exec\") { m = split(v, a, \" \"); j = 1; while (j <= m && (a[j] == \"env\" || a[j] ~ /^[A-Za-z_][A-Za-z0-9_]*=/)) j++; ex = a[j]; gsub(/\"/, \"\", ex) } } "
    + "END { flush() }"

// Shell setup for the user's language, for _DESKTOP_AWK: l1 = "de_DE", l2 = "de"
// (both empty for the C locale).
var _LANG_SETUP = "loc=\"${LANGUAGE%%:*}\"; [ -n \"$loc\" ] || loc=\"${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}\"; "
    + "loc=\"${loc%%.*}\"; loc=\"${loc%%@*}\"; l1=\"$loc\"; l2=\"${loc%%_*}\"; "
    + "case \"$loc\" in C|POSIX) l1=; l2=;; esac; "

// Shell command that lists every installed application (see above), one per line.
function installedAppsCommand() {
    return _DESKTOP_DIRS + _LANG_SETUP
        + "for d; do [ -d \"$d/applications\" ] && find -L \"$d/applications\" -name '*.desktop'"
        + " -exec awk -v l1=\"$l1\" -v l2=\"$l2\" '" + _DESKTOP_AWK + "' {} + 2>/dev/null; done; true"
}

// Single-quotes a value for the shell.
function shellQuote(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'"
}

// Shell command that prints the same line for one .desktop file chosen by hand.
function desktopFileCommand(path) {
    return _LANG_SETUP + "awk -v l1=\"$l1\" -v l2=\"$l2\" '" + _DESKTOP_AWK + "' " + shellQuote(path) + " 2>/dev/null; true"
}

function _baseName(path) {
    var s = String(path || "")
    while (s.length > 1 && s.charAt(s.length - 1) === "/") {
        s = s.slice(0, -1)
    }
    return s.slice(s.lastIndexOf("/") + 1)
}

// An icon is a theme name or an absolute path; the UI wants a name or a URL.
function _iconSource(icon) {
    var s = String(icon || "")
    if (s === "") {
        return "application-x-executable"
    }
    return s.charAt(0) === "/" ? "file://" + s : s
}

// Output of installedAppsCommand / desktopFileCommand ->
// [{ key, name, icon, exec }] sorted by name, one per key (the first one wins).
function parseInstalledApps(stdout) {
    var seen = {}
    var out = []
    var lines = String(stdout || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
        var f = lines[i].split("\t")
        if (f.length < 2) {
            continue
        }
        var base = _baseName(f[0])
        if (base.length <= 8 || base.slice(-8).toLowerCase() !== ".desktop") {
            continue
        }
        var key = normalizeAppId(base)
        if (isIgnored(key) || _has(seen, key) || String(f[1]).trim() === "") {
            continue
        }
        seen[key] = true
        out.push({
            key: key,
            name: String(f[1]).trim(),
            icon: _iconSource(f[2]),
            exec: _baseName(f.length > 3 ? f[3] : "").toLowerCase()
        })
    }
    return out.sort(_byName)
}

function _byName(a, b) {
    var x = a.name.toLowerCase()
    var y = b.name.toLowerCase()
    return x < y ? -1 : x > y ? 1 : (a.key < b.key ? -1 : a.key > b.key ? 1 : 0)
}

// Installed applications plus the ones only seen in the history (an AppImage or a
// program without a launcher): [{ key, name, icon, installed }] sorted by name.
function mergeApps(installed, seen) {
    var have = {}
    var out = []
    for (var i = 0; i < installed.length; i++) {
        have[installed[i].key] = true
        out.push({ key: installed[i].key, name: installed[i].name, icon: installed[i].icon, installed: true })
    }
    for (var j = 0; j < seen.length; j++) {
        if (!_has(have, seen[j].key)) {
            have[seen[j].key] = true
            out.push({ key: seen[j].key, name: seen[j].name || seen[j].key, icon: seen[j].icon || "application-x-executable", installed: false })
        }
    }
    return out.sort(_byName)
}

// The entries whose name or key contains every word of the query.
function filterApps(apps, query) {
    var words = String(query || "").toLowerCase().split(/\s+/).filter(function (w) { return w !== "" })
    if (words.length === 0) {
        return apps
    }
    return apps.filter(function (a) {
        var hay = a.name.toLowerCase() + " " + a.key
        return words.every(function (w) { return hay.indexOf(w) !== -1 })
    })
}

// Programs that only start another one, so their name says nothing about the
// application (a launcher with Exec=flatpak run ... must not match "flatpak").
var _GENERIC_EXECS = ["flatpak", "snap", "env", "sh", "bash", "dash", "python", "python3", "java",
    "xdg-open", "gtk-launch", "kioclient", "kioclient5", "kde-open", "konsole", "xterm", "gnome-terminal"]

// An application chosen by hand: a program file (/usr/bin/foo, ~/bin/Foo.AppImage)
// -> { key, name, icon, matched }. When an installed application is started by
// that program (and only one) it is used instead (/usr/bin/firefox -> Firefox),
// because windows are recorded under the launcher's id; otherwise the file name
// is the key.
function appFromProgram(path, installed) {
    var base = _baseName(path)
    var lower = base.toLowerCase()
    if (lower !== "" && _GENERIC_EXECS.indexOf(lower) === -1) {
        var found = installed.filter(function (a) { return a.exec === lower })
        // Several launchers can start the same program (LibreOffice Calc, Writer,
        // ... all run "libreoffice"); then there is no telling which is meant.
        if (found.length === 1) {
            return { key: found[0].key, name: found[0].name, icon: found[0].icon, matched: true }
        }
    }
    return { key: normalizeAppId(base.replace(/\.appimage$/i, "")), name: base, icon: "application-x-executable", matched: false }
}

// What is counted ----------------------------------------------------------------

// The ways applications are counted (setting "countMode"):
//   focused  the application in front (the default)
//   visible  every application with a window that is not minimized, on the
//            current virtual desktop and activity
//   audio    the application in front, and any application playing sound
//   all      every application with a window, minimized or not
var COUNT_MODES = ["focused", "visible", "audio", "all"]

function normalizeCountMode(mode) {
    return COUNT_MODES.indexOf(mode) >= 0 ? mode : "focused"
}

// Lists the streams that applications play to the sound server (PulseAudio and
// PipeWire alike). LC_ALL=C because the labels are translated otherwise.
var AUDIO_COMMAND = "LC_ALL=C pactl list sink-inputs 2>/dev/null"

// Output of AUDIO_COMMAND -> the streams that are playing (not paused):
// [{ pid, binary, name }]
function parseSinkInputs(stdout) {
    var out = []
    var cur = null
    var lines = String(stdout || "").split("\n")
    var flush = function () {
        if (cur !== null && cur.corked === false && (cur.binary !== "" || cur.name !== "")) {
            out.push({ pid: cur.pid, binary: cur.binary, name: cur.name })
        }
    }
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i]
        if (/^Sink Input #/.test(line)) {
            flush()
            cur = { corked: null, pid: -1, binary: "", name: "" }
            continue
        }
        if (cur === null) {
            continue
        }
        var m = /^\s*Corked:\s*(yes|no)\s*$/.exec(line)
        if (m) {
            cur.corked = m[1] === "yes"
            continue
        }
        m = /^\s*([A-Za-z.\-_]+)\s*=\s*"(.*)"\s*$/.exec(line)
        if (m) {
            if (m[1] === "application.process.id") {
                cur.pid = parseInt(m[2], 10)
            } else if (m[1] === "application.process.binary") {
                cur.binary = m[2].toLowerCase()
            } else if (m[1] === "application.name") {
                cur.name = m[2]
            }
        }
    }
    flush()
    return out
}

// The applications behind the playing streams. `windows` are the open windows,
// [{ key, name, pid }]; a stream belongs to a window of the same process, or whose
// application id ends in the stream's program name (org.mozilla.firefox <-
// firefox). Without a window (a player in the tray) the program name is the key.
function audioApps(streams, windows) {
    var out = []
    var seen = {}
    for (var i = 0; i < streams.length; i++) {
        var s = streams[i]
        var hit = null
        for (var j = 0; j < windows.length && hit === null; j++) {
            var w = windows[j]
            var last = w.key.slice(w.key.lastIndexOf(".") + 1)
            if ((s.pid > 0 && w.pid === s.pid) || (s.binary !== "" && (w.key === s.binary || last === s.binary))
                    || (s.name !== "" && String(w.name).toLowerCase() === s.name.toLowerCase())) {
                hit = w
            }
        }
        var key = hit !== null ? hit.key : normalizeAppId(s.binary || s.name)
        if (isIgnored(key) || _has(seen, key)) {
            continue
        }
        seen[key] = true
        out.push({ key: key, name: hit !== null ? hit.name : (s.name || key) })
    }
    return out
}

// Timers -------------------------------------------------------------------------
//
// A timer is a daily limit on one application or one category:
//   { id, kind: "app" | "category", target: appKey | categoryId, name, limitSecs,
//     schedule, baseSecs, baseDay }
// `name` is the display name of an app (categories are named by the UI).
// It starts again every day at midnight.
//
// A timer only counts what happens after it was set: baseSecs is what its target
// had already used on baseDay (the day it was saved) and is taken off that day's
// usage. From the next day on the whole day counts.
//
// A timer can have a schedule (see "Schedules" below). It then has no amount of
// time: it runs on the schedule's days and ends at the schedule's end time, and
// notifies shortly before that and when it arrives (see scheduleStatus()).
// limitSecs of such a timer is just the length of the window.

var MIN_TIMER_SECS = 60

// Stored JSON -> clean list of timers; anything malformed is dropped.
function parseTimers(text) {
    var list
    try {
        list = JSON.parse(text)
    } catch (e) {
        return []
    }
    if (!Array.isArray(list)) {
        return []
    }
    var out = []
    var seen = {}
    for (var i = 0; i < list.length; i++) {
        var t = list[i]
        if (t && typeof t === "object" && typeof t.id === "string" && t.id !== ""
                && (t.kind === "app" || t.kind === "category")
                && typeof t.target === "string" && t.target !== ""
                && t.limitSecs >= MIN_TIMER_SECS && !_has(seen, t.kind + ":" + t.target)) {
            seen[t.kind + ":" + t.target] = true
            out.push({ id: t.id, kind: t.kind, target: t.target,
                       name: typeof t.name === "string" ? t.name : t.target,
                       limitSecs: Math.floor(t.limitSecs),
                       schedule: normalizeSchedule(t.schedule),
                       baseSecs: t.baseSecs > 0 ? Number(t.baseSecs) : 0,
                       baseDay: typeof t.baseDay === "string" ? t.baseDay : "" })
        }
    }
    return out
}

function newTimerId() {
    return Date.now().toString(36) + Math.floor(Math.random() * 46656).toString(36)
}

// Returns `list` with `timer` added, or replacing the timer for the same target.
// The list passed in is not modified.
function withTimer(list, timer) {
    var out = []
    var replaced = false
    for (var i = 0; i < list.length; i++) {
        if (list[i].kind === timer.kind && list[i].target === timer.target || list[i].id === timer.id) {
            if (!replaced) {
                out.push(timer)
                replaced = true
            }
        } else {
            out.push(list[i])
        }
    }
    if (!replaced) {
        out.push(timer)
    }
    return out
}

function withoutTimer(list, id) {
    return list.filter(function (t) {
        return t.id !== id
    })
}

// Schedules ----------------------------------------------------------------------
//
// A schedule says when a timer (or the screen goal) is active:
//   { days: [0..6], fromHour: 0..23, toHour: 1..24 }
// days are weekdays as Date.getDay() numbers (0 = Sunday); the window runs from
// fromHour:00 up to toHour:00 on the same day. null means "always" (every day,
// all day). Usage is recorded per hour, so the window is whole hours.

// Anything -> a clean schedule, or null when it is missing, malformed or covers
// every hour of every day (which is the same as no schedule).
function normalizeSchedule(value) {
    var v = value
    if (typeof v === "string") {
        if (v === "") {
            return null
        }
        try {
            v = JSON.parse(v)
        } catch (e) {
            return null
        }
    }
    // `days` is checked as "list-like", not with Array.isArray(): a schedule that
    // came back through a Repeater's modelData (the timer cards) holds its days
    // as a QML list wrapper, for which Array.isArray() is false. Rejecting it
    // made the editor forget the saved schedule when a timer was edited.
    if (!v || typeof v !== "object" || !v.days || typeof v.days === "string"
            || typeof v.days.length !== "number") {
        return null
    }
    var seen = {}
    var days = []
    for (var i = 0; i < v.days.length; i++) {
        var d = Math.floor(Number(v.days[i]))
        if (d >= 0 && d <= 6 && !_has(seen, d)) {
            seen[d] = true
            days.push(d)
        }
    }
    days.sort(function (a, b) {
        return a - b
    })
    var from = Math.floor(Number(v.fromHour))
    var to = Math.floor(Number(v.toHour))
    if (days.length === 0 || !(from >= 0 && from <= 23) || !(to >= 1 && to <= 24) || to <= from) {
        return null
    }
    if (days.length === 7 && from === 0 && to === 24) {
        return null
    }
    return { days: days, fromHour: from, toHour: to }
}

// True when the schedule allows `date` (a Date): right weekday, inside the hours.
function scheduleActiveAt(schedule, date) {
    if (!schedule) {
        return true
    }
    if (schedule.days.indexOf(date.getDay()) < 0) {
        return false
    }
    var minutes = date.getHours() * 60 + date.getMinutes()
    return minutes >= schedule.fromHour * 60 && minutes < schedule.toHour * 60
}

// The next Date after `date` at which the schedule starts, or null (no schedule).
function scheduleNext(schedule, date) {
    if (!schedule) {
        return null
    }
    for (var offset = 0; offset <= 7; offset++) {
        var start = new Date(date.getFullYear(), date.getMonth(), date.getDate() + offset, schedule.fromHour, 0, 0)
        if (schedule.days.indexOf(start.getDay()) >= 0 && start.getTime() > date.getTime()) {
            return start
        }
    }
    return null
}

// How long after its end time a window still counts as "just ended", so the
// "time is up" notification is sent even if the clock is checked a little late.
var SCHEDULE_END_GRACE_SECS = 300

// Where a schedule stands right now, in the same shape as timerStatus():
//   { used, limit, remaining, fraction (0..1), level, active }
// While the window is open, `used` is how long it has run, `limit` its length and
// `remaining` the time to its end time. level: "warn" when `warnSecs` or less is
// left (never for windows no longer than warnSecs), "over" for a short while after
// the end time (so it can be notified), otherwise "ok".
function scheduleStatus(schedule, now, warnSecs) {
    var windowSecs = (schedule.toHour - schedule.fromHour) * 3600
    var status = { used: 0, limit: windowSecs, remaining: 0, fraction: 0, level: "ok", active: false }
    if (scheduleActiveAt(schedule, now)) {
        var end = new Date(now.getFullYear(), now.getMonth(), now.getDate(), schedule.toHour, 0, 0)
        status.active = true
        status.remaining = Math.max(0, Math.round((end.getTime() - now.getTime()) / 1000))
        status.used = windowSecs - status.remaining
        status.fraction = Math.min(1, Math.max(0, status.used / windowSecs))
        if (warnSecs > 0 && windowSecs > warnSecs && status.remaining <= warnSecs) {
            status.level = "warn"
        }
        return status
    }
    // An end time of 24:00 is midnight, which already belongs to the next day
    for (var offset = 0; offset >= -1; offset--) {
        var day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + offset)
        if (schedule.days.indexOf(day.getDay()) < 0) {
            continue
        }
        var ended = new Date(day.getFullYear(), day.getMonth(), day.getDate(), schedule.toHour, 0, 0)
        var since = (now.getTime() - ended.getTime()) / 1000
        if (since >= 0 && since <= SCHEDULE_END_GRACE_SECS) {
            status.level = "over"
            status.fraction = 1
            status.used = windowSecs
            return status
        }
    }
    return status
}

// Seconds used inside the schedule's hours on a day: for a { kind, target } scope
// ("app", "category" or "all" for everything).
function _hoursUsed(day, categories, scope, schedule) {
    if (!day || !day.hours || typeof day.hours !== "object") {
        return 0
    }
    var sum = 0
    for (var h = schedule.fromHour; h < schedule.toHour; h++) {
        var slot = _has(day.hours, String(h)) ? day.hours[String(h)] : null
        if (!slot) {
            continue
        }
        for (var key in slot) {
            if (!_has(slot, key)) {
                continue
            }
            if (scope.kind === "app" && key !== scope.target) {
                continue
            }
            if (scope.kind === "category" && categoryOf(categories, key) !== scope.target) {
                continue
            }
            sum += slot[key] || 0
        }
    }
    return sum
}

// Seconds a timer's target was used on `day` ({ total, apps } or null).
function _targetUsed(day, categories, timer) {
    if (!day || !day.apps) {
        return 0
    }
    if (timer.kind === "app") {
        return _has(day.apps, timer.target) ? day.apps[timer.target].secs || 0 : 0
    }
    var sum = 0
    for (var key in day.apps) {
        if (_has(day.apps, key) && categoryOf(categories, key) === timer.target) {
            sum += day.apps[key].secs || 0
        }
    }
    return sum
}

// Usage of a scope on `day` (which is today, `todayKey`): the whole day, or only
// what falls in the schedule when there is one (nothing on days it is off).
function _scopeUsed(day, categories, scope, schedule, todayKey) {
    if (!schedule) {
        return scope.kind === "all" ? (day && day.total ? day.total : 0) : _targetUsed(day, categories, scope)
    }
    if (todayKey && schedule.days.indexOf(parseDateKey(todayKey).getDay()) < 0) {
        return 0
    }
    return _hoursUsed(day, categories, scope, schedule)
}

// Seconds a timer counts on `day`. With `todayKey` (the day being measured),
// the schedule's weekdays apply and only what came after the timer was set
// counts (see the baseline above); without it, the whole day / all scheduled hours.
function timerUsed(day, categories, timer, todayKey) {
    var used = _scopeUsed(day, categories, timer, timer.schedule || null, todayKey)
    if (todayKey !== undefined && timer.baseDay === todayKey) {
        used = Math.max(0, used - (timer.baseSecs || 0))
    }
    return used
}

// A copy of `timer` that starts counting from now: its baseline is what it
// would have counted so far today.
function freshTimer(timer, day, categories, todayKey) {
    var t = {
        id: timer.id, kind: timer.kind, target: timer.target, name: timer.name,
        limitSecs: timer.limitSecs, schedule: normalizeSchedule(timer.schedule),
        baseSecs: 0, baseDay: ""
    }
    t.baseSecs = timerUsed(day, categories, t, todayKey)
    t.baseDay = todayKey
    return t
}

// True when two timers are the same limit on the same target with the same
// schedule (their display name and baseline do not matter).
function sameTimerDefinition(a, b) {
    return a.kind === b.kind && a.target === b.target && a.limitSecs === b.limitSecs
        && JSON.stringify(normalizeSchedule(a.schedule)) === JSON.stringify(normalizeSchedule(b.schedule))
}

// Where a timer stands:
//   { used, limit, remaining, fraction (0..1), level }
// level: "over" once the limit is reached, "warn" when `warnSecs` or less is left
// (never for timers no longer than warnSecs), else "ok".
function timerStatus(timer, used, warnSecs) {
    var remaining = Math.max(0, timer.limitSecs - used)
    var level = "ok"
    if (used >= timer.limitSecs) {
        level = "over"
    } else if (warnSecs > 0 && timer.limitSecs > warnSecs && remaining <= warnSecs) {
        level = "warn"
    }
    return { used: used, limit: timer.limitSecs, remaining: remaining,
             fraction: Math.min(1, used / timer.limitSecs), level: level }
}

// Which notifications are due for a timer, given what was already sent today.
//   sent:  { day, warned, reached } or undefined
//   Returns { notify: null | "warn" | "over", sent: <new state> }
// Each notification is sent once per day; "over" also counts as warned.
function timerDue(status, sent, todayKey) {
    var s = sent && sent.day === todayKey ? { day: todayKey, warned: !!sent.warned, reached: !!sent.reached }
                                          : { day: todayKey, warned: false, reached: false }
    var notify = null
    if (status.level === "over" && !s.reached) {
        notify = "over"
        s.reached = true
        s.warned = true
    } else if (status.level === "warn" && !s.warned) {
        notify = "warn"
        s.warned = true
    }
    return { notify: notify, sent: s }
}

// Screen goal --------------------------------------------------------------------
//
// One daily limit on the day's screen time, 0 = no goal. The screen time is the time
// the screen was on (see screenTimeToday), the same figure as "Screen on" in the
// Dashboard, not just the time in applications. It can have a schedule too. It works
// like a timer without a target: use timerStatus() and timerDue() with
// { limitSecs: goal } to get its progress and notifications.

// Stored value -> goal in seconds; anything below the minimum means "no goal".
function parseGoal(value) {
    var n = Math.floor(Number(value))
    return n >= MIN_TIMER_SECS ? n : 0
}

// Like timers, the goal only counts what happens after it was set: baseSecs is
// what it counted when it was saved, on baseDay, and is taken off that day. A
// schedule (or null) limits it to its days and hours. The screen state is not kept
// per hour, so a scheduled goal still counts the application time of its hours; what
// that counts is not shown, a scheduled goal runs until its end time.
function goalUsed(days, todayKey, baseSecs, baseDay, schedule) {
    var total
    if (schedule) {
        var day = _has(days, todayKey) ? days[todayKey] : null
        total = _scopeUsed(day, null, { kind: "all", target: "" }, schedule, todayKey)
    } else {
        total = screenTimeToday(days, todayKey)
    }
    return baseDay === todayKey ? Math.max(0, total - (baseSecs || 0)) : total
}

// Where the goal stands, same shape as timerStatus().
function goalStatus(goalSecs, used, warnSecs) {
    return timerStatus({ limitSecs: goalSecs }, used, warnSecs)
}

// Apps seen in the recorded history, for choosing a timer target: [{ key, name }],
// sorted by name.
function knownApps(days, months) {
    var names = {}
    var order = []
    var collect = function (data) {
        for (var k in data) {
            if (_has(data, k) && data[k] && data[k].apps) {
                for (var appKey in data[k].apps) {
                    if (_has(data[k].apps, appKey)) {
                        if (!_has(names, appKey)) {
                            order.push(appKey)
                        }
                        names[appKey] = data[k].apps[appKey].name || appKey
                    }
                }
            }
        }
    }
    collect(months)
    collect(days)
    return order.map(function (key) {
        return { key: key, name: names[key] }
    }).sort(function (a, b) {
        var x = a.name.toLowerCase()
        var y = b.name.toLowerCase()
        return x < y ? -1 : (x > y ? 1 : (a.key < b.key ? -1 : 1))
    })
}

// Month helpers ("YYYY-MM") --------------------------------------------------

function monthKey(day) {
    return String(day).slice(0, 7)
}

// Calendar arithmetic on a month key.
function shiftMonthKey(key, deltaMonths) {
    var p = String(key).split("-")
    var d = new Date(parseInt(p[0], 10), parseInt(p[1], 10) - 1 + deltaMonths, 1)
    return d.getFullYear() + "-" + _pad2(d.getMonth() + 1)
}

// "YYYY-MM" -> Date at the first of that month, local midnight.
function parseMonthKey(key) {
    var p = String(key).split("-")
    return new Date(parseInt(p[0], 10), parseInt(p[1], 10) - 1, 1)
}

// Folding and pruning -------------------------------------------------------

// Adds record `src` ({ total, apps }) into `target[key]`. Mutates `target`.
function mergeRecord(target, key, src) {
    if (!src) {
        return
    }
    if (src.apps) {
        for (var appKey in src.apps) {
            if (_has(src.apps, appKey)) {
                addUsage(target, key, appKey, src.apps[appKey].name, src.apps[appKey].secs || 0)
            }
        }
    }
    if (src.screen) {
        for (var i = 0; i < SCREEN_KINDS.length; i++) {
            addScreenTime(target, key, SCREEN_KINDS[i], src.screen[SCREEN_KINDS[i]] || 0)
        }
    }
}

// Moves days older than `keepDays` (today counts as day one) out of `days` and
// into the month records in `months`. Returns true when anything moved.
function foldOldDays(days, months, keepDays, todayKey) {
    var cutoff = shiftDateKey(todayKey, -(Math.max(1, keepDays) - 1))
    var moved = false
    for (var k in days) {
        if (_has(days, k) && k < cutoff) {
            mergeRecord(months, monthKey(k), days[k])
            delete days[k]
            moved = true
        }
    }
    return moved
}

// Drops month records older than `retentionMonths` (this month counts as one).
// Returns true when anything was dropped.
function pruneMonths(months, retentionMonths, todayKey) {
    var cutoff = shiftMonthKey(monthKey(todayKey), -(Math.max(1, retentionMonths) - 1))
    var dropped = false
    for (var k in months) {
        if (_has(months, k) && k < cutoff) {
            delete months[k]
            dropped = true
        }
    }
    return dropped
}

// Splits the day records by age for storage: `recent` holds the last RECENT_DAYS days
// (today included), which change all the time, `archive` the older ones, which do not.
function splitArchive(days, todayKey) {
    var cutoff = shiftDateKey(todayKey, -(RECENT_DAYS - 1))
    var recent = {}
    var archive = {}
    for (var k in days) {
        if (_has(days, k)) {
            if (k < cutoff) {
                archive[k] = days[k]
            } else {
                recent[k] = days[k]
            }
        }
    }
    return { recent: recent, archive: archive, cutoff: cutoff }
}

// Reports ---------------------------------------------------------------------

// Adds the apps of one record into the running sums used by the report helpers.
function _accumulate(sums, order, record) {
    if (!record || !record.apps) {
        return
    }
    for (var appKey in record.apps) {
        if (!_has(record.apps, appKey)) {
            continue
        }
        if (!_has(sums, appKey)) {
            sums[appKey] = { key: appKey, name: record.apps[appKey].name || appKey, secs: 0 }
            order.push(appKey)
        }
        sums[appKey].secs += record.apps[appKey].secs || 0
    }
}

// Sorted list (biggest first, apps under one second dropped) with `fraction`
// relative to the biggest app, for progress bars.
function _finishApps(sums, order) {
    var list = []
    for (var j = 0; j < order.length; j++) {
        if (sums[order[j]].secs >= 1) {
            list.push(sums[order[j]])
        }
    }
    // Ties are ordered by key so equal apps never swap places between refreshes.
    list.sort(function (a, b) {
        return (b.secs - a.secs) || (a.key < b.key ? -1 : (a.key > b.key ? 1 : 0))
    })
    var max = list.length > 0 ? list[0].secs : 0
    for (var n = 0; n < list.length; n++) {
        list[n].fraction = max > 0 ? list[n].secs / max : 0
    }
    return list
}

// Oldest -> newest list of { day, secs } ending on todayKey.
function dailyTotals(days, todayKey, count) {
    var out = []
    for (var i = count - 1; i >= 0; i--) {
        var key = shiftDateKey(todayKey, -i)
        out.push({ day: key, secs: totalFor(days, key) })
    }
    return out
}

// Oldest -> newest list of { month, secs } for the `count` calendar months
// ending with todayKey's month. A month's total is its folded record plus any
// of its days still held at full resolution.
function monthlyTotals(days, months, todayKey, count) {
    var first = shiftMonthKey(monthKey(todayKey), -(count - 1))
    var sums = {}
    var out = []
    for (var i = 0; i < count; i++) {
        var key = shiftMonthKey(first, i)
        sums[key] = out.length
        out.push({ month: key, secs: totalFor(months, key) })
    }
    for (var day in days) {
        if (_has(days, day) && days[day] && _has(sums, monthKey(day))) {
            out[sums[monthKey(day)]].secs += days[day].total || 0
        }
    }
    return out
}

// Per-app usage summed over the last `count` days (today included).
function appsForRange(days, todayKey, count) {
    var sums = {}
    var order = []
    for (var i = 0; i < count; i++) {
        var key = shiftDateKey(todayKey, -i)
        if (_has(days, key)) {
            _accumulate(sums, order, days[key])
        }
    }
    return _finishApps(sums, order)
}

// Per-app usage summed over the last `count` calendar months.
function appsForMonths(days, months, todayKey, count) {
    var first = shiftMonthKey(monthKey(todayKey), -(count - 1))
    var sums = {}
    var order = []
    for (var m in months) {
        if (_has(months, m) && m >= first) {
            _accumulate(sums, order, months[m])
        }
    }
    for (var d in days) {
        if (_has(days, d) && monthKey(d) >= first) {
            _accumulate(sums, order, days[d])
        }
    }
    return _finishApps(sums, order)
}

function _period(period) {
    return _has(PERIODS, period) ? PERIODS[period] : PERIODS.today
}

// Apps for a period name ("today", "week", "month", "year").
function appsForPeriod(days, months, todayKey, period) {
    var p = _period(period)
    return p.months ? appsForMonths(days, months, todayKey, p.months)
                    : appsForRange(days, todayKey, p.days)
}

// Adds the per-category seconds of one record into `map` ({ categoryId: secs }).
function _addParts(map, record, categories) {
    if (!record || !record.apps) {
        return
    }
    for (var appKey in record.apps) {
        if (_has(record.apps, appKey)) {
            var id = categoryOf(categories, appKey)
            map[id] = (_has(map, id) ? map[id] : 0) + (record.apps[appKey].secs || 0)
        }
    }
}

// The categories of one day's record, longest first: [{ id, secs }]. `record` is a
// day of the records (or null).
function categoriesForDay(record, categories) {
    var map = {}
    _addParts(map, record, categories)
    var list = []
    for (var id in map) {
        if (_has(map, id) && map[id] > 0) {
            list.push({ id: id, secs: map[id] })
        }
    }
    list.sort(function (a, b) {
        return b.secs - a.secs
    })
    return list
}

// Calendar periods -------------------------------------------------------------
//
// The Reports tab shows whole calendar units around an anchor day: a day (24 hours),
// a week (Monday to Sunday, 7 days), a month (its weeks) or a year (its 12 months, or
// its weeks). Weeks are ISO 8601 weeks: they start on Monday, and week 1 is the
// week with the year's first Thursday.

// Monday of the week that contains `key`.
function weekStartKey(key) {
    var d = parseDateKey(key)
    return dateKey(new Date(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7).getTime())
}

function _utcDay(y, m, d) {
    return Math.round(Date.UTC(y, m, d) / 86400000)
}

// ISO week of a day: { year, week }. The year can differ from the day's own at
// the turn of the year (1 Jan 2027 is in week 53 of 2026).
function isoWeek(key) {
    var d = parseDateKey(key)
    var thursday = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 3 - (d.getDay() + 6) % 7)
    var year = thursday.getFullYear()
    var jan4 = new Date(year, 0, 4)
    var firstMonday = _utcDay(year, 0, 4 - (jan4.getDay() + 6) % 7)
    var week = 1 + Math.floor((_utcDay(year, thursday.getMonth(), thursday.getDate()) - firstMonday) / 7)
    return { year: year, week: week }
}

// Last day of the month that contains `key`.
function monthEndKey(key) {
    var d = parseDateKey(key)
    return dateKey(new Date(d.getFullYear(), d.getMonth() + 1, 0).getTime())
}

// `key` moved by whole months; a day that the month does not have (31st, 29th)
// becomes its last day.
function shiftDateByMonths(key, deltaMonths) {
    var d = parseDateKey(key)
    var target = new Date(d.getFullYear(), d.getMonth() + deltaMonths, 1)
    var last = new Date(target.getFullYear(), target.getMonth() + 1, 0).getDate()
    return dateKey(new Date(target.getFullYear(), target.getMonth(), Math.min(d.getDate(), last)).getTime())
}

// First and last day (inclusive keys) of the calendar period around `anchor`.
// `period` is "today" (one day), "week", "month" or "year".
function periodRange(period, anchor) {
    if (period === "week") {
        var start = weekStartKey(anchor)
        return { start: start, end: shiftDateKey(start, 6) }
    }
    if (period === "month") {
        return { start: monthKey(anchor) + "-01", end: monthEndKey(anchor) }
    }
    if (period === "year") {
        var y = String(anchor).slice(0, 4)
        return { start: y + "-01-01", end: y + "-12-31" }
    }
    return { start: anchor, end: anchor }
}

// The anchor of the previous (delta -1) or next (+1) period: the same day, a week or
// a month or a year on.
function shiftPeriod(period, anchor, delta) {
    if (period === "week") {
        return shiftDateKey(anchor, 7 * delta)
    }
    if (period === "month") {
        return shiftDateByMonths(anchor, delta)
    }
    if (period === "year") {
        return shiftDateByMonths(anchor, 12 * delta)
    }
    return shiftDateKey(anchor, delta)
}

// The weeks that touch the day range [start, end], as bar slots. A week at either
// end only counts its days inside the range: `key` and `from` are its first day in
// the range, `to` its last. `week` is the ISO week number.
function _weekSlots(start, end) {
    var slots = []
    var ws = weekStartKey(start)
    while (ws <= end) {
        var we = shiftDateKey(ws, 6)
        var from = ws < start ? start : ws
        slots.push({
            id: ws,
            key: from,
            from: from,
            to: we > end ? end : we,
            week: isoWeek(ws).week
        })
        ws = shiftDateKey(ws, 7)
    }
    return slots
}

// Everything the Reports tab shows for a calendar period around `anchorKey` (the
// day itself when empty):
//   bars:    every slot of the period, oldest -> newest, empty ones included:
//            [{ key, secs, parts, from?, to?, week? }]. parts is the bar split by
//            category, biggest first (stack order, bottom to top): [{ id, secs }].
//            key is what the bar opens when drilled into: an hour "0".."23", a
//            day key, a month key "YYYY-MM", or for a week its first day in the
//            period; from / to are the days a week bar counts, week its number.
//   unit:    "hour" (period "today": 24 bars) | "day" (period "week": 7 bars; period
//            "month" grouped by "day": its 28 to 31 days) | "week" (period "month"
//            grouped by "week": its weeks; period "year" grouped by "week": its 52
//            or 53 weeks) | "month" (period "year": 12 bars), what a bar is
//   range:   { start, end } day keys of the period
//   total:   everything in the period, also what only has a month record
//   average: per day with usage (period "week" / "month"), per month with usage
//            ("year"); 0 for a day. averageUnit says which: "day" | "month" | "none"
//   apps:    the applications of the period, biggest first (see _finishApps)
//   screen:  { on, locked, off, tracked } seconds
//   categoryList: [{ id, secs, fraction, apps }] every category of the period, biggest
//            first and "other" last (groups merges the smaller ones)
//   groups:  [{ id, secs, fraction, apps }] categories of the period, biggest first, at
//            most MAX_GROUPS; smaller ones are merged into "other". fraction is
//            of the total. The bars' parts use the same ids.
//   series:  the same slots as lines, one value (seconds) per bar for each series:
//            { categories: [{ id, values }]  the groups above, same order,
//              apps:       [{ key, name, values }]  the MAX_APP_SERIES biggest apps,
//              screen:     [{ id, values }] | null  "on" / "locked" / "off", null for
//                          a day: the screen state is only kept per day, not per hour }
//   todayIndex: the bar that holds the present moment, -1 when the period does not
//   detail:  false when part of the period is only known as a month total (or a day
//            has no hourly split), so the bars are incomplete
// `yearBy` ("month" | "week") picks what the bars of period "year" are, `monthBy`
// ("day" | "week"; "week" when not given) what the bars of period "month" are.
var MAX_GROUPS = 5
var MAX_APP_SERIES = 5

function report(days, months, todayKey, period, categories, anchorKey, yearBy, monthBy) {
    var anchor = anchorKey ? anchorKey : todayKey
    var kind = period === "week" || period === "month" || period === "year" ? period : "today"
    var range = periodRange(kind, anchor)
    var byWeek = (kind === "month" && monthBy !== "day") || (kind === "year" && yearBy === "week")
    var unit = kind === "today" ? "hour" : (kind === "week" || kind === "month" && !byWeek ? "day" : (byWeek ? "week" : "month"))
    var i
    var k

    // The records of the period: days, and for a month or a year the month records
    // of days that were folded away.
    var dayRecs = []
    for (k in days) {
        if (_has(days, k) && days[k] && k >= range.start && k <= range.end) {
            dayRecs.push({ key: k, rec: days[k] })
        }
    }
    var foldedRecs = []
    if (kind === "month" || kind === "year") {
        for (k in months) {
            if (_has(months, k) && months[k] && k >= monthKey(range.start) && k <= monthKey(range.end)) {
                foldedRecs.push({ key: k, rec: months[k] })
            }
        }
    }
    var recs = dayRecs.concat(foldedRecs)

    // The slots (bars) and where each record goes
    var slots = []
    var slotOf = {}
    if (unit === "hour") {
        for (i = 0; i < 24; i++) {
            slots.push({ id: String(i), key: String(i) })
        }
    } else if (unit === "day") {
        // The 7 days of a week, or every day of a month
        for (var dk = range.start; dk <= range.end; dk = shiftDateKey(dk, 1)) {
            slots.push({ id: dk, key: dk })
        }
    } else if (unit === "week") {
        slots = _weekSlots(range.start, range.end)
    } else {
        for (i = 1; i <= 12; i++) {
            var mk = range.start.slice(0, 4) + "-" + _pad2(i)
            slots.push({ id: mk, key: mk })
        }
    }
    for (i = 0; i < slots.length; i++) {
        slots[i].secs = 0
        slots[i].map = {}
        slots[i].apps = {}
        slots[i].screen = { on: 0, locked: 0, off: 0 }
        slotOf[slots[i].id] = i
    }
    var slotIdFor = function (key) {
        return unit === "day" ? key : (unit === "week" ? weekStartKey(key) : monthKey(key))
    }

    var total = 0
    var sums = {}
    var screen = { on: 0, locked: 0, off: 0 }
    var coarse = false
    var j
    for (j = 0; j < recs.length; j++) {
        var rec = recs[j].rec
        total += rec.total || 0
        _addParts(sums, rec, categories)
        _addScreen(screen, rec)
        if (unit === "hour") {
            continue
        }
        // Days go to their week or month; a month record only has a place in the
        // bars of a year grouped by month
        var isFolded = j >= dayRecs.length
        if (isFolded && unit !== "month") {
            coarse = true
            continue
        }
        var slot = slots[slotOf[isFolded ? recs[j].key : slotIdFor(recs[j].key)]]
        if (slot) {
            slot.secs += rec.total || 0
            _addParts(slot.map, rec, categories)
            _addAppSecs(slot.apps, rec)
            _addScreen(slot.screen, rec)
        }
    }
    if (unit === "hour") {
        var day = _has(days, anchor) ? days[anchor] : null
        var hasHours = false
        for (i = 0; i < 24; i++) {
            var hourApps = day && day.hours && _has(day.hours, String(i)) ? day.hours[String(i)] : {}
            for (var hk in hourApps) {
                if (_has(hourApps, hk)) {
                    var hid = categoryOf(categories, hk)
                    slots[i].map[hid] = (_has(slots[i].map, hid) ? slots[i].map[hid] : 0) + hourApps[hk]
                    slots[i].apps[hk] = (_has(slots[i].apps, hk) ? slots[i].apps[hk] : 0) + hourApps[hk]
                    slots[i].secs += hourApps[hk]
                    hasHours = true
                }
            }
        }
        // The day may be older than the hourly split, or only have a month record
        coarse = total >= 1 && !hasHours
    } else if (unit === "day" || unit === "week") {
        // A day or a week of days that are only known as a month total has no bars
        var touchesFolded = _has(months, monthKey(range.start)) || _has(months, monthKey(range.end))
        coarse = coarse || (touchesFolded && _noDays(days, range.start, range.end))
    }

    // The biggest MAX_GROUPS categories keep their own color; the rest (and
    // "other" itself) share "other". Ties go by display order.
    var ranked = []
    for (var gid in sums) {
        if (_has(sums, gid) && gid !== "other" && sums[gid] >= 1) {
            ranked.push(gid)
        }
    }
    ranked.sort(function (a, b) {
        return (sums[b] - sums[a]) || (CATEGORY_IDS.indexOf(a) - CATEGORY_IDS.indexOf(b))
    })
    var shown = ranked.slice(0, MAX_GROUPS)
    var groupOf = function (cid) {
        return shown.indexOf(cid) >= 0 ? cid : "other"
    }
    var groupSecs = {}
    for (var cid in sums) {
        if (_has(sums, cid)) {
            groupSecs[groupOf(cid)] = (_has(groupSecs, groupOf(cid)) ? groupSecs[groupOf(cid)] : 0) + sums[cid]
        }
    }
    var order = shown.slice()
    if (_has(groupSecs, "other") && groupSecs.other >= 1) {
        order.push("other")
    }
    // Shares are of the time of all applications, which is the total unless
    // several were counted at once (then it is more, and shares still add up to 1).
    var appTime = 0
    for (var sid in sums) {
        if (_has(sums, sid)) {
            appTime += sums[sid]
        }
    }
    // The applications of the period (biggest first) and of each group
    var appSums = {}
    var appOrder = []
    for (j = 0; j < recs.length; j++) {
        _accumulate(appSums, appOrder, recs[j].rec)
    }
    var periodApps = _finishApps(appSums, appOrder)
    var groupApps = {}
    for (var ai = 0; ai < periodApps.length; ai++) {
        var gOfApp = groupOf(categoryOf(categories, periodApps[ai].key))
        if (!_has(groupApps, gOfApp)) {
            groupApps[gOfApp] = []
        }
        groupApps[gOfApp].push({ key: periodApps[ai].key, name: periodApps[ai].name, secs: periodApps[ai].secs })
    }
    var groups = []
    for (var g = 0; g < order.length; g++) {
        groups.push({
            id: order[g],
            secs: groupSecs[order[g]],
            fraction: appTime > 0 ? groupSecs[order[g]] / appTime : 0,
            apps: _has(groupApps, order[g]) ? groupApps[order[g]] : []
        })
    }

    // Every category of the period, biggest first, for the list under the donut chart
    // (which can show more than the groups of the charts): "other" goes last.
    var categoryList = []
    var listIds = ranked.slice()
    if (_has(sums, "other") && sums.other >= 1) {
        listIds.push("other")
    }
    var appsOfCategory = {}
    for (var li = 0; li < periodApps.length; li++) {
        var lc = categoryOf(categories, periodApps[li].key)
        if (!_has(appsOfCategory, lc)) {
            appsOfCategory[lc] = []
        }
        appsOfCategory[lc].push({ key: periodApps[li].key, name: periodApps[li].name, secs: periodApps[li].secs })
    }
    for (var lg = 0; lg < listIds.length; lg++) {
        categoryList.push({
            id: listIds[lg],
            secs: sums[listIds[lg]],
            fraction: appTime > 0 ? sums[listIds[lg]] / appTime : 0,
            apps: _has(appsOfCategory, listIds[lg]) ? appsOfCategory[listIds[lg]] : []
        })
    }

    // The bars, each split by group
    var bars = []
    for (i = 0; i < slots.length; i++) {
        var barSecs = {}
        for (var pid in slots[i].map) {
            if (_has(slots[i].map, pid)) {
                var gk = groupOf(pid)
                barSecs[gk] = (_has(barSecs, gk) ? barSecs[gk] : 0) + slots[i].map[pid]
            }
        }
        var parts = []
        for (var o = 0; o < order.length; o++) {
            if (_has(barSecs, order[o]) && barSecs[order[o]] > 0) {
                parts.push({ id: order[o], secs: barSecs[order[o]] })
            }
        }
        // With several applications counted at once the parts can add up to more
        // than the bar; they are then drawn as shares of it.
        var partsSum = 0
        var q
        for (q = 0; q < parts.length; q++) {
            partsSum += parts[q].secs
        }
        if (partsSum > slots[i].secs + 0.5 && slots[i].secs > 0) {
            for (q = 0; q < parts.length; q++) {
                parts[q].secs = parts[q].secs / partsSum * slots[i].secs
            }
        }
        var bar = { key: slots[i].key, secs: slots[i].secs, parts: parts }
        if (unit === "week") {
            bar.from = slots[i].from
            bar.to = slots[i].to
            bar.week = slots[i].week
        }
        bars.push(bar)
    }

    // The slots as lines: the groups, the biggest apps, the screen states
    var series = { categories: [], apps: [], screen: null }
    for (var sg = 0; sg < order.length; sg++) {
        var catValues = []
        for (i = 0; i < bars.length; i++) {
            var partSecs = 0
            for (q = 0; q < bars[i].parts.length; q++) {
                if (bars[i].parts[q].id === order[sg]) {
                    partSecs = bars[i].parts[q].secs
                }
            }
            catValues.push(partSecs)
        }
        series.categories.push({ id: order[sg], values: catValues })
    }
    for (var sa = 0; sa < periodApps.length && sa < MAX_APP_SERIES; sa++) {
        var appValues = []
        for (i = 0; i < slots.length; i++) {
            appValues.push(_has(slots[i].apps, periodApps[sa].key) ? slots[i].apps[periodApps[sa].key] : 0)
        }
        series.apps.push({ key: periodApps[sa].key, name: periodApps[sa].name, values: appValues })
    }
    if (unit !== "hour") {
        series.screen = []
        for (var sk = 0; sk < SCREEN_KINDS.length; sk++) {
            var screenValues = []
            for (i = 0; i < slots.length; i++) {
                screenValues.push(slots[i].screen[SCREEN_KINDS[sk]])
            }
            series.screen.push({ id: SCREEN_KINDS[sk], values: screenValues })
        }
    }

    // The bar that holds the present moment
    var todayIndex = -1
    if (todayKey >= range.start && todayKey <= range.end) {
        if (unit === "hour") {
            todayIndex = new Date().getHours()
        } else if (_has(slotOf, slotIdFor(todayKey))) {
            todayIndex = slotOf[slotIdFor(todayKey)]
        }
    }

    // The average: per day with usage, or per month with usage in a year
    var average = 0
    var averageUnit = "none"
    var active = 0
    var j2
    if (kind === "year") {
        var monthSecs = {}
        for (j2 = 0; j2 < recs.length; j2++) {
            var mkey = monthKey(recs[j2].key)
            monthSecs[mkey] = (_has(monthSecs, mkey) ? monthSecs[mkey] : 0) + (recs[j2].rec.total || 0)
        }
        for (var ms in monthSecs) {
            if (_has(monthSecs, ms) && monthSecs[ms] >= 1) {
                active++
            }
        }
        average = active > 0 ? total / active : 0
        averageUnit = "month"
    } else if (kind !== "today") {
        var daySecs = 0
        for (j2 = 0; j2 < dayRecs.length; j2++) {
            if ((dayRecs[j2].rec.total || 0) >= 1) {
                active++
                daySecs += dayRecs[j2].rec.total
            }
        }
        average = active > 0 ? daySecs / active : 0
        averageUnit = "day"
    }

    screen.tracked = screen.on + screen.locked + screen.off
    return {
        bars: bars,
        unit: unit,
        range: range,
        total: total,
        average: average,
        averageUnit: averageUnit,
        apps: periodApps,
        groups: groups,
        categoryList: categoryList,
        screen: screen,
        series: series,
        todayIndex: todayIndex,
        detail: !coarse
    }
}

// Adds the seconds per application of one record into `map` (key -> seconds).
function _addAppSecs(map, record) {
    if (!record || !record.apps) {
        return
    }
    for (var appKey in record.apps) {
        if (_has(record.apps, appKey)) {
            map[appKey] = (_has(map, appKey) ? map[appKey] : 0) + (record.apps[appKey].secs || 0)
        }
    }
}

// True when none of the days from `start` to `end` has a daily record.
function _noDays(days, start, end) {
    for (var k in days) {
        if (_has(days, k) && days[k] && k >= start && k <= end) {
            return false
        }
    }
    return true
}

// Interprets the output of LOCK_COMMAND.
function parseLockOutput(text) {
    return /\b(true|yes)\b/.test(String(text === undefined || text === null ? "" : text).toLowerCase())
}

// Pie / donut helpers ---------------------------------------------------------

// Turns a sorted app list (see appsForRange) into at most `maxSlices` slices.
// When there are more apps than slices the smallest ones are merged into a
// single "other" slice (flagged `other: true`, localized by the caller).
// `fraction` is the slice's share of the total (the fractions add up to 1).
function pieSlices(apps, maxSlices) {
    var total = 0
    for (var i = 0; i < apps.length; i++) {
        total += apps[i].secs
    }
    if (!(total > 0)) {
        return []
    }
    var max = Math.max(2, maxSlices)
    var shown = apps.length > max ? max - 1 : apps.length
    var out = []
    for (var j = 0; j < shown; j++) {
        out.push({
            key: apps[j].key,
            name: apps[j].name,
            secs: apps[j].secs,
            fraction: apps[j].secs / total,
            other: false
        })
    }
    if (apps.length > shown) {
        var rest = 0
        for (var k = shown; k < apps.length; k++) {
            rest += apps[k].secs
        }
        out.push({ key: "__other__", name: "", secs: rest, fraction: rest / total, other: true })
    }
    return out
}

// Colors of the biggest slices of the donut, in order. The donut charts and the calendar
// days draw the same donut, so they share these.
var PIE_SLICE_COLORS = ["#42a5f5", "#ff6e40", "#66bb6a", "#ab47bc"]

// The slices of one day's applications as the donut shows them: the biggest apps
// get PIE_SLICE_COLORS in order and the merged "other" slice gets `otherColor`.
//  `palette` (optional) replaces PIE_SLICE_COLORS: the colors the user chose.
//  `overrides` ({ appKey: color }, optional) are colors chosen for single applications;
//  such an application does not use up a color of the palette.
function donutSlices(apps, otherColor, palette, overrides) {
    var colors = palette && palette.length > 0 ? palette : PIE_SLICE_COLORS
    var raw = pieSlices(apps, colors.length + 1)
    var out = []
    var p = 0
    for (var i = 0; i < raw.length; i++) {
        var s = raw[i]
        out.push({
            key: s.key,
            name: s.name,
            secs: s.secs,
            fraction: s.fraction,
            other: s.other,
            color: s.other ? otherColor : (overrides && _has(overrides, s.key) ? overrides[s.key] : colors[p++ % colors.length])
        })
    }
    return out
}

// Index of the slice under `fraction` (0 = 12 o'clock, growing clockwise,
// range [0, 1)), or -1 when outside or when there are no slices.
function pieSliceAt(slices, fraction) {
    if (!(fraction >= 0 && fraction < 1) || slices.length === 0) {
        return -1
    }
    var cum = 0
    for (var i = 0; i < slices.length; i++) {
        cum += slices[i].fraction
        if (fraction < cum) {
            return i
        }
    }
    return slices.length - 1 // rounding at the very end of the circle
}
