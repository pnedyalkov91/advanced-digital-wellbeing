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
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../charts/lines"

// The "Screen" group of the Dashboard and Reports, in one block: the time the screen
// was on, locked and off with its share (ScreenStats), and under it, when the period
// has several days, the same by day as a graph.
//
//   screen:     { on, locked, off, tracked } of the period, see Usage.screenForPeriod()
//   report:     Usage.report() of the period, for the graph
//   showGraph:  false for a day: the screen state is only kept per day, so there is
//               nothing to draw by hour
//   graphStyle: "lines" | "bars", set by the section frame from the edit mode choice
//   hoverIndex / pointerMoved(index), drillable / barActivated(key): as SeriesGraph
ColumnLayout {
    id: group

    property string title: i18n("Screen")
    property var screen: null
    property var report: null
    property bool showGraph: false
    property string graphStyle: "lines"
    property int hoverIndex: -1
    property bool drillable: false

    signal pointerMoved(int index)
    signal barActivated(string key)

    visible: screen !== null && screen !== undefined && screen.tracked >= 1
    spacing: Kirigami.Units.largeSpacing

    GroupHeader {
        title: group.title
        Layout.fillWidth: true
    }

    ScreenStats {
        screen: group.screen
        Layout.fillWidth: true
    }

    SeriesGraph {
        kind: "screen"
        title: ""
        visible: group.showGraph && available
        report: group.report
        graphStyle: group.graphStyle
        hoverIndex: group.hoverIndex
        drillable: group.drillable
        onPointerMoved: index => group.pointerMoved(index)
        onBarActivated: key => group.barActivated(key)
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? implicitHeight : 0
    }
}
