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
import "../../../look"
import "../../format"

// One graph of a period as a section of its own: usage by category, by application, or
// the screen time (on / locked / off). It is a UsageGraph that builds its series from
// Usage.report(), so every section only says which one it is.
//
//   report:      Usage.report() of the period
//   kind:        "categories" | "apps" | "screen"
//   graphStyle:  "lines" | "bars" (stacked bars); the section frame sets it from what
//                the user chose in edit mode
//   hoverIndex / pointerMoved(index): the slot under the pointer, shared by the owner
//                with the other graphs of the page so they show the same slot
//   drillable / barActivated(key): a click opens a slot
UsageGraph {
    id: graph

    property var report: null
    property string kind: "categories"
    property string graphStyle: "lines"

    readonly property var seriesData: report && report.series ? report.series : ({
            categories: [],
            apps: [],
            screen: null
        })

    // The screen state is only kept per day, so a day has no such series
    readonly property bool available: kind === "screen" ? (seriesData.screen !== null && seriesData.screen !== undefined) : true

    // The lines of the applications have no color of their own: the first few of
    // the palette (Appearance > Widget), in the order of use

    CategoryNames {
        id: names
    }

    function linesOf() {
        if (kind === "categories") {
            return seriesData.categories.map(c => ({
                        id: c.id,
                        label: names.label(c.id),
                        color: names.color(c.id),
                        values: c.values
                    }));
        }
        if (kind === "apps") {
            var colors = Look.appColors(seriesData.apps.map(a => a.key));
            return seriesData.apps.map((a, i) => ({
                        id: a.key,
                        label: a.name,
                        color: colors[i],
                        values: a.values
                    }));
        }
        if (!available) {
            return [];
        }
        return seriesData.screen.map(s => ({
                    id: s.id,
                    label: s.id === "on" ? i18n("Screen on") : (s.id === "locked" ? i18n("Locked") : i18n("Off")),
                    color: s.id === "on" ? Look.screenOn : (s.id === "locked" ? Look.screenLocked : Look.screenOff),
                    values: s.values
                }));
    }

    title: kind === "categories" ? i18n("Categories") : (kind === "apps" ? i18n("Applications") : i18n("Screen"))
    slots: report ? report.bars : []
    unit: report ? report.unit : "day"
    series: linesOf()
    highlightIndex: report ? report.todayIndex : -1
    barMode: graphStyle === "bars"
    showAverage: kind !== "screen"
    showLabels: true
}
