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
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../../look"
import "../charts/lines"
import "../format"
import "../../js/focus.js" as Focus

// The charts of the focus time of a period, the same way as the other groups of the
// Dashboard and Reports: a donut chart of the two timers (Pomodoro and Flowmodoro) and
// of the breaks (short, long, Flowmodoro), the same by hour, day, week or month as a
// graph, and the tasks the time was for.
//
//   engine:     the FocusEngine
//   report:     Usage.report() of the period: its range and slots
//   graphStyle: "lines" | "bars", set by the section frame from the edit mode choice
//   hoverIndex / pointerMoved(index), drillable / barActivated(key): as SeriesGraph
//   maxTasks:   how many tasks are listed
// It takes no room while the period has no focus or break time.
ColumnLayout {
    id: charts

    property var engine: null
    property var report: null
    property string graphStyle: "lines"
    property int hoverIndex: -1
    property bool drillable: false
    property int maxTasks: 5

    signal pointerMoved(int index)
    signal barActivated(string key)

    // It follows the recorded sessions, and the names of the tasks
    readonly property var split: {
        if (!engine || engine.historyRevision < 0 || !engine.tasks || !report || !report.range || report.range.start === "") {
            return {
                total: 0,
                kinds: [],
                tasks: []
            };
        }
        var rows = engine.sessionsFor(report.range.start, report.range.end).concat(engine.breaksFor(report.range.start, report.range.end));
        return Focus.breakdown(rows, report.bars, report.unit);
    }

    function kindName(id) {
        return id === "flow" ? i18n("Flowmodoro") : id === "short" ? i18n("Short break") : id === "long" ? i18n("Long break") : id === "flowBreak" ? i18n("Flow break") : i18n("Pomodoro");
    }
    function kindColor(id) {
        return id === "flow" ? Look.flowColor : id === "short" ? Look.shortBreakColor : id === "long" ? Look.longBreakColor : id === "flowBreak" ? Look.flowBreakColor : Look.pomodoroColor;
    }

    visible: split.total > 0
    spacing: Kirigami.Units.largeSpacing

    DurationFormat {
        id: fmtDuration
    }

    DonutSection {
        objectName: "focusDonut"
        mode: "items"
        itemLabel: i18n("Timer")
        items: charts.split.kinds.map(k => ({
                    key: k.id,
                    name: charts.kindName(k.id),
                    secs: k.secs,
                    color: charts.kindColor(k.id)
                })).sort((a, b) => b.secs - a.secs)
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
    }

    UsageGraph {
        objectName: "focusGraph"
        title: ""
        slots: charts.report ? charts.report.bars : []
        unit: charts.report ? charts.report.unit : "day"
        series: charts.split.kinds.map(k => ({
                    id: k.id,
                    label: charts.kindName(k.id),
                    color: charts.kindColor(k.id),
                    values: k.values
                }))
        highlightIndex: charts.report ? charts.report.todayIndex : -1
        barMode: charts.graphStyle === "bars"
        showLabels: true
        hoverIndex: charts.hoverIndex
        drillable: charts.drillable
        onPointerMoved: index => charts.pointerMoved(index)
        onBarActivated: key => charts.barActivated(key)
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
    }

    GroupHeader {
        objectName: "tasksHeader"
        visible: charts.maxTasks > 0 && charts.split.tasks.length > 0 && charts.engine.tasksEnabled
        title: i18n("Time on tasks")
        Layout.fillWidth: true
    }

    Repeater {
        model: charts.engine && charts.engine.tasksEnabled ? charts.split.tasks.slice(0, charts.maxTasks) : []

        RowLayout {
            id: row

            required property var modelData

            objectName: "focusTaskRow"
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "checkbox-symbolic"
                opacity: 0.6
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaComponents3.Label {
                text: row.modelData.title
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                text: i18np("%1 session", "%1 sessions", row.modelData.sessions) + " · " + fmtDuration.text(row.modelData.secs)
                opacity: 0.8
            }
        }
    }
}
