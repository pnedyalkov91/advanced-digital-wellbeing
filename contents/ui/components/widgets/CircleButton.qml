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
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// A round, faint button with only a sign (see Glyph); `tip` names it.
QQC2.AbstractButton {
    id: button

    property real diameter: Math.round(Kirigami.Units.gridUnit * 2.4)
    property string tip: ""
    property string glyph: "play"

    implicitWidth: diameter
    implicitHeight: diameter
    hoverEnabled: true
    opacity: enabled ? 1 : 0.35

    Accessible.name: tip

    PlasmaComponents3.ToolTip.visible: hovered && tip !== ""
    PlasmaComponents3.ToolTip.text: tip

    background: Rectangle {
        radius: width / 2
        color: Qt.alpha(Kirigami.Theme.textColor, button.down ? 0.2 : button.hovered ? 0.14 : 0.08)
        border.width: button.visualFocus ? 1 : 0
        border.color: Kirigami.Theme.focusColor
    }

    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            width: Math.round(button.diameter * 0.4)
            height: width
            kind: button.glyph
            color: Kirigami.Theme.textColor
        }
    }
}
