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
import org.kde.quickcharts as Charts

// KQuickCharts backend of UsageGraph (KDE Frameworks), set up like the weather widget's
// fallback chart: one LineChart per line, spanning from the first slot's centre to the
// line's last one, fed with the smooth samples of the host (which are equally spaced, so no x
// values are needed). The curve is made by the host, not by LineChart's `interpolate`,
// which overshoots.
Item {
    id: root

    property var host: null

    readonly property real yMax: host ? Math.max(1, host.scale.max) : 1

    Repeater {
        model: root.host ? root.host.curves : []

        delegate: Charts.LineChart {
            id: chart

            required property var modelData

            // From the first slot's centre to the last one of this line (a period
            // that holds today ends at the present slot)
            readonly property real spanSlots: (modelData.ys.length - 1) / root.host.sub

            x: root.host.step * 0.5
            y: 0
            width: Math.max(1, spanSlots * root.host.step)
            height: root.height
            visible: modelData.ys.length >= 2
            interpolate: false
            lineWidth: 2.5
            fillOpacity: 0
            yRange {
                from: 0
                to: root.yMax
                automatic: false
            }
            valueSources: [
                Charts.ArraySource {
                    array: chart.modelData.ys
                }
            ]
            colorSource: Charts.ArraySource {
                array: [chart.modelData.color]
            }
        }
    }
}
