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

// The layout of the tabs that can be edited (Dashboard and Reports): which sections
// are on the page, in which order, and how the graph sections are drawn.
//
// The section ids are fixed. What the user chose is saved as one JSON text in the
// config ("dashboardLayout" and "reportsLayout"):
//
//   { "order":  ["screen", "goal", ...],      the sections on the page, top to bottom
//     "hidden": ["calendar"],                 sections the user removed
//     "styles": { "categories": "bars" } }    graphs of these sections drawn as bars
//
// An empty text is the default layout. Older versions saved just the list of ids; that
// is still read (as the order).

var DASHBOARD_ORDER = ["screen", "goal", "timers", "focus", "categories", "apps", "calendar"]
var REPORTS_ORDER = ["screen", "focus", "categories", "apps"]

var STYLES = ["lines", "bars"]

function _list(value) {
    return Array.isArray(value) ? value : []
}

// What a saved text holds: { order, hidden, styles }, each one valid in itself (ids
// are checked against the defaults later, see mergeOrder).
function parse(saved) {
    var data = null
    try {
        data = typeof saved === "string" ? (saved === "" ? null : JSON.parse(saved)) : saved
    } catch (e) {
        data = null
    }
    var order = []
    var hidden = []
    var styles = {}
    if (Array.isArray(data)) {
        order = data
    } else if (data && typeof data === "object") {
        order = _list(data.order)
        hidden = _list(data.hidden)
        if (data.styles && typeof data.styles === "object" && !Array.isArray(data.styles)) {
            for (var id in data.styles) {
                if (STYLES.indexOf(data.styles[id]) >= 0) {
                    styles[id] = data.styles[id]
                }
            }
        }
    }
    return { order: order, hidden: hidden, styles: styles }
}

// The hidden ids that are sections of this page, once each
function validHidden(hidden, defaults) {
    var base = defaults || DASHBOARD_ORDER
    var out = []
    for (var i = 0; i < hidden.length; i++) {
        if (base.indexOf(hidden[i]) >= 0 && out.indexOf(hidden[i]) < 0) {
            out.push(hidden[i])
        }
    }
    return out
}

// The saved order made complete and valid: unknown ids (a section that was removed
// from the widget, like the old "hours" and "chart") and repeats are dropped, and a
// section the saved order does not know (added by a newer version) goes right after
// the section that comes before it in the default order, or first when none does.
// Sections in `hidden` are not on the page; they are neither kept nor added.
function mergeOrder(saved, defaults, hidden) {
    var base = defaults || DASHBOARD_ORDER
    var skip = hidden || []
    var list = _list(saved)
    var out = []
    for (var i = 0; i < list.length; i++) {
        if (base.indexOf(list[i]) >= 0 && out.indexOf(list[i]) < 0 && skip.indexOf(list[i]) < 0) {
            out.push(list[i])
        }
    }
    for (var j = 0; j < base.length; j++) {
        if (out.indexOf(base[j]) < 0 && skip.indexOf(base[j]) < 0) {
            // After the nearest section before it (in the default order) that is on
            // the page, or first when there is none
            var at = 0
            for (var k = j - 1; k >= 0; k--) {
                var found = out.indexOf(base[k])
                if (found >= 0) {
                    at = found + 1
                    break
                }
            }
            out.splice(at, 0, base[j])
        }
    }
    return out
}

// A copy of `order` with the item at `from` moved to `to`.
function move(order, from, to) {
    var out = order.slice()
    if (from < 0 || from >= out.length || to < 0 || to >= out.length || from === to) {
        return out
    }
    out.splice(to, 0, out.splice(from, 1)[0])
    return out
}

// What is saved: nothing at all for the default layout.
function serialize(order, defaults, hidden, styles) {
    var base = defaults || DASHBOARD_ORDER
    var gone = validHidden(hidden || [], base)
    var styled = {}
    var any = false
    for (var id in (styles || {})) {
        if (base.indexOf(id) >= 0 && STYLES.indexOf(styles[id]) >= 0) {
            styled[id] = styles[id]
            any = true
        }
    }
    var standard = base.filter(id => gone.indexOf(id) < 0)
    if (gone.length === 0 && !any && order.join("|") === standard.join("|")) {
        return ""
    }
    var out = { order: order }
    if (gone.length > 0) {
        out.hidden = gone
    }
    if (any) {
        out.styles = styled
    }
    return JSON.stringify(out)
}
