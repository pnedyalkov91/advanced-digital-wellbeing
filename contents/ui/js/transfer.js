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

// Export and import of the widget's data as one JSON file, so nothing is lost
// when the widget is reinstalled or moved to another computer.
//
// Like usage.js this has no access to Plasma or QML objects, so the logic can be
// tested outside of Plasma. The file looks like this:
//
//   { "format": "org.kde.plasma.advanced-digital-wellbeing",
//     "version": 1,
//     "exportedAt": "2026-12-03T07:54:00.000Z",
//     "usage":    { "days": {...}, "months": {...}, "categories": {...} },
//     "timers":   [ { id, kind, target, name, limitSecs, schedule } ],
//     "goal":     { "secs": 14400, "schedule": null },
//     "settings": { "retentionMonths": 120, "countMode": "focused", ... } }
//
// "days" and "months" have the shape described in usage.js. Timers and the goal
// are saved without their baselines: an imported timer starts counting from the
// moment it is imported, like any timer that is saved.

var FORMAT = "org.kde.plasma.advanced-digital-wellbeing"
var VERSION = 1

// The settings that are exported (internal state such as which notifications were
// sent today is not). `type`: bool, int or real (clamped to min..max), enum (one of
// `values`), string, or json (an object or list that the config keeps as text;
// `empty` is the text for "nothing set").
var SETTINGS = [
    { key: "retentionMonths", type: "int", min: 0, max: 1200 },
    { key: "countMode", type: "enum", values: Usage.COUNT_MODES },
    { key: "lockCheckSeconds", type: "int", min: 2, max: 60 },
    { key: "timerWarnMinutes", type: "int", min: 0, max: 60 },
    { key: "showTotalInCompact", type: "bool" },
    { key: "panelIcon", type: "string", maxLength: 256 },
    { key: "defaultTab", type: "enum", values: ["dashboard", "reports"] },
    { key: "topAppsCount", type: "int", min: 1, max: 10 },
    { key: "popupWidth", type: "int", min: 26, max: 60 },
    { key: "popupHeight", type: "int", min: 30, max: 60 },
    { key: "monitorScreenTime", type: "bool" },
    { key: "monitorApps", type: "bool" },
    { key: "monitorCategories", type: "bool" },
    { key: "excludedApps", type: "json", empty: "" },
    { key: "timeFormat", type: "enum", values: ["system", "24h", "12h"] },
    { key: "dateFormat", type: "enum", values: ["system", "dmy", "mdy", "iso", "dotted"] },
    { key: "durationFormat", type: "enum", values: ["words", "short", "clock"] },
    { key: "colorScreenOn", type: "string", maxLength: 7 },
    { key: "colorScreenLocked", type: "string", maxLength: 7 },
    { key: "colorScreenOff", type: "string", maxLength: 7 },
    { key: "colorApps", type: "json", empty: "" },
    { key: "colorAppMap", type: "json", empty: "" },
    { key: "colorCategories", type: "json", empty: "" },
    { key: "showLockedHint", type: "bool" },
    { key: "showEditButton", type: "bool" },
    { key: "showConfigureButton", type: "bool" },
    { key: "tooltipEnabled", type: "bool" },
    { key: "tooltipShowScreen", type: "bool" },
    { key: "tooltipShowGoal", type: "bool" },
    { key: "tooltipShowTimers", type: "bool" },
    { key: "tooltipShowTopApp", type: "bool" },
    { key: "tooltipTopAppsCount", type: "int", min: 1, max: 5 },
    { key: "tooltipShowFocus", type: "bool" },
    { key: "notificationsEnabled", type: "bool" },
    { key: "notifyTimerWarnSoundOn", type: "bool" },
    { key: "notifyTimerWarnSound", type: "string", maxLength: 2000 },
    { key: "notifyTimerOverSoundOn", type: "bool" },
    { key: "notifyTimerOverSound", type: "string", maxLength: 2000 },
    { key: "notifyGoalWarnSoundOn", type: "bool" },
    { key: "notifyGoalWarnSound", type: "string", maxLength: 2000 },
    { key: "notifyGoalOverSoundOn", type: "bool" },
    { key: "notifyGoalOverSound", type: "string", maxLength: 2000 },
    { key: "notifyTimerWarn", type: "bool" },
    { key: "notifyTimerOver", type: "bool" },
    { key: "notifyGoalWarn", type: "bool" },
    { key: "notifyGoalOver", type: "bool" },
    { key: "notifyFocusEnd", type: "bool" },
    { key: "notifyBreakEnd", type: "bool" },
    { key: "notifyFocusReminder", type: "bool" },
    { key: "notifyFocusStart", type: "bool" },
    { key: "notifyBreakStart", type: "bool" },
    { key: "notificationTexts", type: "json", empty: "{}" },
    { key: "focusEnabled", type: "bool" },
    { key: "focusCustomLengths", type: "string", maxLength: 20 },
    { key: "focusMinutes", type: "int", min: 1, max: 180 },
    { key: "shortBreakMinutes", type: "int", min: 1, max: 60 },
    { key: "longBreakMinutes", type: "int", min: 1, max: 120 },
    { key: "sessionsBeforeLongBreak", type: "int", min: 2, max: 12 },
    { key: "autoStartBreaks", type: "bool" },
    { key: "focusFlowRatio", type: "int", min: 2, max: 10 },
    { key: "autoStartFocus", type: "bool" },
    { key: "focusPauseOnLock", type: "bool" },
    { key: "focusTasksEnabled", type: "bool" },
    { key: "focusDoNotDisturb", type: "bool" },
    { key: "focusAlarmEnabled", type: "bool" },
    { key: "focusAlarmFocusSound", type: "string", maxLength: 2000 },
    { key: "focusAlarmBreakSound", type: "string", maxLength: 2000 },
    { key: "focusAlarmFocusStartSound", type: "string", maxLength: 2000 },
    { key: "focusAlarmBreakStartSound", type: "string", maxLength: 2000 },
    { key: "focusAlarmFocusStartOn", type: "bool" },
    { key: "focusAlarmFocusEndOn", type: "bool" },
    { key: "focusAlarmBreakStartOn", type: "bool" },
    { key: "focusAlarmBreakEndOn", type: "bool" },
    { key: "focusSoundsAll", type: "bool" },
    { key: "focusSoundsEnabled", type: "bool" },
    { key: "focusSoundsOnline", type: "bool" },
    { key: "focusSoundsWithTimer", type: "bool" },
    { key: "focusReminderMinutes", type: "int", min: 0, max: 60 },
    { key: "dashboardLayout", type: "json", empty: "" },
    { key: "reportsLayout", type: "json", empty: "" },
    { key: "focusMusicHintHidden", type: "bool" },
    { key: "focusAkonadiEnabled", type: "bool" },
    { key: "focusAkonadiMinutes", type: "int", min: 0, max: 1440 },
    { key: "focusCalendarEnabled", type: "bool" },
    { key: "focusCalendarSources", type: "json", empty: "[]" },
    { key: "focusCalendarMinutes", type: "int", min: 0, max: 1440 },
    { key: "focusTasksAutoDone", type: "bool" },
    { key: "panelFocusRing", type: "bool" },
    { key: "panelFocusTime", type: "bool" },
    { key: "trayFocusMinutes", type: "bool" },
    { key: "panelInfoMode", type: "string", maxLength: 20 },
    { key: "panelItems", type: "json", empty: "" },
    { key: "panelShowIcon", type: "bool" },
    { key: "panelDurationFormat", type: "string", maxLength: 20 },
    { key: "panelSeparator", type: "string", maxLength: 20 },
    { key: "panelItemSpacing", type: "int", min: 0, max: 32 },
    { key: "panelMultiLines", type: "int", min: 0, max: 8 },
    { key: "panelScrollSeconds", type: "int", min: 1, max: 60 },
    { key: "panelMultiAnimate", type: "bool" },
    { key: "panelUseSystemFont", type: "bool" },
    { key: "panelFontFamily", type: "string", maxLength: 256 },
    { key: "panelFontSize", type: "int", min: 0, max: 72 },
    { key: "panelFontBold", type: "bool" },
    { key: "panelFontItalic", type: "bool" },
    { key: "panelTextColor", type: "string", maxLength: 9 },
    { key: "panelHighlightOver", type: "bool" },
    { key: "panelShadowEnabled", type: "bool" },
    { key: "panelShadowColor", type: "string", maxLength: 9 },
    { key: "panelShadowIntensity", type: "real", min: 0.1, max: 1 },
    { key: "panelShadowRadius", type: "int", min: 0, max: 12 },
    { key: "panelShadowOffsetX", type: "int", min: -8, max: 8 },
    { key: "panelShadowOffsetY", type: "int", min: -8, max: 8 }
]

// The copy of the settings the widget keeps for itself (see SettingsKeeper.qml) ----------

// Kept besides SETTINGS. The timers and the goal are settings of the person too (a
// backup file has places of their own for them); the rest only makes sense on the
// computer it was written on.
var KEPT_GOAL = [
    { key: "timers", type: "json", empty: "[]" },
    { key: "screenGoalSecs", type: "int", min: 0, max: 86400 },
    { key: "screenGoalSchedule", type: "json", empty: "" }
]
var KEPT_STATE = [
    { key: "screenGoalBaseSecs", type: "real", min: 0, max: 1000000000 },
    { key: "screenGoalBaseDay", type: "string", maxLength: 10 },
    { key: "focusSoundsSelected", type: "int", min: 0, max: 1000000000 }
]

// The settings as the copy keeps them: `read(key)` gives the config's value.
function keptFromConfig(read) {
    var specs = SETTINGS.concat(KEPT_GOAL, KEPT_STATE)
    var out = {}
    for (var i = 0; i < specs.length; i++) {
        var value = read(specs[i].key)
        if (value === undefined || value === null) {
            continue
        }
        if (specs[i].type === "json") {
            var parsed = null
            try {
                parsed = value === "" ? null : JSON.parse(value)
            } catch (e) {
                parsed = null
            }
            out[specs[i].key] = parsed
        } else {
            out[specs[i].key] = value
        }
    }
    return out
}

// The text of the copy -> { key: value as the config takes it }; what does not fit is
// left out. null when there is nothing usable.
function restorable(text) {
    var kept = null
    try {
        kept = JSON.parse(text)
    } catch (e) {
        return null
    }
    if (!_isObject(kept)) {
        return null
    }
    var specs = SETTINGS.concat(KEPT_GOAL, KEPT_STATE)
    var out = {}
    var count = 0
    for (var i = 0; i < specs.length; i++) {
        if (!_has(kept, specs[i].key)) {
            continue
        }
        var checked = _checkSetting(specs[i], kept[specs[i].key])
        if (checked.ok) {
            out[specs[i].key] = checked.value
            count++
        }
    }
    return count > 0 ? out : null
}

// True when nothing the person can set differs from its default, as in a widget that
// was just added. Plasma gives the default of a setting `key` as `keyDefault`; without
// it this cannot be told, and the answer is false.
function untouched(read) {
    var specs = SETTINGS.concat(KEPT_GOAL)
    for (var i = 0; i < specs.length; i++) {
        var value = read(specs[i].key)
        if (value === undefined) {
            continue
        }
        var def = read(specs[i].key + "Default")
        if (def === undefined || String(value) !== String(def)) {
            return false
        }
    }
    return true
}

function _has(obj, key) {
    return Object.prototype.hasOwnProperty.call(obj, key)
}

// Keys that would change an object's prototype instead of being data
function _safeKey(key) {
    return key !== "__proto__"
}

function _isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

// Text encoding ------------------------------------------------------------------
//
// The file is written and read through the shell (QML cannot write files), as
// base64, so the text has to be turned into bytes and back by hand.

var _B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

// String -> UTF-8 bytes (a list of numbers).
function utf8Encode(text) {
    var s = String(text)
    var out = []
    for (var i = 0; i < s.length; i++) {
        var c = s.charCodeAt(i)
        if (c >= 0xD800 && c <= 0xDBFF && i + 1 < s.length) {
            var d = s.charCodeAt(i + 1)
            if (d >= 0xDC00 && d <= 0xDFFF) {
                c = 0x10000 + ((c - 0xD800) << 10) + (d - 0xDC00)
                i++
            }
        }
        if (c >= 0xD800 && c <= 0xDFFF) {
            c = 0xFFFD
        }
        if (c < 0x80) {
            out.push(c)
        } else if (c < 0x800) {
            out.push(0xC0 | (c >> 6), 0x80 | (c & 63))
        } else if (c < 0x10000) {
            out.push(0xE0 | (c >> 12), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63))
        } else {
            out.push(0xF0 | (c >> 18), 0x80 | ((c >> 12) & 63), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63))
        }
    }
    return out
}

// UTF-8 bytes -> string. Bytes that are not valid UTF-8 become U+FFFD.
function utf8Decode(bytes) {
    var parts = []
    var chunk = []
    var i = 0
    var n = bytes.length
    var push = function (cp) {
        if (cp >= 0x10000) {
            cp -= 0x10000
            chunk.push(0xD800 + (cp >> 10), 0xDC00 + (cp & 1023))
        } else {
            chunk.push(cp)
        }
        if (chunk.length >= 8192) {
            parts.push(String.fromCharCode.apply(null, chunk))
            chunk = []
        }
    }
    while (i < n) {
        var b = bytes[i]
        var need = 0
        var cp = 0
        var min = 0
        if (b < 0x80) {
            push(b)
            i++
            continue
        } else if (b >= 0xC2 && b <= 0xDF) {
            need = 1
            cp = b & 0x1F
            min = 0x80
        } else if (b >= 0xE0 && b <= 0xEF) {
            need = 2
            cp = b & 0x0F
            min = 0x800
        } else if (b >= 0xF0 && b <= 0xF4) {
            need = 3
            cp = b & 0x07
            min = 0x10000
        } else {
            push(0xFFFD)
            i++
            continue
        }
        // enough bytes left, and each one a continuation byte
        var ok = i + need <= n - 1
        for (var k = 1; ok && k <= need; k++) {
            if ((bytes[i + k] & 0xC0) !== 0x80) {
                ok = false
            } else {
                cp = (cp << 6) | (bytes[i + k] & 63)
            }
        }
        if (!ok || cp < min || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF)) {
            push(0xFFFD)
            i++
        } else {
            push(cp)
            i += need + 1
        }
    }
    if (chunk.length > 0) {
        parts.push(String.fromCharCode.apply(null, chunk))
    }
    return parts.join("")
}

// Bytes -> base64 text (no line breaks).
function base64Encode(bytes) {
    var parts = []
    var n = bytes.length
    var i = 0
    var line = ""
    for (; i + 2 < n; i += 3) {
        var v = (bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2]
        line += _B64.charAt(v >> 18) + _B64.charAt((v >> 12) & 63) + _B64.charAt((v >> 6) & 63) + _B64.charAt(v & 63)
        if (line.length >= 4096) {
            parts.push(line)
            line = ""
        }
    }
    if (n - i === 1) {
        var a = bytes[i] << 16
        line += _B64.charAt(a >> 18) + _B64.charAt((a >> 12) & 63) + "=="
    } else if (n - i === 2) {
        var b = (bytes[i] << 16) | (bytes[i + 1] << 8)
        line += _B64.charAt(b >> 18) + _B64.charAt((b >> 12) & 63) + _B64.charAt((b >> 6) & 63) + "="
    }
    parts.push(line)
    return parts.join("")
}

// Base64 text -> bytes, or null when it is not base64. Line breaks are ignored.
function base64Decode(text) {
    var s = String(text).replace(/[\r\n\s]+/g, "")
    if (s.length % 4 !== 0 || !/^[A-Za-z0-9+/]*={0,2}$/.test(s)) {
        return null
    }
    var out = []
    for (var i = 0; i < s.length; i += 4) {
        var c0 = _B64.indexOf(s.charAt(i))
        var c1 = _B64.indexOf(s.charAt(i + 1))
        var c2 = s.charAt(i + 2) === "=" ? 0 : _B64.indexOf(s.charAt(i + 2))
        var c3 = s.charAt(i + 3) === "=" ? 0 : _B64.indexOf(s.charAt(i + 3))
        var v = (c0 << 18) | (c1 << 12) | (c2 << 6) | c3
        out.push((v >> 16) & 255)
        if (s.charAt(i + 2) !== "=") {
            out.push((v >> 8) & 255)
        }
        if (s.charAt(i + 3) !== "=") {
            out.push(v & 255)
        }
    }
    return out
}

// Text -> { chunks, size }: its UTF-8 bytes as base64 pieces of at most
// `chunkChars` characters (a multiple of 4, so each piece decodes on its own), and
// the number of bytes. A shell command line has a length limit, so the file is
// written piece by piece.
function encodeForShell(text, chunkChars) {
    var step = Math.max(4, Math.floor((chunkChars || 90000) / 4) * 4)
    var bytes = utf8Encode(text)
    var b64 = base64Encode(bytes)
    var chunks = []
    for (var i = 0; i < b64.length; i += step) {
        chunks.push(b64.slice(i, i + step))
    }
    if (chunks.length === 0) {
        chunks.push("")
    }
    return { chunks: chunks, size: bytes.length }
}

// Base64 text read back from a file -> text, or null when it is not valid base64.
function decodeFromShell(b64) {
    var bytes = base64Decode(b64)
    return bytes === null ? null : utf8Decode(bytes)
}

// Cleaning what a file holds ---------------------------------------------------------
//
// A file can be edited by hand or come from somewhere else, so everything is
// checked and copied into fresh objects; anything that does not fit is dropped.

function _num(value) {
    var n = Number(value)
    return isFinite(n) && n > 0 ? n : 0
}

function _validDayKey(key) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(key)) {
        return false
    }
    return Usage.dateKey(Usage.parseDateKey(key).getTime()) === key
}

function _validMonthKey(key) {
    return /^\d{4}-(0[1-9]|1[0-2])$/.test(key)
}

// One day or month record -> { total, apps, hours?, screen? }, or null.
function cleanRecord(record) {
    if (!_isObject(record)) {
        return null
    }
    var out = { total: _num(record.total), apps: {} }
    var key
    if (_isObject(record.apps)) {
        for (key in record.apps) {
            if (_has(record.apps, key) && _safeKey(key) && _isObject(record.apps[key])) {
                var app = record.apps[key]
                out.apps[key] = {
                    name: typeof app.name === "string" && app.name !== "" ? app.name : key,
                    secs: _num(app.secs)
                }
            }
        }
    }
    if (_isObject(record.hours)) {
        var hours = {}
        var any = false
        for (var h = 0; h < 24; h++) {
            var slot = record.hours[String(h)]
            if (_isObject(slot)) {
                var clean = {}
                for (key in slot) {
                    if (_has(slot, key) && _safeKey(key) && _num(slot[key]) > 0) {
                        clean[key] = _num(slot[key])
                    }
                }
                hours[String(h)] = clean
                any = true
            }
        }
        if (any) {
            out.hours = hours
        }
    }
    if (_isObject(record.screen)) {
        out.screen = { on: _num(record.screen.on), locked: _num(record.screen.locked), off: _num(record.screen.off) }
    }
    return out
}

function _cleanRecords(source, validKey) {
    var out = {}
    var dropped = 0
    if (_isObject(source)) {
        for (var key in source) {
            if (!_has(source, key)) {
                continue
            }
            var rec = validKey(key) ? cleanRecord(source[key]) : null
            if (rec) {
                out[key] = rec
            } else {
                dropped++
            }
        }
    }
    return { records: out, dropped: dropped }
}

// { appKey: categoryId } with only known category ids
function _cleanCategories(source) {
    var out = {}
    if (_isObject(source)) {
        for (var key in source) {
            if (_has(source, key) && _safeKey(key) && Usage.CATEGORY_IDS.indexOf(source[key]) >= 0) {
                out[key] = source[key]
            }
        }
    }
    return out
}

// Settings -----------------------------------------------------------------------------

function _settingSpec(key) {
    for (var i = 0; i < SETTINGS.length; i++) {
        if (SETTINGS[i].key === key) {
            return SETTINGS[i]
        }
    }
    return null
}

// A value from a file -> { ok, value } with `value` as the config keeps it (json
// settings as text), or { ok: false } when it does not fit the setting.
function _checkSetting(spec, value) {
    switch (spec.type) {
    case "bool":
        return typeof value === "boolean" ? { ok: true, value: value } : { ok: false }
    case "int":
        if (typeof value !== "number" || !isFinite(value)) {
            return { ok: false }
        }
        return { ok: true, value: Math.min(spec.max, Math.max(spec.min, Math.round(value))) }
    case "real":
        if (typeof value !== "number" || !isFinite(value)) {
            return { ok: false }
        }
        return { ok: true, value: Math.min(spec.max, Math.max(spec.min, value)) }
    case "enum":
        return spec.values.indexOf(value) >= 0 ? { ok: true, value: value } : { ok: false }
    case "string":
        return typeof value === "string" && value.length <= spec.maxLength ? { ok: true, value: value } : { ok: false }
    case "json":
        if (value === null || value === "") {
            return { ok: true, value: spec.empty }
        }
        return typeof value === "object" ? { ok: true, value: JSON.stringify(value) } : { ok: false }
    }
    return { ok: false }
}

// The current settings as the file keeps them: `read(key)` gives the config's value.
function settingsFromConfig(read) {
    var out = {}
    for (var i = 0; i < SETTINGS.length; i++) {
        var spec = SETTINGS[i]
        var value = read(spec.key)
        if (value === undefined || value === null) {
            continue
        }
        if (spec.type === "json") {
            var parsed = null
            try {
                parsed = value === "" ? null : JSON.parse(value)
            } catch (e) {
                parsed = null
            }
            out[spec.key] = parsed
        } else {
            out[spec.key] = value
        }
    }
    return out
}

// Export -------------------------------------------------------------------------------

// Everything that goes into the file:
//   input = { archive, recent, months, categories, timers, goalSecs, goalSchedule,
//             settings, exportedAt }
// `archive` and `recent` are the two parts the days are stored in (see
// Usage.splitArchive); they are put together again here.
function buildExport(input) {
    var days = Object.assign({}, input.archive || {}, input.recent || {})
    var timers = (input.timers || []).map(function (t) {
        return { id: t.id, kind: t.kind, target: t.target, name: t.name, limitSecs: t.limitSecs,
                 schedule: Usage.normalizeSchedule(t.schedule) }
    })
    return {
        format: FORMAT,
        version: VERSION,
        exportedAt: input.exportedAt || "",
        usage: { days: days, months: input.months || {}, categories: input.categories || {} },
        timers: timers,
        goal: { secs: Usage.parseGoal(input.goalSecs), schedule: Usage.normalizeSchedule(input.goalSchedule) },
        settings: input.settings || {}
    }
}

// Import: reading a file ---------------------------------------------------------------

function _range(keys) {
    if (keys.length === 0) {
        return { first: "", last: "" }
    }
    var sorted = keys.slice().sort()
    return { first: sorted[0], last: sorted[sorted.length - 1] }
}

// The text of a file -> { ok, error, data, summary }.
//   data    = { days, months, categories, timers, goal, settings } where goal is
//             { secs, schedule } or null (no goal in the file) and settings is what
//             the config takes ({ key: value }, json settings as text)
//   summary = what is in it, for showing before anything is changed
function parseImport(text) {
    var file
    try {
        file = JSON.parse(text)
    } catch (e) {
        return { ok: false, error: "notJson" }
    }
    if (!_isObject(file) || file.format !== FORMAT) {
        return { ok: false, error: "notOurs" }
    }
    if (typeof file.version !== "number" || file.version > VERSION) {
        return { ok: false, error: "newer" }
    }
    var usage = _isObject(file.usage) ? file.usage : {}
    var days = _cleanRecords(usage.days, _validDayKey)
    var months = _cleanRecords(usage.months, _validMonthKey)

    var timers = Usage.parseTimers(JSON.stringify(Array.isArray(file.timers) ? file.timers : [])).map(function (t) {
        // They start counting when imported
        t.baseSecs = 0
        t.baseDay = ""
        return t
    })

    var goal = null
    if (_isObject(file.goal)) {
        var secs = Usage.parseGoal(file.goal.secs)
        if (secs > 0) {
            goal = { secs: secs, schedule: Usage.normalizeSchedule(file.goal.schedule) }
        }
    }

    var settings = {}
    var skipped = 0
    if (_isObject(file.settings)) {
        for (var key in file.settings) {
            if (!_has(file.settings, key)) {
                continue
            }
            var spec = _settingSpec(key)
            var checked = spec ? _checkSetting(spec, file.settings[key]) : { ok: false }
            if (checked.ok) {
                settings[key] = checked.value
            } else {
                skipped++
            }
        }
    }

    var dayRange = _range(Object.keys(days.records))
    var monthRange = _range(Object.keys(months.records))
    // The first day with data, whether it is held as a day or inside a month
    var firstMonth = monthRange.first !== "" ? monthRange.first : dayRange.first.slice(0, 7)
    var first = firstMonth !== "" && (dayRange.first === "" || firstMonth < dayRange.first.slice(0, 7)) ? firstMonth : dayRange.first
    return {
        ok: true,
        error: "",
        data: {
            days: days.records,
            months: months.records,
            categories: _cleanCategories(usage.categories),
            timers: timers,
            goal: goal,
            settings: settings
        },
        summary: {
            exportedAt: typeof file.exportedAt === "string" ? file.exportedAt : "",
            days: Object.keys(days.records).length,
            months: Object.keys(months.records).length,
            firstDay: dayRange.first,
            lastDay: dayRange.last,
            firstMonth: monthRange.first,
            lastMonth: monthRange.last,
            // The oldest and newest moment of the history, as "YYYY-MM-DD" or "YYYY-MM"
            first: first,
            last: dayRange.last !== "" ? dayRange.last : monthRange.last,
            timers: timers.length,
            goal: goal !== null,
            settings: Object.keys(settings).length,
            skipped: days.dropped + months.dropped + skipped
        }
    }
}

// Import: putting it together with what is there -------------------------------------------

// Joins imported history to the history already recorded. Nothing is added up, so
// importing the same file twice changes nothing: a day or month that is in both
// keeps the record with more time in it.
//   local, incoming = { days, months, categories }
//   Returns { days, months, categories, stats }
//
// One imported day is left out: a day older than the days the widget keeps
// in full, whose month is already recorded here. That month holds it already.
function mergeHistory(local, incoming, todayKey) {
    var days = Object.assign({}, local.days)
    var months = Object.assign({}, local.months)
    var stats = { daysAdded: 0, daysUpdated: 0, daysKept: 0, daysSkipped: 0,
                  monthsAdded: 0, monthsUpdated: 0, monthsKept: 0 }
    var cutoff = Usage.shiftDateKey(todayKey, -(Usage.DAILY_KEEP - 1))
    var tomorrow = Usage.shiftDateKey(todayKey, 1)
    var key

    for (key in incoming.days) {
        if (!_has(incoming.days, key)) {
            continue
        }
        // A day that has not happened yet (a clock that was wrong) is not history
        if (key > tomorrow || (key < cutoff && _has(local.months, Usage.monthKey(key)))) {
            stats.daysSkipped++
        } else if (!_has(days, key)) {
            days[key] = incoming.days[key]
            stats.daysAdded++
        } else if (_num(incoming.days[key].total) > _num(days[key].total)) {
            days[key] = incoming.days[key]
            stats.daysUpdated++
        } else {
            stats.daysKept++
        }
    }

    for (key in incoming.months) {
        if (!_has(incoming.months, key)) {
            continue
        }
        if (!_has(months, key)) {
            months[key] = incoming.months[key]
            stats.monthsAdded++
        } else if (_num(incoming.months[key].total) > _num(months[key].total)) {
            months[key] = incoming.months[key]
            stats.monthsUpdated++
        } else {
            stats.monthsKept++
        }
    }

    // The widget's own category of an app wins; the file fills in the others
    var categories = Object.assign({}, incoming.categories || {}, local.categories || {})
    return { days: days, months: months, categories: categories, stats: stats }
}

// How many months of imported history are older than the history the widget keeps
// (`retentionMonths`, 0 = forever) and would be dropped again at once.
function expiredMonths(data, retentionMonths, todayKey) {
    if (!(retentionMonths > 0)) {
        return 0
    }
    var cutoff = Usage.shiftMonthKey(Usage.monthKey(todayKey), -(retentionMonths - 1))
    var seen = {}
    var count = 0
    var add = function (month) {
        if (month < cutoff && !_has(seen, month)) {
            seen[month] = true
            count++
        }
    }
    for (var m in data.months) {
        if (_has(data.months, m)) {
            add(m)
        }
    }
    for (var d in data.days) {
        if (_has(data.days, d)) {
            add(Usage.monthKey(d))
        }
    }
    return count
}

// Timers: the imported ones are added to the ones that are there; an imported
// timer replaces the one for the same application or category.
function mergeTimers(current, imported) {
    var list = current
    for (var i = 0; i < imported.length; i++) {
        list = Usage.withTimer(list, imported[i])
    }
    return list
}
