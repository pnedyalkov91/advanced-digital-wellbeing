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
import org.kde.kirigami as Kirigami

// Keeps content clear of a native (overlay) vertical ScrollBar.
//
// Attached QtQuick.Controls ScrollBars draw on top of a Flickable/ListView, so
// content that spans the full width ends up underneath the bar. Bind the
// content width (or the ListView width) to `current`: it is `gap` while the
// content is taller than the view (a bar is shown) and 0 otherwise.
//
// A plain ScrollView is deliberately not used: styled ScrollViews pad their
// content by the scrollbar size, which can create binding loops.
//
// Narrowing the content can re-wrap text and change its height, which could in
// turn flip the state back. The flag is therefore set from change handlers, not
// bound, and after a few quick flips it is locked on until things settle.
//
// Usage:
//     ScrollGap { id: scrollGap; flickable: myFlickable }
//     ... width: myFlickable.width - scrollGap.current
Item {
    id: guard

    // The Flickable (or ListView) whose scrollbar needs a gap
    property Flickable flickable: null
    // Width reserved for the scrollbar
    property real gap: Math.round(Kirigami.Units.gridUnit * 1.35)

    // Gap to apply right now
    readonly property real current: showGap ? gap : 0

    property bool showGap: false
    property int flips: 0
    property bool locked: false

    visible: false
    width: 0
    height: 0

    function update() {
        if (locked || !flickable || flickable.height <= 0) {
            return
        }
        // Small tolerance so sub-pixel rounding does not toggle the bar
        var want = flickable.contentHeight > flickable.height + 0.5
        if (want === showGap) {
            return
        }
        if (flips >= 3) {
            showGap = true
            locked = true
            flipReset.restart()
            return
        }
        flips++
        flipReset.restart()
        showGap = want
    }

    Connections {
        target: guard.flickable
        function onContentHeightChanged() {
            guard.update()
        }
        function onHeightChanged() {
            guard.update()
        }
    }

    Timer {
        id: flipReset
        interval: 600
        onTriggered: {
            guard.flips = 0
            if (guard.locked) {
                guard.locked = false
                guard.update()
            }
        }
    }

    Component.onCompleted: update()
}
