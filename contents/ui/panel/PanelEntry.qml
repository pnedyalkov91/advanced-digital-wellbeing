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
import org.kde.kirigami as Kirigami

// One thing the panel shows: an optional icon and its text, drawn with the panel font.
// `info` is { icon, text, over } (see PanelContent).
RowLayout {
    id: root

    property var info: ({ icon: "", text: "", over: false })
    property var cfg: null
    // The size of the text in pixels; the icon follows it
    property real fontPx: 12
    // Shrink the text to the width (a vertical panel)
    property bool fit: false

    // The icon cannot be higher than the room for it (a row of several lines)
    property real maxIconPx: 4096

    readonly property int iconPx: Math.max(8, Math.min(Math.round(maxIconPx), Math.max(12, Math.round(fontPx * 1.3))))
    // The same for every entry, with an icon or without, so they line up
    readonly property real cellHeight: Math.max(iconPx, Math.ceil(fontPx * 1.25))

    spacing: Math.max(2, Math.round(fontPx * 0.3))

    Kirigami.Icon {
        visible: !!root.info.icon
        source: root.info.icon || ""
        fallback: "application-x-executable"
        Layout.preferredWidth: root.iconPx
        Layout.preferredHeight: root.iconPx
        Layout.alignment: Qt.AlignVCenter
    }

    PanelText {
        text: root.info.text || ""
        cfg: root.cfg
        pixelSize: root.fontPx
        over: root.info.over === true
        fit: root.fit
        horizontalAlignment: root.fit ? Text.AlignHCenter : Text.AlignLeft
        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: root.fit
        Layout.minimumWidth: root.fit ? 0 : implicitWidth
    }
}
