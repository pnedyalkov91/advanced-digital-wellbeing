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

// The most used app categories: one card with the first five rows (a "Load more"
// button adds five at a time), each with the category's color, its name, the
// applications that make it up (as many as fit) and the time spent. "Other" is left
// out while there is anything better to show.
//   groups: [{ id, secs, apps: [{ name }] }] biggest first, as in report.categoryList
Rectangle {
    id: card

    property var groups: []
    property int pageSize: 5
    // How many rows are shown now
    property int shownRows: pageSize
    onPageSizeChanged: shownRows = pageSize
    // A heading inside the card; empty (the default) for none, when the card sits under
    // a group header
    property string title: ""

    readonly property var allGroups: {
        var named = groups.filter(g => g.id !== "other");
        return named.length > 0 ? named : groups;
    }
    readonly property var topGroups: allGroups.slice(0, shownRows)

    // The applications of a group, as the text under its name
    function appsText(group) {
        return (group.apps || []).map(a => a.name || a.key).join(", ");
    }

    visible: topGroups.length > 0
    implicitHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2
    radius: Kirigami.Units.gridUnit
    color: Qt.alpha(Kirigami.Theme.textColor, 0.07)

    CategoryNames {
        id: names
    }

    ColumnLayout {
        id: content
        anchors {
            fill: parent
            margins: Kirigami.Units.largeSpacing
        }
        spacing: 0

        PlasmaComponents3.Label {
            visible: card.title !== ""
            text: card.title
            font.bold: true
            Layout.fillWidth: true
            Layout.bottomMargin: Kirigami.Units.smallSpacing
        }

        Repeater {
            model: card.topGroups

            delegate: ColumnLayout {
                id: entry

                required property int index
                required property var modelData

                Layout.fillWidth: true
                spacing: 0

                // A thin line between the rows
                Rectangle {
                    visible: entry.index > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.largeSpacing
                    Layout.bottomMargin: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.largeSpacing

                    // The category's color, as in the charts
                    Rectangle {
                        Layout.preferredWidth: Math.round(Kirigami.Units.smallSpacing * 1.5)
                        Layout.fillHeight: true
                        radius: width / 2
                        color: names.color(entry.modelData.id)
                    }

                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true

                        PlasmaComponents3.Label {
                            text: names.label(entry.modelData.id)
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        PlasmaComponents3.Label {
                            visible: text !== ""
                            text: card.appsText(entry.modelData)
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.65
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            Layout.fillWidth: true
                        }
                    }

                    DurationLabel {
                        seconds: entry.modelData.secs
                        font.bold: true
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                        Layout.alignment: Qt.AlignVCenter
                    }
                }
            }
        }

        ShowMoreButton {
            total: card.allGroups.length
            shown: card.shownRows
            pageSize: card.pageSize
            onLoadMore: card.shownRows += card.pageSize
            onShowLess: card.shownRows = card.pageSize
        }
    }
}
