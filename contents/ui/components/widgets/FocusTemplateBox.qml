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

// The choice of a template of lengths, or "Custom", in the settings (the popup has a
// chip with the same entries). `template` is the key of the one in use, "" for custom.
PlasmaComponents3.ComboBox {
    id: box

    property string template: ""

    // A template, or "custom", was chosen
    signal picked(string key)

    readonly property var keys: choices.keys
    readonly property int chosen: choices.indexOf(template)

    TemplateChoices {
        id: choices
    }

    model: choices.labels

    onActivated: index => box.picked(box.keys[index])

    // A choice made in the box ends its binding, so the entry is put back after every change
    function show() {
        Qt.callLater(function () {
            box.currentIndex = box.chosen;
        });
    }
    Component.onCompleted: show()
    onCountChanged: show()
    onChosenChanged: show()
    onCurrentIndexChanged: {
        if (currentIndex !== chosen) {
            show();
        }
    }
}
