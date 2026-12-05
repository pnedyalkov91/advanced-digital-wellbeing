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

// A piece of text in the panel, drawn with the panel font settings (Appearance >
// Panel > Font): font, size, bold, italic, color and shadow.
//
// `cfg` is Plasmoid.configuration, or anything with the same panel* entries (the
// settings page hands over the values it has not applied yet, for its preview).
Item {
    id: root

    property string text: ""
    property var cfg: null
    // The size the layout chose, in pixels. A size set by the user wins (see textPx).
    property real pixelSize: 12
    // Over a limit: drawn in the "negative" color, unless that is turned off
    property bool over: false
    // Shrink the text to the width instead of cutting it (a vertical panel)
    property bool fit: false
    property int horizontalAlignment: Text.AlignLeft
    property real textOpacity: 1

    readonly property bool manualFont: !!cfg && cfg.panelUseSystemFont === false
    readonly property string family: manualFont && cfg.panelFontFamily ? cfg.panelFontFamily : Kirigami.Theme.defaultFont.family
    readonly property bool bold: manualFont && cfg.panelFontBold === true
    readonly property bool italic: manualFont && cfg.panelFontItalic === true

    readonly property color baseColor: !!cfg && cfg.panelTextColor ? cfg.panelTextColor : Kirigami.Theme.textColor
    readonly property color textColor: over && (!cfg || cfg.panelHighlightOver !== false) ? Kirigami.Theme.negativeTextColor : baseColor

    readonly property bool shadowOn: !!cfg && cfg.panelShadowEnabled === true
    readonly property int shadowBlur: cfg && cfg.panelShadowRadius !== undefined ? cfg.panelShadowRadius : 3
    readonly property int shadowDx: cfg && cfg.panelShadowOffsetX !== undefined ? cfg.panelShadowOffsetX : 0
    readonly property int shadowDy: cfg && cfg.panelShadowOffsetY !== undefined ? cfg.panelShadowOffsetY : 0
    readonly property real shadowIntensity: Math.max(0.1, Math.min(1, cfg && cfg.panelShadowIntensity !== undefined ? cfg.panelShadowIntensity : 0.8))
    readonly property color shadowColor: !!cfg && cfg.panelShadowColor ? cfg.panelShadowColor : Kirigami.Theme.backgroundColor

    // The shadow is wider than the text: it gets a margin of its own, which does not
    // count for the layout (the text keeps its size)
    readonly property int pad: shadowOn ? Math.ceil(shadowBlur + Math.max(Math.abs(shadowDx), Math.abs(shadowDy))) + 2 : 0

    implicitWidth: Math.ceil(label.implicitWidth)
    implicitHeight: Math.ceil(label.implicitHeight)

    // The text, with room around it for the shadow
    Item {
        id: stage

        x: -root.pad
        y: -root.pad
        width: root.width + 2 * root.pad
        height: root.height + 2 * root.pad

        Text {
            id: label

            x: root.pad
            y: root.pad
            width: root.width
            height: root.height
            text: root.text
            color: root.textColor
            opacity: root.textOpacity
            font.family: root.family
            font.pixelSize: Math.max(6, Math.round(root.pixelSize))
            font.bold: root.bold
            font.italic: root.italic
            fontSizeMode: root.fit ? Text.HorizontalFit : Text.FixedSize
            minimumPixelSize: 7
            wrapMode: Text.NoWrap
            horizontalAlignment: root.horizontalAlignment
            verticalAlignment: Text.AlignVCenter
        }
    }

    Loader {
        id: shadow

        anchors.fill: stage
        z: -1
        active: root.shadowOn
        source: "PanelShadow.qml"

        Binding {
            target: shadow.item
            property: "target"
            value: stage
            when: shadow.status === Loader.Ready
        }
        Binding {
            target: shadow.item
            property: "intensity"
            value: root.shadowIntensity
            when: shadow.status === Loader.Ready
        }
        Binding {
            target: shadow.item
            property: "tint"
            value: root.shadowColor
            when: shadow.status === Loader.Ready
        }
        Binding {
            target: shadow.item
            property: "blur"
            value: root.shadowBlur
            when: shadow.status === Loader.Ready
        }
        Binding {
            target: shadow.item
            property: "dx"
            value: root.shadowDx
            when: shadow.status === Loader.Ready
        }
        Binding {
            target: shadow.item
            property: "dy"
            value: root.shadowDy
            when: shadow.status === Loader.Ready
        }
    }
}
