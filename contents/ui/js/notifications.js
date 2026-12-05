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

// Helpers for the notification messages. The messages are templates with
// {placeholders} ({name}, {used}, {limit}, {left}, {end}); the user's own versions
// are kept in the config as one JSON object { messageKey: { title, text } } and a
// message that is not in it uses the translated default.

// Puts the values into a template. A placeholder with no value stays as written.
function fill(template, values) {
    return String(template === undefined || template === null ? "" : template).replace(/\{(\w+)\}/g, function (whole, key) {
        return Object.prototype.hasOwnProperty.call(values, key) ? String(values[key]) : whole
    })
}

// Stored JSON -> { messageKey: { title, text } }; anything else gives {}.
function parseTexts(json) {
    try {
        var data = JSON.parse(json)
        return data && typeof data === "object" && !Array.isArray(data) ? data : {}
    } catch (e) {
        return {}
    }
}

// The user's text for one field ("title" or "text") of a message, "" when not set.
function custom(texts, key, field) {
    var entry = Object.prototype.hasOwnProperty.call(texts, key) ? texts[key] : null
    return entry && typeof entry[field] === "string" ? entry[field] : ""
}

// A copy of `texts` with one field set; an empty value removes it, and a message
// left with nothing is removed. Returns the JSON to store.
function withText(texts, key, field, value) {
    var next = JSON.parse(JSON.stringify(texts))
    if (!Object.prototype.hasOwnProperty.call(next, key) || typeof next[key] !== "object" || next[key] === null) {
        next[key] = {}
    }
    if (value === "") {
        delete next[key][field]
    } else {
        next[key][field] = value
    }
    if (Object.keys(next[key]).length === 0) {
        delete next[key]
    }
    return JSON.stringify(next)
}

// A copy of `texts` without the message `key` (back to its default), as JSON.
function without(texts, key) {
    var next = JSON.parse(JSON.stringify(texts))
    delete next[key]
    return JSON.stringify(next)
}
