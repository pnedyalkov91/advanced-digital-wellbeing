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

// Qt Graphs backend of UsagePieChart (GraphsView + PieSeries, Qt 6.8 and newer).
// On older Qt this file fails to compile (no GraphsView), which is how the
// dispatcher learns to move on to the next backend.
Item {
    id: root

    property var host: null

    readonly property real outer: host ? host.outerRadius : 0
    readonly property real thick: host ? host.thickness : 0

    // Qt 6.8.x reserves about 60 px on every side of a GraphsView that the pie
    // cannot use (measured on 6.8.0 - 6.8.3), so the pie is only as large as
    // the view minus 120 px. From 6.9 on the pie fills the view. `plotArea`
    // was added in 6.9 and serves as the feature test; the view is enlarged
    // on 6.8 so the ring ends up the same size everywhere.
    readonly property real reservedByView: "plotArea" in view ? 0 : 120

    function rebuild() {
        series.clear();
        if (!host) {
            return;
        }
        var values = host.values;
        for (var i = 0; i < values.length; i++) {
            series.append("", values[i]);
        }
        recolor();
    }

    function recolor() {
        if (!host || series.count !== host.colors.length) {
            return;
        }
        for (var i = 0; i < series.count; i++) {
            var slice = series.at(i);
            slice.color = host.colors[i];
            // A slice is outlined in the theme's accent color by default. Qt 6.9+
            // ignores a zero width or a transparent border, so the border gets the
            // slice's own color, which makes it part of the slice.
            slice.borderWidth = 0;
            slice.borderColor = host.colors[i];
            slice.labelVisible = false;
        }
    }

    Connections {
        target: root.host
        function onValuesChanged() {
            root.rebuild();
        }
        function onColorsChanged() {
            root.recolor();
        }
    }

    Component.onCompleted: rebuild()

    GraphsView {
        id: view
        anchors.centerIn: parent
        width: root.outer * 2 + root.reservedByView
        height: width
        marginTop: 0
        marginBottom: 0
        marginLeft: 0
        marginRight: 0

        theme: GraphsTheme {
            backgroundVisible: false
            plotAreaBackgroundVisible: false
        }

        PieSeries {
            id: series
            pieSize: 1.0
            holeSize: root.outer > 0 ? Math.max(0, 1 - root.thick / root.outer) : 0
            startAngle: 0
            endAngle: 360
        }
    }
}
