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
import QtQuick.Shapes
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../../../look"
import "../../format"
import "../../../js/graph.js" as Graph
import "../../../js/usage.js" as Usage

// One graph in the style of the advanced weather widget's charts: a legend on top, a
// value axis with grid lines, smooth lines with a dot per slot, a strip of bars below,
// and a hover cursor with a badge that lists the values of the slot under the pointer.
//
// This file owns everything that looks the same whatever paints the lines (axis, grid,
// legend, dots, cursor, badge, labels). The lines themselves are painted by a backend
// loaded by URL, picked like the weather widget's charts and the donut:
//
//   1. Qt Graphs   (UsageLinesGraphs.qml, Qt 6.8 and newer)
//   2. KQuickCharts (UsageLinesKQC.qml, KDE Frameworks)
//   3. Canvas      (UsageLinesCanvas.qml, always available)
//
// If a backend fails to load the next one is tried, so no version is compared.
//
//   slots:   the bars of Usage.report(): [{ key, secs, week?, from?, to? }]
//   unit:    "hour" | "day" | "week" | "month" (what a slot is)
//   series:  [{ id, label, color, values }], one value (seconds) per slot, as lines
//   stripValues: seconds per slot drawn as bars under the plot (null: no strip)
//   hoverIndex: slot under the pointer, -1 for none. Set by the owner so that graphs
//            stacked above each other show the same slot; the graph reports its own
//            pointer through pointerMoved(index)
//   drillable: a click opens the slot: barActivated(key)
//   barMode: the series are drawn as bars instead of lines: one bar per slot, the series
//            stacked on top of each other (in their colors), with rounded ends like
//            the bars of GNOME's Digital Wellbeing, with a dashed line and a
//            pill for the average of the slots that have had usage, like the weekly
//            charts of GNOME's and Samsung's screen time. The slot of the present
//            moment (highlightIndex) and the one under the pointer are emphasised.
//   showAverage: the average line of the bars (not worth it for the screen state, whose
//            slots always add up to the same time)
Item {
    id: graph
    DurationFormat {
        id: fmtDuration
    }

    // The graph under the pointer is above its neighbours, so that its badge, which can
    // be taller than the graph, is not hidden by the next one
    z: pointer.hovered ? 100 : 0

    property string title: ""
    property var slots: []
    property string unit: "day"
    property var series: []
    property var stripValues: null
    property color stripColor: Kirigami.Theme.highlightColor
    property string stripLabel: ""
    property int hoverIndex: -1
    property int highlightIndex: -1
    property bool drillable: false
    property bool barMode: false
    property bool showAverage: true
    // Said before the entries of the legend ("Legend: Firefox, ..."); empty for none
    property string legendLabel: i18n("Legend:")
    // The labels under the plot; a stack shows them under its last graph only
    property bool showLabels: true
    property real plotHeight: Math.round(Kirigami.Units.gridUnit * 7.5)

    signal pointerMoved(int index)
    signal barActivated(string key)

    readonly property int count: slots.length
    readonly property bool hasStrip: stripValues !== null && stripValues !== undefined

    // ── Layout ──────────────────────────────────────────────────
    // Width the bars and lines keep free at the left: the value labels (9h, 6h ...) are
    // drawn there, above their grid line, so the first bar does not cover them. The grid
    // lines themselves use the full width.
    readonly property real gutter: Math.ceil(axisProbe.width + Kirigami.Units.smallSpacing * 3)
    readonly property real plotWidth: Math.max(1, width - gutter)
    readonly property real step: count > 0 ? plotWidth / count : plotWidth
    // Room between the legend and the plot (the top value label sits in it)
    readonly property real legendHeight: legend.height + Math.round(Kirigami.Units.gridUnit * 1.2)
    readonly property real plotTop: legendHeight
    readonly property real stripGap: Kirigami.Units.largeSpacing
    readonly property real stripHeight: hasStrip ? Math.round(Kirigami.Units.gridUnit * 1.8) : 0
    readonly property real stripTop: plotTop + plotHeight + stripGap
    readonly property real labelsTop: plotTop + plotHeight + (hasStrip ? stripGap + stripHeight : 0) + Kirigami.Units.smallSpacing

    implicitHeight: labelsTop + (showLabels ? labelMetrics.height + Kirigami.Units.smallSpacing : 0)

    function xOf(index) {
        return gutter + (index + 0.5) * step;
    }

    // ── Values ──────────────────────────────────────────────────
    // Bars: the time of each slot with all the series together (the height of the
    // stack), and where each series starts in it (bases[series][slot])
    readonly property var totals: {
        var out = [];
        if (barMode) {
            for (var j = 0; j < count; j++) {
                var sum = 0;
                for (var i = 0; i < series.length; i++) {
                    sum += series[i].values[j] || 0;
                }
                out.push(sum);
            }
        }
        return out;
    }
    readonly property var bases: {
        var out = [];
        if (barMode) {
            var running = [];
            for (var j = 0; j < count; j++) {
                running.push(0);
            }
            for (var i = 0; i < series.length; i++) {
                out.push(running.slice());
                for (var k = 0; k < count; k++) {
                    running[k] += series[i].values[k] || 0;
                }
            }
        }
        return out;
    }

    readonly property real dataMax: {
        var m = 0;
        if (barMode) {
            for (var t = 0; t < totals.length; t++) {
                m = Math.max(m, totals[t]);
            }
            return m;
        }
        for (var i = 0; i < series.length; i++) {
            for (var j = 0; j < series[i].values.length; j++) {
                m = Math.max(m, series[i].values[j]);
            }
        }
        return m;
    }
    readonly property var scale: Graph.niceScale(dataMax, 3)

    // The average of the slots that have had usage, up to the present moment (a day
    // without any is not an average day, and a slot to come is not one yet)
    readonly property real average: {
        if (!barMode || !showAverage) {
            return 0;
        }
        var sum = 0;
        var active = 0;
        for (var i = 0; i < totals.length && i <= lastIndex; i++) {
            if (totals[i] >= 1) {
                sum += totals[i];
                active++;
            }
        }
        return active > 0 ? sum / active : 0;
    }
    readonly property real stripMax: {
        var m = 0;
        if (hasStrip) {
            for (var i = 0; i < stripValues.length; i++) {
                m = Math.max(m, stripValues[i]);
            }
        }
        return m;
    }

    function yOf(secs) {
        return plotTop + plotHeight - Math.max(0, Math.min(secs, scale.max)) / scale.max * plotHeight;
    }

    // Samples per slot of the smooth lines: more when the slots are far apart
    readonly property int sub: Math.max(1, Math.min(10, Math.ceil(step / 6)))

    // The last slot that has happened: a period that holds the present moment (the
    // highlighted slot) ends there, the slots after it have no values yet and no line
    readonly property int lastIndex: highlightIndex >= 0 ? highlightIndex : count - 1

    // What the backends paint: the lines (smooth, equally spaced samples; sample j lies
    // at slot position j / sub), up to lastIndex. More than maxLines series are not drawn.
    readonly property int maxLines: 6
    readonly property var curves: barMode ? [] : series.slice(0, maxLines).map(s => ({
                color: s.color,
                ys: Graph.smooth(s.values.slice(0, lastIndex + 1), sub)
            }))

    // Backend selection: cleared when a backend fails to load.
    property bool graphsUsable: true
    property bool kqcUsable: true
    readonly property string backend: graphsUsable ? "graphs" : (kqcUsable ? "kqc" : "canvas")
    readonly property var backendFiles: ({
            graphs: "UsageLinesGraphs.qml",
            kqc: "UsageLinesKQC.qml",
            canvas: "UsageLinesCanvas.qml"
        })

    function loadBackend() {
        // Reset first, so that a backend that fails after another one did is noticed
        loader.source = "";
        loader.setSource(backendFiles[backend], {
            host: graph
        });
    }

    function backendFailed() {
        if (backend === "graphs") {
            console.warn("DigitalWellbeing: Qt Graphs lines unavailable, trying KQuickCharts");
            graphsUsable = false;
        } else if (backend === "kqc") {
            console.warn("DigitalWellbeing: KQuickCharts unavailable, drawing the lines on a Canvas");
            kqcUsable = false;
        }
    }

    onBackendChanged: loadBackend()
    Component.onCompleted: loadBackend()

    // ── Labels ──────────────────────────────────────────────────
    readonly property font labelFont: Kirigami.Theme.smallFont
    // With room for it a week is "W44", else just "44"
    readonly property bool weekPrefix: step >= Kirigami.Units.gridUnit * 2.4

    function longestName(n, nameOf) {
        var longest = "";
        for (var i = 0; i < n; i++) {
            var name = nameOf(i);
            if (name.length > longest.length) {
                longest = name;
            }
        }
        return longest;
    }

    readonly property string longestMonth: longestName(12, i => Qt.locale().monthName(i, Locale.ShortFormat))
    readonly property string longestDay: longestName(7, i => Qt.locale().dayName(i, Locale.ShortFormat))

    TextMetrics {
        id: labelMetrics
        font: graph.labelFont
        text: "0"
    }

    // The widest value label, which sets the gutter
    TextMetrics {
        id: axisProbe
        font: graph.labelFont
        text: graph.scale.ticks.map(t => graph.axisText(t)).reduce((a, b) => b.length > a.length ? b : a, "0")
    }

    // A month's days are labelled with their number only: the weekday does not fit
    readonly property bool dayNumbers: unit === "day" && count > 7

    // The widest label there can be, to know how many fit
    TextMetrics {
        id: probe
        font: graph.labelFont
        text: graph.unit === "hour" ? "00" : (graph.unit === "week" ? (graph.weekPrefix ? "W00" : "00") : (graph.unit === "month" ? graph.longestMonth : (graph.dayNumbers ? "00" : graph.longestDay + " 28")))
    }

    // Every how many slots one is labelled: 1 when all labels fit
    readonly property int labelEvery: Math.max(1, Math.ceil((probe.width + Kirigami.Units.smallSpacing) / step))

    function barDate(key) {
        return unit === "month" ? Usage.parseMonthKey(key) : Usage.parseDateKey(key);
    }

    function shortLabel(bar) {
        if (unit === "hour") {
            return bar.key;
        }
        if (unit === "week") {
            return weekPrefix ? "W" + bar.week : String(bar.week);
        }
        var d = barDate(bar.key);
        if (unit === "month") {
            return Qt.locale().monthName(d.getMonth(), Locale.ShortFormat);
        }
        return Qt.locale().toString(d, dayNumbers ? "d" : "ddd d");
    }

    function longLabel(bar) {
        if (unit === "hour") {
            return Look.hourText(parseInt(bar.key, 10));
        }
        if (unit === "week") {
            var from = bar.from !== undefined ? bar.from : bar.key;
            var to = bar.to !== undefined ? bar.to : bar.key;
            var range = from === to ? Look.formatDate(Usage.parseDateKey(from), "short") : Look.formatDate(Usage.parseDateKey(from), "short") + " – " + Look.formatDate(Usage.parseDateKey(to), "short");
            return i18n("Week %1 (%2)", bar.week, range);
        }
        var d = barDate(bar.key);
        return unit === "month" ? Look.formatDate(d, "month") : Look.formatDate(d, "long");
    }

    // A duration on the value axis: 30m, 1h, 1h 30m, 2d
    function axisText(secs) {
        if (secs < 60) {
            return i18nc("@label chart axis, seconds", "%1s", Math.round(secs));
        }
        if (secs < 3600) {
            return i18nc("@label chart axis, minutes", "%1m", Math.round(secs / 60));
        }
        if (secs < 48 * 3600) {
            var h = Math.floor(secs / 3600);
            var m = Math.round((secs - h * 3600) / 60);
            return m > 0 ? i18nc("@label chart axis, hours and minutes", "%1h %2m", h, m) : i18nc("@label chart axis, hours", "%1h", h);
        }
        var d = Math.floor(secs / 86400);
        var rest = Math.round((secs - d * 86400) / 3600);
        return rest > 0 ? i18nc("@label chart axis, days and hours", "%1d %2h", d, rest) : i18nc("@label chart axis, days", "%1d", d);
    }

    // The corners of the part of a rounded bar between heights `from` and `to` (measured
    // from its top; the bar is w wide, h high, corners of radius r): down its left side,
    // and up its right side. Along a rounded corner a point is taken every eighth of r.
    function stripPoints(from, to, w, h, r) {
        var steps = 8;
        var ys = [from, to];
        for (var k = 1; k < steps; k++) {
            var top = r * k / steps;
            var bottom = h - r + r * k / steps;
            if (top > from && top < to) {
                ys.push(top);
            }
            if (bottom > from && bottom < to && bottom > r) {
                ys.push(bottom);
            }
        }
        ys.sort((p, q) => p - q);
        function inset(y) {
            var d = -1;
            if (y < r) {
                d = r - y;
            } else if (y > h - r) {
                d = y - (h - r);
            }
            return d < 0 ? 0 : r - Math.sqrt(Math.max(0, r * r - d * d));
        }
        var left = [];
        var right = [];
        for (var i = 0; i < ys.length; i++) {
            var x = inset(ys[i]);
            left.push(Qt.point(x, ys[i]));
            right.push(Qt.point(w - x, ys[i]));
        }
        right.reverse();
        return left.concat(right);
    }

    function indexAt(x) {
        return count > 0 ? Math.max(0, Math.min(count - 1, Math.floor((x - gutter) / step))) : -1;
    }

    // ── Legend ──────────────────────────────────────────────────
    Flow {
        id: legend
        width: parent.width
        spacing: Kirigami.Units.largeSpacing

        PlasmaComponents3.Label {
            visible: graph.title !== ""
            text: graph.title
            font.bold: true
        }

        PlasmaComponents3.Label {
            visible: graph.legendLabel !== ""
            text: graph.legendLabel
            font.pointSize: graph.labelFont.pointSize
            opacity: 0.6
        }

        Repeater {
            model: graph.series

            delegate: Row {
                id: entry

                required property var modelData

                spacing: Kirigami.Units.smallSpacing

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Kirigami.Units.gridUnit * 0.5
                    height: width
                    radius: width / 2
                    color: entry.modelData.color
                }

                PlasmaComponents3.Label {
                    text: entry.modelData.label
                    font.pointSize: graph.labelFont.pointSize
                    opacity: 0.85
                }
            }
        }
    }

    // ── Grid and value axis ─────────────────────────────────────
    Repeater {
        model: graph.scale.ticks

        delegate: Item {
            id: tick

            required property real modelData

            readonly property real lineY: graph.yOf(modelData)

            Rectangle {
                x: 0
                y: tick.lineY
                width: graph.width
                height: 1
                color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
            }

            // At the left end of its line, above it, in the gutter
            PlasmaComponents3.Label {
                x: Kirigami.Units.smallSpacing
                y: tick.lineY - height
                text: graph.axisText(tick.modelData)
                font.pointSize: graph.labelFont.pointSize
                opacity: 0.6
            }
        }
    }

    // The zero line
    Rectangle {
        x: 0
        y: graph.plotTop + graph.plotHeight
        width: graph.width
        height: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.3)
    }

    // ── The lines ───────────────────────────────────────────────
    Loader {
        id: loader
        active: !graph.barMode
        x: graph.gutter
        y: graph.plotTop
        width: graph.plotWidth
        height: graph.plotHeight

        onStatusChanged: {
            if (status === Loader.Error) {
                // Not synchronously: the failing component is still being torn down.
                Qt.callLater(graph.backendFailed);
            }
        }
    }

    // A dot per slot and line, left out when the slots are too close to read as dots
    readonly property real dotSize: Kirigami.Units.gridUnit * 0.4
    readonly property bool showDots: !barMode && step >= dotSize * 2.4

    Repeater {
        model: graph.showDots ? graph.curves.length : 0

        delegate: Repeater {
            id: dotSet

            required property int index

            readonly property var line: graph.series[index]

            model: graph.count

            delegate: Rectangle {
                required property int index

                readonly property real secs: dotSet.line.values[index] || 0
                readonly property bool hovered: index === graph.hoverIndex

                visible: index <= graph.lastIndex && (secs > 0 || hovered)
                width: hovered ? graph.dotSize * 1.5 : graph.dotSize
                height: width
                radius: width / 2
                x: graph.xOf(index) - width / 2
                y: graph.yOf(secs) - height / 2
                color: dotSet.line.color
                border.width: 1
                border.color: Kirigami.Theme.backgroundColor
            }
        }
    }

    // ── Bars and the average (barMode) ──────────────────────────
    // The outline of a bar is a rounded rectangle, like the bars of GNOME's Digital
    // Wellbeing; each segment (one series) is the part of it between two heights. A
    // segment is a polygon that follows the outline, so the corners are round whatever
    // the segments are, even a sliver at the top thinner than the corner.
    Repeater {
        model: graph.barMode ? graph.series.length : 0

        delegate: Repeater {
            id: segmentSet

            required property int index

            readonly property var line: graph.series[index]

            model: graph.count

            delegate: Shape {
                id: segment

                required property int index

                readonly property real secs: segmentSet.line.values[index] || 0
                readonly property real base: graph.bases[segmentSet.index] ? graph.bases[segmentSet.index][index] : 0
                readonly property bool onBottom: base <= 0
                readonly property bool emphasised: index === graph.highlightIndex || index === graph.hoverIndex

                // The whole bar, in whole pixels so that the segments meet without a seam
                readonly property real barTop: Math.round(graph.yOf(graph.totals[index]))
                readonly property real barBottom: Math.round(graph.yOf(0))
                readonly property real barHeight: Math.max(1, barBottom - barTop)
                // The bar fills its slot, leaving a 2 px gap to the next bar
                readonly property real barWidth: Math.max(2, graph.step - 2)
                readonly property real corner: Math.min(barWidth / 2, Math.round(Kirigami.Units.gridUnit * 0.35), barHeight / 2)

                // This segment, from its top to its bottom, measured from the top of the bar
                readonly property real fromY: Math.round(graph.yOf(base + secs)) - barTop
                readonly property real toY: Math.round(graph.yOf(base)) - barTop

                // The bars that are not the present one or the one under the pointer fade
                // towards the background. The fade is mixed into an opaque color, not
                // an opacity, so segments that overlap by a hair do not show.
                readonly property real strength: emphasised ? 1 : (graph.highlightIndex >= 0 || graph.hoverIndex >= 0 ? 0.55 : 0.85)
                readonly property color fill: Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(segmentSet.line.color, strength))

                visible: secs > 0 && index <= graph.lastIndex && toY - fromY >= 1
                x: graph.xOf(index) - barWidth / 2
                y: barTop
                width: barWidth
                height: barHeight
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: segment.fill
                    strokeColor: "transparent"
                    strokeWidth: -1

                    // Reaches half a pixel under the segment below it (drawn first), so no
                    // line of background shows between them
                    PathPolyline {
                        path: graph.stripPoints(segment.fromY, segment.toY + (segment.onBottom ? 0 : 0.5), segment.barWidth, segment.barHeight, segment.corner)
                    }
                }
            }
        }
    }

    // The dashed line of the average
    Shape {
        id: averageLine

        readonly property real lineY: graph.yOf(graph.average)

        visible: graph.barMode && graph.average > 0
        x: 0
        y: lineY
        width: graph.width
        height: 1
        z: 5

        ShapePath {
            strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.75)
            strokeWidth: 1.5
            strokeStyle: ShapePath.DashLine
            dashPattern: [4, 3]
            fillColor: "transparent"
            startX: 0
            startY: 0
            PathLine {
                x: averageLine.width
                y: 0
            }
        }
    }

    // ... and its pill at the right end, on the line
    Rectangle {
        id: averagePill

        visible: averageLine.visible
        z: 6
        x: graph.width - width
        y: averageLine.lineY - height / 2
        width: pillLabel.implicitWidth + Kirigami.Units.largeSpacing * 2
        height: pillLabel.implicitHeight + 2
        radius: height / 2
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.5)

        PlasmaComponents3.Label {
            id: pillLabel
            anchors.centerIn: parent
            text: i18nc("@label average usage in a chart, %1 is a duration like 2h 15m", "Avg. %1", graph.axisText(graph.average))
            font.pointSize: graph.labelFont.pointSize
        }
    }

    // ── Strip of bars (the total of each slot) ──────────────────
    PlasmaComponents3.Label {
        visible: graph.hasStrip && graph.stripLabel !== ""
        x: graph.gutter + Kirigami.Units.smallSpacing
        y: graph.stripTop + (graph.stripHeight - height) / 2
        text: graph.stripLabel
        font.pointSize: graph.labelFont.pointSize
        opacity: 0.7
    }

    Repeater {
        model: graph.hasStrip ? graph.count : 0

        delegate: Rectangle {
            required property int index

            readonly property real secs: graph.stripValues[index] || 0
            readonly property real barWidth: Math.max(1, Math.min(graph.step * 0.62, 14))

            visible: secs > 0
            x: graph.xOf(index) - barWidth / 2
            width: barWidth
            height: graph.stripMax > 0 ? Math.max(2, secs / graph.stripMax * graph.stripHeight) : 0
            y: graph.stripTop + graph.stripHeight - height
            radius: Math.min(2, barWidth / 2)
            color: graph.stripColor
            opacity: graph.hoverIndex < 0 || graph.hoverIndex === index ? 0.9 : 0.55
        }
    }

    // ── Labels under the plot ───────────────────────────────────
    Repeater {
        model: graph.showLabels ? graph.count : 0

        delegate: PlasmaComponents3.Label {
            required property int index

            readonly property bool current: index === graph.highlightIndex

            visible: index % graph.labelEvery === 0
            x: graph.xOf(index) - width / 2
            y: graph.labelsTop
            text: graph.shortLabel(graph.slots[index])
            font.pointSize: graph.labelFont.pointSize
            font.weight: current || index === graph.hoverIndex ? Font.DemiBold : Font.Normal
            opacity: current || index === graph.hoverIndex ? 1 : 0.8
        }
    }

    // ── Hover cursor ────────────────────────────────────────────
    Rectangle {
        visible: graph.hoverIndex >= 0 && graph.hoverIndex < graph.count
        x: graph.xOf(graph.hoverIndex) - width / 2
        y: graph.plotTop
        width: 1
        height: (graph.hasStrip ? graph.stripTop + graph.stripHeight : graph.plotTop + graph.plotHeight) - graph.plotTop
        color: Qt.alpha(Kirigami.Theme.textColor, 0.4)
    }

    // The badge: the slot, then the value of every line there that has one (and the total
    // of the strip). Only in the graph under the pointer; the others show the cursor.
    Rectangle {
        id: badge

        readonly property bool shown: pointer.hovered && graph.hoverIndex >= 0 && graph.hoverIndex < graph.count
        // The lines that have time in the slot, so the badge is not a list of zeros
        readonly property var rows: shown ? graph.series.filter(s => (s.values[graph.hoverIndex] || 0) > 0) : []
        readonly property var bar: shown ? graph.slots[graph.hoverIndex] : null
        readonly property real cursorX: graph.xOf(Math.max(0, graph.hoverIndex))
        // Beside the cursor, on the side that has the room
        readonly property bool onRight: cursorX + Kirigami.Units.largeSpacing + width <= graph.width

        visible: shown
        z: 10
        x: onRight ? cursorX + Kirigami.Units.largeSpacing : cursorX - Kirigami.Units.largeSpacing - width
        y: graph.plotTop
        width: badgeColumn.implicitWidth + Kirigami.Units.largeSpacing * 2
        height: badgeColumn.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: Kirigami.Units.smallSpacing
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)

        Column {
            id: badgeColumn
            x: Kirigami.Units.largeSpacing
            y: Kirigami.Units.largeSpacing
            spacing: 2

            PlasmaComponents3.Label {
                text: badge.bar ? graph.longLabel(badge.bar) : ""
                font.bold: true
                font.pointSize: graph.labelFont.pointSize
            }

            PlasmaComponents3.Label {
                visible: badge.shown && badge.rows.length === 0
                text: i18n("No usage")
                font.pointSize: graph.labelFont.pointSize
                opacity: 0.7
            }

            Repeater {
                model: badge.rows

                delegate: Row {
                    id: badgeRow

                    required property var modelData

                    spacing: Kirigami.Units.smallSpacing

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Kirigami.Units.gridUnit * 0.45
                        height: width
                        radius: width / 2
                        color: badgeRow.modelData.color
                    }

                    PlasmaComponents3.Label {
                        text: badgeRow.modelData.label + ": " + fmtDuration.text(badgeRow.modelData.values[graph.hoverIndex] || 0)
                        font.pointSize: graph.labelFont.pointSize
                    }
                }
            }

            PlasmaComponents3.Label {
                visible: graph.hasStrip && badge.shown && badge.rows.length > 0
                text: graph.stripLabel + ": " + fmtDuration.text(badge.shown && graph.stripValues ? (graph.stripValues[graph.hoverIndex] || 0) : 0)
                font.pointSize: graph.labelFont.pointSize
                font.bold: true
            }

            PlasmaComponents3.Label {
                visible: graph.barMode && badge.shown && graph.average > 0
                text: i18n("Average: %1", fmtDuration.text(graph.average))
                font.pointSize: graph.labelFont.pointSize
                opacity: 0.7
            }

            PlasmaComponents3.Label {
                visible: graph.drillable && badge.shown
                text: i18n("Click to open")
                font.pointSize: graph.labelFont.pointSize
                opacity: 0.6
            }
        }
    }

    // ── Pointer ─────────────────────────────────────────────────
    Item {
        id: surface
        x: graph.gutter
        y: graph.plotTop
        width: graph.plotWidth
        height: (graph.hasStrip ? graph.stripTop + graph.stripHeight : graph.plotTop + graph.plotHeight) - graph.plotTop

        HoverHandler {
            id: pointer
            cursorShape: graph.drillable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPointChanged: graph.pointerMoved(graph.indexAt(point.position.x + graph.gutter))
            onHoveredChanged: {
                if (!hovered) {
                    graph.pointerMoved(-1);
                }
            }
        }

        // A click opens the slot (the next smaller period)
        TapHandler {
            enabled: graph.drillable
            onTapped: (eventPoint, button) => {
                var index = graph.indexAt(eventPoint.position.x + graph.gutter);
                if (index >= 0) {
                    graph.barActivated(graph.slots[index].key);
                }
            }
        }
    }
}
