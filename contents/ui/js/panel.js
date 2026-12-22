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

// What the widget shows in the panel next to its icon (Appearance > Panel > Items).
//
// The user chooses which items are shown, in what order, and a few options for each.
// That is saved as JSON in the `panelItems` setting:
//   [ { id, enabled, icon, label, count, mode } ]  (in the order on screen)
//
//   id       what the item is, one of ITEMS
//   enabled  shown in the panel
//   icon     an icon in front of the text (the goal's flag, an application's icon, ...)
//   label    the name in front of the value ("Goal", "Firefox", "Internet", ...)
//   count    how many entries a list item shows (timers, applications, categories)
//   mode     "used" ("1h 20m / 2h") or "left" ("40m left"); goal and timers only
//
// An empty setting is the default list. A saved list from an older version that lacks
// an item gets it appended with its defaults, so new items show up in the editor.

var ITEMS = ["screenTime", "goal", "timers", "topApps", "topCategories", "focus"]

var MAX_COUNT = 5

var DEFAULTS = {
    screenTime: { enabled: true, icon: false, label: false, count: 1, mode: "used" },
    goal: { enabled: false, icon: false, label: true, count: 1, mode: "used" },
    timers: { enabled: false, icon: true, label: true, count: 2, mode: "used" },
    topApps: { enabled: false, icon: true, label: true, count: 2, mode: "used" },
    topCategories: { enabled: false, icon: true, label: true, count: 2, mode: "used" },
    focus: { enabled: false, icon: true, label: false, count: 1, mode: "used" }
}

// The items that list several entries, and the ones that can count down
function hasCount(id) {
    return id === "timers" || id === "topApps" || id === "topCategories"
}

function hasMode(id) {
    return id === "goal" || id === "timers"
}

function _bool(value, fallback) {
    return typeof value === "boolean" ? value : fallback
}

// One item with every field valid; `raw` is what was saved (or nothing)
function normalizeItem(id, raw) {
    var base = DEFAULTS[id]
    var src = raw && typeof raw === "object" ? raw : {}
    var count = Math.floor(Number(src.count))
    return {
        id: id,
        enabled: _bool(src.enabled, base.enabled),
        icon: _bool(src.icon, base.icon),
        label: _bool(src.label, base.label),
        count: count >= 1 ? Math.min(MAX_COUNT, count) : base.count,
        mode: src.mode === "left" || src.mode === "used" ? src.mode : base.mode
    }
}

// The saved text -> the list of all items, in the saved order
function parse(text) {
    var saved = []
    try {
        var value = JSON.parse(text || "[]")
        saved = Array.isArray(value) ? value : []
    } catch (e) {
        saved = []
    }
    var list = []
    var seen = {}
    for (var i = 0; i < saved.length; i++) {
        var id = saved[i] ? saved[i].id : ""
        if (ITEMS.indexOf(id) >= 0 && !seen[id]) {
            seen[id] = true
            list.push(normalizeItem(id, saved[i]))
        }
    }
    for (var j = 0; j < ITEMS.length; j++) {
        if (!seen[ITEMS[j]]) {
            list.push(normalizeItem(ITEMS[j], null))
        }
    }
    return list
}

// The list -> the text to save; the default list is saved as nothing
function serialize(list) {
    var clean = []
    for (var i = 0; i < list.length; i++) {
        clean.push(normalizeItem(list[i].id, list[i]))
    }
    var text = JSON.stringify(clean)
    return text === JSON.stringify(parse("")) ? "" : text
}

// Only the items that are turned on
function enabledItems(text) {
    return parse(text).filter(function (item) {
        return item.enabled
    })
}
