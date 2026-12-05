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

// KQuickCharts backend of UsagePieChart (org.kde.quickcharts, KDE Frameworks 6).
// One value source = one ring, and the values inside it are its slices.
// Chart.IndexSourceValues makes colorSource color each value, not each source.
Item {
    id: root

    property var host: null

    Charts.PieChart {
        anchors.centerIn: parent
        width: root.host ? root.host.outerRadius * 2 : 0
        height: width

        thickness: root.host ? root.host.thickness : 0
        filled: false
        fromAngle: 0
        toAngle: 360
        backgroundColor: "transparent"
        indexingMode: Charts.Chart.IndexSourceValues

        valueSources: [
            Charts.ArraySource {
                array: root.host ? root.host.values : []
            }
        ]
        colorSource: Charts.ArraySource {
            array: root.host ? root.host.colors : []
        }
    }
}
