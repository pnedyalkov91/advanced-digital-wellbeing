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
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// A switch with its text beside it. The text wraps when the window is narrow (the
// text of a Switch itself does not, and would be cut off).
RowLayout {
    id: item

    property string text: ""
    property alias checked: toggle.checked

    signal toggled

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents3.Switch {
        id: toggle
        Layout.alignment: Qt.AlignTop
        onToggled: item.toggled()
    }

    QQC2.Label {
        text: item.text
        wrapMode: Text.Wrap
        enabled: item.enabled
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignVCenter

        // The text also turns the switch
        MouseArea {
            anchors.fill: parent
            // toggle() does not emit toggled(), so the settings are told here
            onClicked: {
                toggle.toggle()
                item.toggled()
            }
        }
    }
}
