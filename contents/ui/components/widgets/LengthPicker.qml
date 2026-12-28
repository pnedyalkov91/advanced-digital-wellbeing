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
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Chooses the focus length of one task, under its row. `minutes` is the task's (0: none
// of its own), `fallback` the length of the settings. It wraps where there is no room.
Flow {
    id: picker

    property int minutes: 0
    property int fallback: 25

    // The length chosen, 0 for that of the settings
    signal picked(int minutes)

    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents3.Label {
        height: spin.height
        verticalAlignment: Text.AlignVCenter
        text: i18n("Timer for this task (minutes):")
    }

    PlasmaComponents3.SpinBox {
        id: spin
        objectName: "taskMinutes"
        from: 1
        to: 180
        editable: true
        value: picker.minutes > 0 ? picker.minutes : picker.fallback
        Accessible.name: i18n("Timer for this task (minutes):")
    }

    PlasmaComponents3.Button {
        id: apply
        objectName: "setMinutes"
        text: i18n("Set")
        icon.name: "dialog-ok-apply"
        onClicked: {
            // A number that was typed is taken over when the box loses the focus
            forceActiveFocus();
            picker.picked(spin.value);
        }
    }

    PlasmaComponents3.Button {
        objectName: "defaultMinutes"
        visible: picker.minutes > 0
        text: i18n("Use the default (%1)", picker.fallback)
        onClicked: picker.picked(0)
    }
}
