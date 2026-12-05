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

// Display helpers. Unit labels are passed in so the callers can localize them
// with i18nc() (i18n is not available inside a .pragma library).

// 7500 -> "2h 5m", 300 -> "5m", 42 -> "42s"
function formatDuration(secs, hourLabel, minuteLabel, secondLabel) {
    var total = Math.max(0, Math.floor(secs || 0))
    var h = Math.floor(total / 3600)
    var m = Math.floor((total % 3600) / 60)
    var s = total % 60
    if (h > 0) {
        // Whole hours: "2h", not "2h 0m"
        return m > 0 ? h + hourLabel + " " + m + minuteLabel : h + hourLabel
    }
    if (m > 0) {
        return m + minuteLabel
    }
    return s + secondLabel
}
