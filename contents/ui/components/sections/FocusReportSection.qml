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
import "../format"
import "../widgets"

// The Focus timer in the Reports: how much was focused in the period (a day, a week, a
// month or a year), how many sessions were finished, and, when the applications are
// monitored, the ones used most while focusing.
// Under the numbers are the charts (FocusBreakdown).
//   engine:  the FocusEngine
//   report:  Usage.report() of the period
//   graphStyle, hoverIndex, drillable: handed to the graph, see FocusBreakdown
//   stats:   { count, completed, secs } of the period, made by the view that also
//            decides whether the section is shown
//   icons:   the AppIconCatalog, for the icons of the applications
ColumnLayout {
    id: section

    property var engine: null
    property var report: null
    readonly property string first: report && report.range ? report.range.start : ""
    readonly property string last: report && report.range ? report.range.end : ""
    property string graphStyle: "lines"
    property int hoverIndex: -1
    property bool drillable: false
    signal pointerMoved(int index)
    signal barActivated(string key)
    property var stats: ({ count: 0, completed: 0, secs: 0 })
    property var icons: null
    property bool showApps: true

    readonly property int finishedPercent: stats.count > 0 ? Math.round(100 * stats.completed / stats.count) : 0
    // The applications used most while focusing, in the period
    readonly property var apps: showApps && engine && engine.historyRevision >= 0 && first !== "" ? engine.topAppsFor(first, last, 3) : []

    spacing: Kirigami.Units.largeSpacing

    DurationFormat {
        id: fmtDuration
    }

    GroupHeader {
        title: i18n("Focus")
        Layout.fillWidth: true
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing * 2

        Item {
            Layout.fillWidth: true
        }

        StatBlock {
            title: i18n("Focus time")
            seconds: section.stats.secs
            accent: Kirigami.Theme.highlightColor
        }

        ColumnLayout {
            spacing: 1

            PlasmaComponents3.Label {
                text: i18n("Sessions")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
                Layout.alignment: Qt.AlignHCenter
            }

            PlasmaComponents3.Label {
                text: section.stats.count
                font.bold: true
                font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.4)
                Layout.alignment: Qt.AlignHCenter
            }
        }

        ColumnLayout {
            spacing: 1

            PlasmaComponents3.Label {
                text: i18n("Finished")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
                Layout.alignment: Qt.AlignHCenter
            }

            PlasmaComponents3.Label {
                text: i18nc("A percentage", "%1%", section.finishedPercent)
                font.bold: true
                font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.4)
                Layout.alignment: Qt.AlignHCenter
            }
        }

        Item {
            Layout.fillWidth: true
        }
    }

    FocusBreakdown {
        engine: section.engine
        report: section.report
        graphStyle: section.graphStyle
        hoverIndex: section.hoverIndex
        drillable: section.drillable
        onPointerMoved: index => section.pointerMoved(index)
        onBarActivated: key => section.barActivated(key)
        Layout.fillWidth: true
    }

    PlasmaComponents3.Label {
        visible: section.apps.length > 0
        text: i18n("Most used while focusing")
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.75
    }

    Repeater {
        model: section.apps

        RowLayout {
            id: row

            required property var modelData

            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: section.icons ? section.icons.iconFor(row.modelData.key) : "application-x-executable"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaComponents3.Label {
                text: row.modelData.name || row.modelData.key
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                text: fmtDuration.text(row.modelData.secs)
                opacity: 0.8
            }
        }
    }
}
