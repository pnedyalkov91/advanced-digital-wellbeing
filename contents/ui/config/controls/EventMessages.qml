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
import "../editors"

// The title and text of each message of a tab, all of them, whether their popup is on
// or not.
//
// A message: { key, title, sample, soundOn, sound }, where soundOn and sound are the
// names of the cfg_ values of the sound of its event (left out where it has none).
ColumnLayout {
    id: list

    required property var configRoot
    property var messages: []

    Layout.fillWidth: true

    Repeater {
        model: list.messages

        ColumnLayout {
            id: item

            required property var modelData

            Layout.fillWidth: true

            PlasmaComponents3.Label {
                text: item.modelData.title
            }

            MessageEditor {
                settings: list.configRoot
                editable: list.configRoot.notificationsOn
                onTestRequested: list.configRoot.testMessage(item.modelData)
                messageKey: item.modelData.key
                sample: item.modelData.sample
                Layout.fillWidth: true
            }
        }
    }
}
