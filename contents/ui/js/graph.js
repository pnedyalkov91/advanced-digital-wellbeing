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

// Maths of the usage graphs (UsageGraph.qml): the value axis and the smoothed lines.

// Durations an axis line can be at (seconds): 10 s ... 100 days
var STEPS = [10, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200, 10800, 21600, 43200,
    86400, 172800, 432000, 864000, 1728000, 4320000, 8640000]

// The value axis for values up to `maxSecs`: { max, step, ticks }. The step is the
// smallest nice duration that needs at most `maxTicks` lines; max is a whole number
// of steps (at least one), ticks are the lines above zero.
function niceScale(maxSecs, maxTicks) {
    var limit = maxTicks > 0 ? maxTicks : 3
    var top = STEPS[STEPS.length - 1]
    // Beyond the biggest step (a year of use can pass 100 days): whole multiples of it
    var step = Math.ceil(maxSecs / limit / top) * top
    for (var i = 0; i < STEPS.length; i++) {
        if (Math.ceil(maxSecs / STEPS[i]) <= limit) {
            step = STEPS[i]
            break
        }
    }
    var count = Math.max(1, Math.ceil(maxSecs / step - 1e-9))
    var ticks = []
    for (var t = 1; t <= count; t++) {
        ticks.push(t * step)
    }
    return { max: count * step, step: step, ticks: ticks }
}

// A smooth line through `values` (one value per slot) as equally spaced samples:
// `sub` samples per slot step, so sample j lies at slot position j / sub. The curve is
// a monotone cubic (Fritsch-Carlson): it never goes above the highest or below the
// lowest neighbouring value, so a quiet hour next to a busy one does not dip below
// zero. One value or `sub` of 1 gives the values themselves.
function smooth(values, sub) {
    var n = values.length
    var per = sub > 1 ? Math.floor(sub) : 1
    if (n < 3 || per === 1) {
        return values.slice()
    }
    var d = []
    var m = []
    var i
    for (i = 0; i < n - 1; i++) {
        d.push(values[i + 1] - values[i])
    }
    m.push(d[0])
    for (i = 1; i < n - 1; i++) {
        m.push(d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2)
    }
    m.push(d[n - 2])
    for (i = 0; i < n - 1; i++) {
        if (d[i] === 0) {
            m[i] = 0
            m[i + 1] = 0
            continue
        }
        var a = m[i] / d[i]
        var b = m[i + 1] / d[i]
        var h = a * a + b * b
        if (h > 9) {
            var tau = 3 / Math.sqrt(h)
            m[i] = tau * a * d[i]
            m[i + 1] = tau * b * d[i]
        }
    }
    var out = []
    for (i = 0; i < n - 1; i++) {
        for (var k = 0; k < per; k++) {
            var t = k / per
            var t2 = t * t
            var t3 = t2 * t
            out.push((2 * t3 - 3 * t2 + 1) * values[i] + (t3 - 2 * t2 + t) * m[i] + (-2 * t3 + 3 * t2) * values[i + 1] + (t3 - t2) * m[i + 1])
        }
    }
    out.push(values[n - 1])
    return out
}
