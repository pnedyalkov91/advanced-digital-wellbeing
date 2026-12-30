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
import "../charts/pie"
import "../format"
import "../widgets"
import "../../js/usage.js" as Usage

// A donut chart with its details, for one group of the Dashboard or Reports, in three
// columns: on the left the most used item (name and time; the slice under the pointer
// while there is one), the donut in the middle, and on the right what each slice is
// and its share. Pointing at a slice (or at its row) highlights it in the legend and
// on the left.
//
//   mode:   "apps"       the slices are applications; give `apps` (as Usage.report()
//                        returns them, biggest first)
//           "categories" the slices are categories; give `groups` (the same)
//           "items"      the slices are anything with a colour of its own; give
//                        `items`: [{ key, name, secs, color }], biggest first
// Only the biggest few are slices of their own; the rest are one muted "Other" slice.
Item {
    id: donut

    property string mode: "apps"
    property var apps: []
    property var groups: []
    property var items: []
    // What one slice of "items" is called, above the name of the one pointed at
    property string itemLabel: ""

    // Slice highlighted by the pointer, on the donut or in the legend (-1 = none)
    property int activeIndex: -1

    readonly property bool byCategory: mode === "categories"
    readonly property color otherColor: Qt.alpha(Kirigami.Theme.textColor, 0.35)
    readonly property real donutSize: Math.round(Kirigami.Units.gridUnit * 9.5)

    CategoryNames {
        id: names
    }

    function categorySlices() {
        var items = groups.map(g => ({
                    key: g.id,
                    name: names.label(g.id),
                    secs: g.secs
                }));
        return Usage.pieSlices(items, 6).map(s => ({
                    key: s.key,
                    name: s.name,
                    secs: s.secs,
                    fraction: s.fraction,
                    other: s.other,
                    color: s.other ? otherColor : names.color(s.key)
                }));
    }

    function itemSlices() {
        var colors = {};
        items.forEach(i => colors[i.key] = i.color);
        return Usage.pieSlices(items, 6).map(s => ({
                    key: s.key,
                    name: s.name,
                    secs: s.secs,
                    fraction: s.fraction,
                    other: s.other,
                    color: s.other ? otherColor : colors[s.key]
                }));
    }

    readonly property var slices: mode === "items" ? itemSlices() : byCategory ? categorySlices() : Usage.donutSlices(apps, otherColor, Look.piePalette, Look.appOverrides)

    // The slice described on the left: the one under the pointer, else the biggest
    readonly property var focusSlice: slices.length > 0 ? slices[activeIndex >= 0 && activeIndex < slices.length ? activeIndex : 0] : null

    function percentText(fraction) {
        return fraction < 0.01 ? "<1%" : Math.round(fraction * 100) + "%";
    }

    function sliceName(slice) {
        return slice.other ? i18n("Other") : slice.name;
    }

    onSlicesChanged: {
        if (activeIndex >= slices.length) {
            activeIndex = -1;
        }
    }

    implicitHeight: donutSize

    RowLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        // ── Left: the most used one (or the one pointed at) ───────
        ColumnLayout {
            visible: donut.focusSlice !== null
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            // Not limited by what is inside: both sides stay equal, so the donut stays
            // in the middle
            Layout.maximumWidth: Number.POSITIVE_INFINITY
            Layout.alignment: Qt.AlignVCenter
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: donut.activeIndex < 0 ? i18n("Most used") : (donut.mode === "items" ? donut.itemLabel : donut.byCategory ? i18n("Category") : i18n("Application"))
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
            }

            RowLayout {
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true

                Rectangle {
                    Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.6)
                    Layout.preferredHeight: Layout.preferredWidth
                    Layout.alignment: Qt.AlignVCenter
                    radius: width / 2
                    color: donut.focusSlice ? donut.focusSlice.color : "transparent"
                }

                PlasmaComponents3.Label {
                    text: donut.focusSlice ? donut.sliceName(donut.focusSlice) : ""
                    font.bold: true
                    font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.25)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            DurationLabel {
                seconds: donut.focusSlice ? donut.focusSlice.secs : 0
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            }
        }

        // ── Middle: the donut ─────────────────────────────────────
        Item {
            Layout.preferredWidth: donut.donutSize
            Layout.preferredHeight: donut.donutSize
            Layout.alignment: Qt.AlignVCenter

            UsagePieChart {
                id: pie
                anchors.fill: parent
                slices: donut.slices
                activeIndex: donut.activeIndex
                onSliceHovered: index => donut.activeIndex = index
            }
        }

        // ── Right: what each slice is, and its share ──────────────
        // Two columns, name and share, side by side (the shares line up right after
        // the longest name), the block at the right edge of the group
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            // Not limited by what is inside: both sides stay equal, so the donut stays
            // in the middle
            Layout.maximumWidth: Number.POSITIVE_INFINITY
            Layout.alignment: Qt.AlignVCenter
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                visible: donut.slices.length === 0
                text: i18n("No usage recorded yet")
                opacity: 0.75
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            RowLayout {
                visible: donut.slices.length > 0
                spacing: Kirigami.Units.largeSpacing
                Layout.fillWidth: true
                // At the right edge of the group, not next to the donut
                Layout.alignment: Qt.AlignRight

                // Color and name (shrinks, eliding names, when the room is short)
                ColumnLayout {
                    id: nameColumn
                    spacing: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true
                    Layout.maximumWidth: implicitWidth
                    Layout.alignment: Qt.AlignTop

                    Repeater {
                        model: donut.slices

                        delegate: RowLayout {
                            id: nameRow

                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing
                            opacity: donut.activeIndex < 0 || donut.activeIndex === index ? 1.0 : 0.5

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 140
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.6)
                                Layout.preferredHeight: Layout.preferredWidth
                                Layout.alignment: Qt.AlignVCenter
                                radius: width / 2
                                color: nameRow.modelData.color
                            }

                            PlasmaComponents3.Label {
                                text: donut.sliceName(nameRow.modelData)
                                font.bold: donut.activeIndex === nameRow.index
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            HoverHandler {
                                onHoveredChanged: {
                                    if (hovered) {
                                        donut.activeIndex = nameRow.index;
                                    } else if (donut.activeIndex === nameRow.index) {
                                        donut.activeIndex = -1;
                                    }
                                }
                            }
                        }
                    }
                }

                // Share, one under the other
                ColumnLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Layout.alignment: Qt.AlignTop

                    Repeater {
                        model: donut.slices

                        delegate: PlasmaComponents3.Label {
                            id: shareLabel

                            required property var modelData
                            required property int index

                            text: donut.percentText(modelData.fraction)
                            font.bold: true
                            horizontalAlignment: Text.AlignRight
                            Layout.alignment: Qt.AlignRight
                            opacity: donut.activeIndex < 0 || donut.activeIndex === index ? 1.0 : 0.5

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 140
                                }
                            }

                            HoverHandler {
                                onHoveredChanged: {
                                    if (hovered) {
                                        donut.activeIndex = shareLabel.index;
                                    } else if (donut.activeIndex === shareLabel.index) {
                                        donut.activeIndex = -1;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
