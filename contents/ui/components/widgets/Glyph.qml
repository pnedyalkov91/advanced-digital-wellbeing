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

// A plain one-color sign, drawn here and not taken from the icon theme: themes draw their
// media icons in their own ways, often inside a circle, which does not fit in a button.
//
//   kind: "play", "pause", "stop", "next", "reset" or "down"
Item {
    id: glyph

    property string kind: "play"
    property color color: "white"

    readonly property real s: Math.min(width, height)
    readonly property bool stroked: kind === "reset" || kind === "down"

    implicitWidth: 20
    implicitHeight: 20

    // "M x y L x y ... Z" of points given in fractions of the size
    function polygons(list) {
        var out = "";
        for (var i = 0; i < list.length; i++) {
            var p = list[i];
            for (var j = 0; j < p.length; j += 2) {
                out += (j === 0 ? " M " : " L ") + (p[j] * s) + " " + (p[j + 1] * s);
            }
            out += " Z";
        }
        return out;
    }

    readonly property var filled: ({
            "play": [[0.26, 0.14, 0.86, 0.5, 0.26, 0.86]],
            "pause": [[0.22, 0.16, 0.42, 0.16, 0.42, 0.84, 0.22, 0.84], [0.58, 0.16, 0.78, 0.16, 0.78, 0.84, 0.58, 0.84]],
            "stop": [[0.22, 0.22, 0.78, 0.22, 0.78, 0.78, 0.22, 0.78]],
            "next": [[0.18, 0.18, 0.68, 0.5, 0.18, 0.82], [0.70, 0.18, 0.84, 0.18, 0.84, 0.82, 0.70, 0.82]],
            // The head of the arrow of "reset", at the top of its circle
            "reset": [[0.28, 0.20, 0.52, 0.03, 0.52, 0.37]]
        })

    Shape {
        anchors.centerIn: parent
        width: glyph.s
        height: glyph.s
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            strokeColor: "transparent"
            strokeWidth: 0
            fillColor: glyph.color

            PathSvg {
                path: glyph.filled[glyph.kind] !== undefined ? glyph.polygons(glyph.filled[glyph.kind]) : "M 0 0"
            }
        }

        // Three quarters of a circle, from the top clockwise to the left
        ShapePath {
            strokeColor: glyph.kind === "reset" ? glyph.color : "transparent"
            strokeWidth: glyph.s * 0.12
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: glyph.s * 0.5
                centerY: glyph.s * 0.54
                radiusX: glyph.s * 0.34
                radiusY: glyph.s * 0.34
                startAngle: -90
                sweepAngle: 270
            }
        }

        ShapePath {
            strokeColor: glyph.kind === "down" ? glyph.color : "transparent"
            strokeWidth: glyph.s * 0.12
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            startX: glyph.s * 0.24
            startY: glyph.s * 0.38
            PathLine {
                x: glyph.s * 0.5
                y: glyph.s * 0.64
            }
            PathLine {
                x: glyph.s * 0.76
                y: glyph.s * 0.38
            }
        }
    }
}
