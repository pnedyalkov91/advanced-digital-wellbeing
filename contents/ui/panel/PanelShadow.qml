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
import Qt5Compat.GraphicalEffects

// The shadow of the panel text, as in the Advanced Weather Widget's panel: with a high
// spread DropShadow draws a smooth halo around every glyph (an anti-aliased outline),
// and with an offset it is a shadow.
//
// Kept in a file of its own that PanelText loads on demand: if Qt5Compat is not
// installed only the shadow is missing, not the whole panel.
DropShadow {
    id: shadow

    // The item that is shadowed, and the settings (set by PanelText)
    property Item target: null
    property real intensity: 0.8
    property color tint: "black"
    property int blur: 3
    property int dx: 0
    property int dy: 0

    source: target
    spread: intensity
    color: tint
    radius: blur
    samples: Math.min(32, blur * 2 + 1)
    horizontalOffset: dx
    verticalOffset: dy
    cached: true
}
