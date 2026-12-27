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

import QtQuick
import "../../js/focus.js" as Focus

// The entries of a template box: the templates of lengths (see Focus.TEMPLATES), then
// "Custom". Shared by the box of the settings and the chip of the popup.
QtObject {
    readonly property var names: ({
            "15-3": i18n("Short sprints"),
            "25-5": i18n("Pomodoro"),
            "50-10": i18n("Long focus"),
            "90-20": i18n("Deep work")
        })
    readonly property var keys: Focus.TEMPLATES.map(t => t.key).concat("custom")
    readonly property var labels: Focus.TEMPLATES.map(t => {
        var lengths = i18n("%1 / %2", t.focusMin, t.shortMin);
        return names[t.key] !== undefined ? lengths + " · " + names[t.key] : lengths;
    }).concat(i18n("Custom"))

    // The entry of a template key, "" being own lengths
    function indexOf(template) {
        return keys.indexOf(template === "" ? "custom" : template);
    }
}
