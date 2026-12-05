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
import "../charts/lines"
import "../widgets"

// The "Applications" group of the Dashboard and Reports, in one block: a donut chart
// of the period by application, the list of the most used ones, and the usage by
// application over the period as a graph.
//
//   report:     Usage.report() of the period (the donut and the graph)
//   rows:       all the applications of the period, biggest first; the list shows the
//               first pageSize of them and a "Load more" button adds pageSize more
//   pageSize:   how many rows the list starts with and each "Load more" adds
//   showSeeAll: a "See all" button in the header, which emits seeAll()
//   showGraph:  false when the period has no split to draw (see ReportsView.showChart)
//   graphStyle: "lines" | "bars", set by the section frame from the edit mode choice
//   hoverIndex / pointerMoved(index), drillable / barActivated(key): as SeriesGraph
ColumnLayout {
    id: group

    property string title: i18n("Applications")
    property var report: null
    property var rows: []
    property int pageSize: 5
    // The AppIconCatalog (store.appIcons) that knows the icons of the applications
    property var icons: null
    // How many rows are shown now
    property int shownRows: pageSize
    onPageSizeChanged: shownRows = pageSize
    property bool showSeeAll: false
    property bool showGraph: true
    property string graphStyle: "lines"
    property int hoverIndex: -1
    property bool drillable: false

    signal seeAll
    signal pointerMoved(int index)
    signal barActivated(string key)

    readonly property bool hasApps: report !== null && report.apps !== undefined && report.apps.length > 0

    spacing: Kirigami.Units.largeSpacing

    function loadIcons() {
        if (icons) {
            icons.load();
        }
    }
    onIconsChanged: loadIcons()
    Component.onCompleted: loadIcons()

    GroupHeader {
        title: group.title
        Layout.fillWidth: true

        PlasmaComponents3.ToolButton {
            visible: group.showSeeAll && group.hasApps
            text: i18n("See all")
            onClicked: group.seeAll()
        }
    }

    DonutSection {
        visible: group.hasApps
        mode: "apps"
        apps: group.report ? group.report.apps : []
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? implicitHeight : 0
    }

    AppUsageRows {
        visible: group.hasApps
        apps: group.rows.slice(0, group.shownRows)
        icons: group.icons
        Layout.fillWidth: true
    }

    ShowMoreButton {
        visible: group.hasApps && total > pageSize
        total: group.rows.length
        shown: group.shownRows
        pageSize: group.pageSize
        onLoadMore: group.shownRows += group.pageSize
        onShowLess: group.shownRows = group.pageSize
    }

    PlasmaComponents3.Label {
        visible: !group.hasApps
        text: i18n("No usage recorded yet")
        opacity: 0.75
        Layout.alignment: Qt.AlignHCenter
    }

    SeriesGraph {
        kind: "apps"
        title: ""
        visible: group.hasApps && group.showGraph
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
