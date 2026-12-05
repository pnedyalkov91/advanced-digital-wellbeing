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
import QtGraphs

// Qt Graphs backend of UsageGraph (GraphsView + LineSeries, Qt 6.8 and newer), set up
// like the weather widget's History chart. On older Qt this file fails to compile (no
// GraphsView), which is how the dispatcher learns to move on to the next backend.
//
// The axes are in slot units: x runs from -0.5 to count - 0.5, so slot i is at x = i, and
// the points of a line are (j / sub, value). Six series are declared; the ones beyond the
// number of lines stay empty and hidden.
Item {
    id: root

    property var host: null

    // The view is a little taller than the plot at both ends, so that a line along
    // the zero line or the top one is drawn whole, not cut in half by the plot's edge
    readonly property real pad: 3
    readonly property real yMax: host ? Math.max(1, host.scale.max) : 1
    readonly property real yPad: height > 0 ? yMax * pad / height : 0
    readonly property int count: host ? host.count : 0
    readonly property var lines: [line0, line1, line2, line3, line4, line5]

    function lineColor(i) {
        return host && i < host.curves.length ? host.curves[i].color : "transparent";
    }

    function rebuild() {
        for (var i = 0; i < lines.length; i++) {
            lines[i].clear();
            if (!host || i >= host.curves.length) {
                continue;
            }
            var ys = host.curves[i].ys;
            for (var j = 0; j < ys.length; j++) {
                lines[i].append(j / host.sub, ys[j]);
            }
        }
    }

    Connections {
        target: root.host
        function onCurvesChanged() {
            root.rebuild();
        }
    }

    Component.onCompleted: rebuild()

    GraphsView {
        id: view
        x: 0
        y: -root.pad
        width: root.width
        height: root.height + 2 * root.pad
        marginLeft: 0
        marginRight: 0
        marginTop: 0
        marginBottom: 0
        clip: true

        theme: GraphsTheme {
            gridVisible: false
            backgroundVisible: false
            plotAreaBackgroundVisible: false
        }

        axisX: ValueAxis {
            visible: false
            lineVisible: false
            min: -0.5
            max: root.count - 0.5
        }
        axisY: ValueAxis {
            visible: false
            lineVisible: false
            min: -root.yPad
            max: root.yMax + root.yPad
        }

        LineSeries {
            id: line0
            visible: !!root.host && root.host.curves.length > 0
            color: root.lineColor(0)
            width: 2.5
        }
        LineSeries {
            id: line1
            visible: !!root.host && root.host.curves.length > 1
            color: root.lineColor(1)
            width: 2.5
        }
        LineSeries {
            id: line2
            visible: !!root.host && root.host.curves.length > 2
            color: root.lineColor(2)
            width: 2.5
        }
        LineSeries {
            id: line3
            visible: !!root.host && root.host.curves.length > 3
            color: root.lineColor(3)
            width: 2.5
        }
        LineSeries {
            id: line4
            visible: !!root.host && root.host.curves.length > 4
            color: root.lineColor(4)
            width: 2.5
        }
        LineSeries {
            id: line5
            visible: !!root.host && root.host.curves.length > 5
            color: root.lineColor(5)
            width: 2.5
        }
    }
}
