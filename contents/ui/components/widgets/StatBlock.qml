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

// Small caption above a bold duration, like the High / Low blocks of the weather hero.
ColumnLayout {
    id: block

    property string title: ""
    property real seconds: 0
    property color accent: Kirigami.Theme.textColor

    spacing: 1

    PlasmaComponents3.Label {
        text: block.title
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.75
        Layout.alignment: Qt.AlignHCenter
    }

    DurationLabel {
        seconds: block.seconds
        color: block.accent
        font.bold: true
        font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.4)
        Layout.alignment: Qt.AlignHCenter
    }
}
