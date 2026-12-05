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

// The "Categories" group of the Dashboard and Reports, in one block: a donut chart of
// the period by category, the most used categories, and the usage by category over
// the period as a graph.
//
//   report:     Usage.report() of the period
//   showGraph:  false when the period has no split to draw (see ReportsView.showChart)
//   graphStyle: "lines" | "bars", set by the section frame from the edit mode choice
//   hoverIndex / pointerMoved(index), drillable / barActivated(key): as SeriesGraph
ColumnLayout {
    id: group

    property string title: i18n("Categories")
    property var report: null
    property bool showGraph: true
    property string graphStyle: "lines"
    property int hoverIndex: -1
    property bool drillable: false

    signal pointerMoved(int index)
    signal barActivated(string key)

    readonly property var groups: report && report.groups ? report.groups : []

    visible: groups.length > 0
    spacing: Kirigami.Units.largeSpacing

    GroupHeader {
        title: group.title
        Layout.fillWidth: true
    }

    DonutSection {
        mode: "categories"
        groups: group.groups
        Layout.fillWidth: true
    }

    CategoryCards {
        groups: group.report && group.report.categoryList ? group.report.categoryList : group.groups
        Layout.fillWidth: true
    }

    SeriesGraph {
        kind: "categories"
        title: ""
        visible: group.showGraph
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
