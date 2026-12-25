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
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// A ring that fills as a phase of the Focus timer goes by: a faint track and an arc
// from the top, clockwise. Whatever is put inside it (the clock) is centered.
Item {
    id: ring

    // 0..1
    property real progress: 0
    property color color: Kirigami.Theme.highlightColor
    property real lineWidth: Kirigami.Units.smallSpacing * 2
    default property alias content: inner.data
    // The mouse wheel or a touchpad scroll over the ring, while `wheelEnabled`
    property bool wheelEnabled: false
    signal wheeled(var event)

    implicitWidth: Kirigami.Units.gridUnit * 11
    implicitHeight: implicitWidth

    readonly property real radius: (Math.min(width, height) - lineWidth) / 2

    Shape {
        anchors.fill: parent
        // Smooth edges: Shape has no antialiasing of its own, so it is drawn in a
        // multisampled layer
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.12)
            strokeWidth: ring.lineWidth
            fillColor: "transparent"

            PathAngleArc {
                centerX: ring.width / 2
                centerY: ring.height / 2
                radiusX: ring.radius
                radiusY: ring.radius
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            strokeColor: ring.color
            strokeWidth: ring.lineWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: ring.width / 2
                centerY: ring.height / 2
                radiusX: ring.radius
                radiusY: ring.radius
                // From the top (-90 degrees), clockwise; a full turn is drawn a hair
                // short so it does not collapse to nothing
                startAngle: -90
                sweepAngle: Math.max(0, Math.min(359.9, ring.progress * 360))
            }
        }
    }

    // A MouseArea and not a WheelHandler: a WheelHandler takes the wheel only from the
    // kinds of device it is told about (by default a mouse, not a touchpad). It takes no
    // clicks and lies under the content, over the whole ring.
    MouseArea {
        anchors.fill: parent
        enabled: ring.wheelEnabled
        acceptedButtons: Qt.NoButton
        onWheel: event => ring.wheeled(event)
    }

    Item {
        id: inner
        anchors.centerIn: parent
        width: ring.radius * 1.5
        height: ring.radius * 1.5
    }
}
