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

// One task of the Tasks sub-tab: a check box, the title (double-click or the pencil to
// change it), how much focus time went into it, and buttons to choose and delete it.
// `task` is { id, title, done, imported, sessions, secs }; `engine` the FocusEngine.
Rectangle {
    id: row

    required property var task
    property var engine: null

    property bool editing: false
    // This task is the one the focus sessions are for
    readonly property bool chosen: engine !== null && !task.done && engine.activeTaskId === task.id

    Layout.fillWidth: true
    implicitHeight: content.implicitHeight + Kirigami.Units.smallSpacing * 2
    radius: Kirigami.Units.smallSpacing
    color: chosen ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14) : "transparent"
    border.width: chosen ? 1 : 0
    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.6)

    function startEditing() {
        editing = true;
        editor.text = task.title;
        editor.forceActiveFocus();
        editor.selectAll();
    }

    function finishEditing(save) {
        if (!editing) {
            return;
        }
        editing = false;
        if (save && editor.text.trim() !== "" && editor.text.trim() !== task.title) {
            engine.renameTask(task.id, editor.text);
        }
    }

    DurationFormat {
        id: fmt
    }

    RowLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: Kirigami.Units.smallSpacing
            rightMargin: Kirigami.Units.smallSpacing
        }
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.CheckBox {
            checked: row.task.done
            onToggled: row.engine.setTaskDone(row.task.id, checked)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PlasmaComponents3.Label {
                visible: !row.editing
                Layout.fillWidth: true
                text: row.task.title
                elide: Text.ElideRight
                font.strikeout: row.task.done
                opacity: row.task.done ? 0.55 : 1

                MouseArea {
                    anchors.fill: parent
                    enabled: !row.task.done
                    onDoubleClicked: row.startEditing()
                }
            }

            PlasmaComponents3.TextField {
                id: editor
                visible: row.editing
                Layout.fillWidth: true
                maximumLength: row.engine ? row.engine.maxTitle : 120
                onAccepted: row.finishEditing(true)
                Keys.onEscapePressed: row.finishEditing(false)
                onActiveFocusChanged: {
                    if (!activeFocus) {
                        row.finishEditing(true);
                    }
                }
            }

            PlasmaComponents3.Label {
                visible: row.task.imported === true && !row.editing
                text: i18n("From a calendar file")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.65
            }

            PlasmaComponents3.Label {
                visible: row.task.sessions > 0 && !row.editing
                text: i18np("%1 focus session", "%1 focus sessions", row.task.sessions) + " · " + fmt.text(row.task.secs)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.65
            }
        }

        PlasmaComponents3.ToolButton {
            visible: !row.task.done && !row.editing
            text: row.chosen ? i18n("Focusing on it") : i18n("Focus on it")
            checkable: true
            checked: row.chosen
            onClicked: row.engine.selectTask(row.chosen ? 0 : row.task.id)
        }

        PlasmaComponents3.ToolButton {
            visible: !row.task.done && !row.editing
            icon.name: "document-edit"
            onClicked: row.startEditing()
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.text: i18n("Change the title")
        }

        PlasmaComponents3.ToolButton {
            icon.name: "edit-delete"
            onClicked: row.engine.deleteTask(row.task.id)
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.text: i18n("Delete the task")
        }
    }
}
