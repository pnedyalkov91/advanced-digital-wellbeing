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

// How the widget writes dates, times and durations, and which colors its graphs use.
// Pure functions: the settings are given in, text and colors come out. The QML side
// (look/Look.qml) holds the settings and calls these; nothing here knows about Qt.

// ── Colors ─────────────────────────────────────────────────────────

// The applications have no color of their own: the graphs give the most used
// ones these, in order
var DEFAULT_APP_COLORS = ["#42a5f5", "#ef5350", "#66bb6a", "#ffa726", "#ab47bc"]
var APP_COLOR_COUNT = DEFAULT_APP_COLORS.length

// "#rrggbb" in any case, or "" when the text is no such color
function validColor(text) {
    var s = String(text === undefined || text === null ? "" : text).trim()
    return /^#[0-9a-fA-F]{6}$/.test(s) ? s.toLowerCase() : ""
}

// The colors of the screen state when none was chosen. They are fixed colors and not
// those of the theme: the settings dialog draws with the color scheme of the
// application and the popup with the Plasma theme, which differ, so a color taken
// from the theme would be one thing in the settings and another in the widget.
var SCREEN_COLORS = { on: "#3daee9", locked: "#005a5f", off: "#5c6165" }

// The color a setting holds, or `fallback` when it is empty (the default)
function pickColor(value, fallback) {
    var c = validColor(value)
    return c !== "" ? c : fallback
}

function _parse(text, wantArray) {
    var data = null
    try {
        data = typeof text === "string" ? (text === "" ? null : JSON.parse(text)) : text
    } catch (e) {
        data = null
    }
    if (wantArray) {
        return Array.isArray(data) ? data : []
    }
    return data !== null && typeof data === "object" && !Array.isArray(data) ? data : {}
}

// What is saved for the colors of the applications: a JSON list of up to five
// "#rrggbb" or "" (the default of that place)
function appColorList(text) {
    var saved = _parse(text, true)
    var out = []
    for (var i = 0; i < APP_COLOR_COUNT; i++) {
        out.push(i < saved.length ? validColor(saved[i]) : "")
    }
    return out
}

// The five colors in use: the chosen ones, the default where none was chosen
function appPalette(text) {
    var chosen = appColorList(text)
    return chosen.map(function (c, i) {
        return c !== "" ? c : DEFAULT_APP_COLORS[i]
    })
}

// The colors chosen for single applications: { appKey: "#rrggbb" }
function appColorMap(text) {
    var saved = _parse(text, false)
    var out = {}
    for (var key in saved) {
        if (Object.prototype.hasOwnProperty.call(saved, key) && validColor(saved[key]) !== "") {
            out[String(key).trim().toLowerCase()] = validColor(saved[key])
        }
    }
    return out
}

// The text to save after the color of an application was set (`color` "" = automatic)
function setAppColorFor(text, key, color) {
    var map = appColorMap(text)
    var id = String(key || "").trim().toLowerCase()
    if (id === "") {
        return text
    }
    var c = validColor(color)
    if (c === "") {
        delete map[id]
    } else {
        map[id] = c
    }
    return Object.keys(map).length === 0 ? "" : JSON.stringify(map)
}

// The color of each of the applications `keys` (the most used first): the one chosen
// for that application, or else the next of `palette`. An application with a color
// of its own does not use up a place of the palette, so the others keep their order.
function assignAppColors(keys, palette, overrides) {
    var out = []
    var p = 0
    for (var i = 0; i < keys.length; i++) {
        var own = overrides && Object.prototype.hasOwnProperty.call(overrides, keys[i]) ? overrides[keys[i]] : ""
        out.push(own !== "" ? own : palette[p++ % palette.length])
    }
    return out
}

// The colors of the slices of the pie chart, which has its own defaults (see
// Usage.PIE_SLICE_COLORS) but follows the colors the user chose
function piePalette(text, pieDefaults) {
    var chosen = appColorList(text)
    return pieDefaults.map(function (def, i) {
        return i < chosen.length && chosen[i] !== "" ? chosen[i] : def
    })
}

// The text to save after the color at `index` was set (`color` "" = back to the
// default). Nothing at all when every color is the default.
function setAppColor(text, index, color) {
    var list = appColorList(text)
    if (index < 0 || index >= list.length) {
        return text
    }
    list[index] = validColor(color)
    return list.every(function (c) { return c === "" }) ? "" : JSON.stringify(list)
}

// The colors the user chose for categories: { id: "#rrggbb" }
function categoryOverrides(text) {
    var saved = _parse(text, false)
    var out = {}
    for (var id in saved) {
        if (Object.prototype.hasOwnProperty.call(saved, id) && validColor(saved[id]) !== "") {
            out[id] = validColor(saved[id])
        }
    }
    return out
}

function setCategoryColor(text, id, color) {
    var map = categoryOverrides(text)
    var c = validColor(color)
    if (c === "") {
        delete map[id]
    } else {
        map[id] = c
    }
    return Object.keys(map).length === 0 ? "" : JSON.stringify(map)
}

// ── Dates ───────────────────────────────────────────────────────────

// Qt date formats of each style, for four kinds of date:
//   long       a whole date as a title          Friday, 4 December 2026
//   short      a day and month                  4 Dec
//   shortYear  a day, month and year            4 Dec 2026
//   month      a month                          December 2026
// "system" is what the widget always did: the locale's long date, and the others
// as written in English order. null for the long date of "system" means "use the
// locale's long format" (the caller has the Locale enum).
var DATE_STYLES = {
    system: { long: null, short: "d MMM", shortYear: "d MMM yyyy", month: "MMMM yyyy" },
    dmy: { long: "dddd, d MMMM yyyy", short: "d MMM", shortYear: "d MMM yyyy", month: "MMMM yyyy" },
    mdy: { long: "dddd, MMMM d, yyyy", short: "MMM d", shortYear: "MMM d, yyyy", month: "MMMM yyyy" },
    iso: { long: "yyyy-MM-dd", short: "MM-dd", shortYear: "yyyy-MM-dd", month: "yyyy-MM" },
    dotted: { long: "ddd, dd.MM.yyyy", short: "dd.MM.", shortYear: "dd.MM.yyyy", month: "MM.yyyy" }
}
var DATE_STYLE_IDS = ["system", "dmy", "mdy", "iso", "dotted"]

function normalizeDateStyle(style) {
    return DATE_STYLE_IDS.indexOf(style) >= 0 ? style : "system"
}

// The Qt format for a kind of date in a style, or null for the locale's long format
function dateFormat(style, kind) {
    var set = DATE_STYLES[normalizeDateStyle(style)]
    return Object.prototype.hasOwnProperty.call(set, kind) ? set[kind] : set.short
}

// ── Times ───────────────────────────────────────────────────────────

var TIME_STYLE_IDS = ["system", "24h", "12h"]

function normalizeTimeStyle(style) {
    return TIME_STYLE_IDS.indexOf(style) >= 0 ? style : "system"
}

// Does a Qt time format (QLocale::timeFormat) show AM/PM? "h:mm AP", "hh:mm a" do.
function localeUses12Hours(qtTimeFormat) {
    var s = String(qtTimeFormat || "").replace(/'[^']*'/g, "")
    return /(^|[^A-Za-z])(ap|a)([^A-Za-z]|$)/i.test(s)
}

function _pad(n) {
    return (n < 10 ? "0" : "") + n
}

// A whole hour of the day (0-24; 24 is midnight at the end of the day) as a time
function hourText(hour, use12, amText, pmText) {
    // The end of a schedule that runs to the end of the day is "24:00" (the editor)
    if (!use12 && Math.floor(hour) === 24) {
        return "24:00"
    }
    var h = ((Math.floor(hour) % 24) + 24) % 24
    if (!use12) {
        return _pad(h) + ":00"
    }
    var am = h < 12
    var shown = h % 12 === 0 ? 12 : h % 12
    return shown + ":00 " + (am ? (amText || "AM") : (pmText || "PM"))
}

// ── Durations ───────────────────────────────────────────────────────

var DURATION_STYLE_IDS = ["words", "short", "clock"]

function normalizeDurationStyle(style) {
    return DURATION_STYLE_IDS.indexOf(style) >= 0 ? style : "words"
}

// "2:05:09": hours (as many as there are), minutes and seconds
function clockDuration(secs) {
    var total = Math.max(0, Math.floor(secs || 0))
    var h = Math.floor(total / 3600)
    var m = Math.floor((total % 3600) / 60)
    var s = total % 60
    return h + ":" + _pad(m) + ":" + _pad(s)
}

// "2h 5m", "8m", "42s": units are given in (they are translated)
function shortDuration(secs, hourLabel, minuteLabel, secondLabel) {
    var total = Math.max(0, Math.floor(secs || 0))
    var h = Math.floor(total / 3600)
    var m = Math.floor((total % 3600) / 60)
    var s = total % 60
    if (h > 0) {
        return m > 0 ? h + hourLabel + " " + m + minuteLabel : h + hourLabel
    }
    if (m > 0) {
        return m + minuteLabel
    }
    return s + secondLabel
}

// ── Excluded applications ───────────────────────────────────────────

// The applications left out of the monitoring, as saved: a JSON list of { key, name }.
// Keys are the lowercase ids used everywhere else (see Usage.normalizeAppId).
function parseExcluded(text) {
    var list = _parse(text, true)
    var out = []
    var seen = {}
    for (var i = 0; i < list.length; i++) {
        var item = list[i]
        var key = item && typeof item === "object" ? String(item.key || "").trim().toLowerCase() : String(item || "").trim().toLowerCase()
        if (key.length > 8 && key.slice(-8) === ".desktop") {
            key = key.slice(0, -8)
        }
        if (key === "" || seen[key] === true) {
            continue
        }
        seen[key] = true
        out.push({ key: key, name: item && typeof item === "object" && item.name ? String(item.name) : key })
    }
    return out
}

function excludedKeys(text) {
    return parseExcluded(text).map(function (a) { return a.key })
}

function addExcluded(text, app) {
    var list = parseExcluded(text)
    var key = String(app && app.key ? app.key : "").trim().toLowerCase()
    if (key === "" || list.some(function (a) { return a.key === key })) {
        return text
    }
    list.push({ key: key, name: app.name || key })
    return JSON.stringify(list)
}

function removeExcluded(text, key) {
    var list = parseExcluded(text).filter(function (a) { return a.key !== key })
    return list.length === 0 ? "" : JSON.stringify(list)
}
