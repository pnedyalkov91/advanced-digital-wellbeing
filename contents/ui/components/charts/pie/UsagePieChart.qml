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
import "../../../js/usage.js" as Usage

// Donut chart with a swappable drawing backend, picked like the weather
// widget's charts:
//
//   1. Qt Graphs   (import QtGraphs, GraphsView/PieSeries - Qt 6.8 and newer)
//   2. KQuickCharts (import org.kde.quickcharts - KDE Frameworks, any Qt 6)
//   3. Canvas      (always available, last resort)
//
// A backend is a separate file loaded by URL. If it fails to load (module not
// installed, or Qt too old to have GraphsView) the next one is tried, so no Qt
// version number is ever compared.
//
// This file owns everything that must look the same whatever draws the ring:
// size, the empty-state ring, dimming of non-hovered slices and hover hit-testing.
// Backends only paint `values` / `colors` inside `outerRadius` / `thickness`.
//
//   slices:      [{ fraction, color }], fractions adding up to 1
//   activeIndex: slice kept at full strength, the others are dimmed (-1 = none)
//   sliceHovered(index): emitted while the pointer moves over the ring (-1 = none)
Item {
    id: pie

    property var slices: []
    property int activeIndex: -1
    property real thicknessRatio: 0.34

    signal sliceHovered(int index)

    readonly property real outerRadius: Math.max(0, Math.min(width, height) / 2 - 3)
    readonly property real thickness: outerRadius * thicknessRatio
    readonly property color trackColor: Qt.alpha(Kirigami.Theme.textColor, 0.08)

    // What the backends paint
    readonly property var values: slices.map(s => s.fraction)
    readonly property var colors: slices.map((s, i) => activeIndex < 0 || activeIndex === i ? s.color : Qt.alpha(s.color, 0.4))

    // Backend selection: cleared when a backend fails to load.
    property bool graphsUsable: true
    property bool kqcUsable: true
    readonly property string backend: graphsUsable ? "graphs" : (kqcUsable ? "kqc" : "canvas")
    readonly property var backendFiles: ({
            graphs: "PieChartGraphs.qml",
            kqc: "PieChartKQC.qml",
            canvas: "PieChartCanvas.qml"
        })

    function loadBackend() {
        loader.setSource(backendFiles[backend], {
            host: pie
        });
    }

    function backendFailed() {
        if (backend === "graphs") {
            console.warn("DigitalWellbeing: Qt Graphs pie unavailable, trying KQuickCharts");
            graphsUsable = false;
        } else if (backend === "kqc") {
            console.warn("DigitalWellbeing: KQuickCharts unavailable, drawing the pie on a Canvas");
            kqcUsable = false;
        }
    }

    onBackendChanged: loadBackend()
    Component.onCompleted: loadBackend()

    // Slice under a point in this item's coordinates, or -1.
    function sliceAtPoint(x, y) {
        var dx = x - width / 2;
        var dy = y - height / 2;
        var r = Math.sqrt(dx * dx + dy * dy);
        if (r < outerRadius - thickness - 4 || r > outerRadius + 4) {
            return -1;
        }
        // 0 at 12 o'clock, clockwise
        var angle = Math.atan2(dy, dx) + Math.PI / 2;
        if (angle < 0) {
            angle += 2 * Math.PI;
        }
        return Usage.pieSliceAt(slices, angle / (2 * Math.PI));
    }

    // Empty track, only while there is no data: behind slices it would show as a
    // faint outline around the ring.
    Rectangle {
        visible: pie.slices.length === 0
        anchors.centerIn: parent
        width: pie.outerRadius * 2
        height: width
        radius: width / 2
        color: "transparent"
        border.width: pie.thickness
        border.color: pie.trackColor
    }

    Loader {
        id: loader
        anchors.fill: parent

        onStatusChanged: {
            if (status === Loader.Error) {
                // Not synchronously: the failing component is still being torn down.
                Qt.callLater(pie.backendFailed);
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: mouse => pie.sliceHovered(pie.sliceAtPoint(mouse.x, mouse.y))
        onExited: pie.sliceHovered(-1)
    }
}
