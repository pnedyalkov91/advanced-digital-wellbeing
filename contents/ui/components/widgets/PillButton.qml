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
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// The main action: a large filled pill with a sign (see Glyph) and a text, with a
// soft glow of its own color around it. The text is white: give it a color that carries it.
QQC2.AbstractButton {
    id: button

    property color color: Kirigami.Theme.highlightColor
    property string glyph: "play"
    property real minimumWidth: Math.round(Kirigami.Units.gridUnit * 9)

    implicitWidth: Math.max(minimumWidth, row.implicitWidth + Kirigami.Units.gridUnit * 2.5)
    implicitHeight: Math.round(Kirigami.Units.gridUnit * 2.8)
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45

    background: Item {
        Rectangle {
            anchors.fill: parent
            anchors.margins: -Kirigami.Units.smallSpacing
            radius: height / 2
            color: Qt.alpha(button.color, button.hovered ? 0.32 : 0.18)
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: button.down ? Qt.darker(button.color, 1.15) : button.hovered ? Qt.lighter(button.color, 1.08) : button.color
            border.width: button.visualFocus ? 2 : 0
            border.color: Kirigami.Theme.textColor
        }
    }

    contentItem: Item {
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            Glyph {
                kind: button.glyph
                color: "white"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaComponents3.Label {
                text: button.text
                color: "white"
                font.bold: true
                font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.15)
            }
        }
    }
}
