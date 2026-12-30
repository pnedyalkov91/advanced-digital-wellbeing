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
import "../format"

// The imported tasks that the person has hidden, folded away, each with a button that
// shows it again (and one that deletes it, once it is deleted where it came from). Used by the Tasks sub-tab and by the settings page.
ColumnLayout {
    id: hidden

    // Tasks as Db.tasks gives them
    property var tasks: []
    property bool open: false

    signal shown(int id)
    signal removed(int id)

    visible: tasks.length > 0
    spacing: Kirigami.Units.smallSpacing

    TaskSource {
        id: sourceText
    }

    PlasmaComponents3.ToolButton {
        objectName: "hiddenToggle"
        icon.name: hidden.open ? "arrow-down" : "arrow-right"
        text: i18n("Hidden tasks (%1)", hidden.tasks.length)
        onClicked: hidden.open = !hidden.open
    }

    Repeater {
        model: hidden.open ? hidden.tasks : []

        RowLayout {
            id: line

            required property var modelData

            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: line.modelData.title
                    elide: Text.ElideRight
                    font.strikeout: line.modelData.done
                    opacity: 0.65
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: sourceText.text(line.modelData)
                    elide: Text.ElideRight
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.65
                }
            }

            PlasmaComponents3.ToolButton {
                objectName: "showButton" + line.modelData.id
                icon.name: "view-visible"
                text: i18n("Show")
                onClicked: hidden.shown(line.modelData.id)
            }

            PlasmaComponents3.ToolButton {
                objectName: "deleteHiddenButton" + line.modelData.id
                visible: line.modelData.gone === true
                icon.name: "edit-delete"
                onClicked: hidden.removed(line.modelData.id)
                Accessible.name: i18n("Delete the task")
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.text: Accessible.name
            }
        }
    }
}
