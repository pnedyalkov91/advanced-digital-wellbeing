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
import "../controls"

// Focus > Privacy: what is stored, deleting it, and the reset of all Focus settings.
ConfigGrid {
    id: tab

    // The settings page (configFocus) that owns the cfg_ values
    required property var configRoot

    // ── Privacy and data ─────────────────────────────────────
    SectionHeader {
        title: i18n("Privacy and data")
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("Everything stays on this computer, in a database of its own (separate from the usage history); nothing is sent anywhere (the one exception is an internet address that you add to the Sounds and then play). For each focus session the start and end, how long it ran and whether it was finished are stored, and which task it was for (as a number; the title is only kept with the task itself). For each break of a minute or more the start and end, how long it ran and its kind are stored. Your tasks (with their due dates) and the list of sounds (the names, and the file or internet address of each) are stored as you typed or picked them. When the monitoring of applications is on (General settings), the five applications used most during the session are stored too; the applications you excluded there never are. Sessions and breaks, and tasks that have been done for longer, are deleted after the time set in General settings > Keep history for.")
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: tab.configRoot.databaseMissing
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("The database module of Qt (QtQuick.LocalStorage) is not installed. The timer works, but it forgets a running session when the shell restarts and no sessions are kept.")
    }

    FormRow {
        label: i18n("Stored:")
        visible: tab.configRoot.sessionCount >= 0

        PlasmaComponents3.Label {
            text: i18np("%1 focus session", "%1 focus sessions", tab.configRoot.sessionCount) + " · " + i18np("%1 task", "%1 tasks", tab.configRoot.taskCount) + " · " + i18np("%1 sound", "%1 sounds", tab.configRoot.soundCount)
        }
    }

    FormRow {
        label: i18n("Delete sessions:")
        visible: tab.configRoot.sessionCount > 0
        labelOnTop: true

        PlasmaComponents3.Button {
            text: i18n("Delete focus history…")
            icon.name: "edit-delete"
            onClicked: deleteMessage.visible = true
        }
    }

    FormRow {
        label: i18n("Delete tasks:")
        visible: tab.configRoot.taskCount > 0

        PlasmaComponents3.Button {
            text: i18n("Delete all tasks…")
            icon.name: "edit-delete"
            onClicked: deleteTasksMessage.visible = true
        }
    }

    Kirigami.InlineMessage {
        id: deleteTasksMessage
        Layout.fillWidth: true
        visible: false
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("Every task will be deleted from this computer for good. The focus sessions are kept, without a task.")
        actions: [
            Kirigami.Action {
                text: i18n("Delete")
                icon.name: "edit-delete"
                onTriggered: {
                    deleteTasksMessage.visible = false;
                    tab.configRoot.deleteTasks();
                }
            }
        ]
    }

    // Asked before anything is deleted; the close button cancels
    Kirigami.InlineMessage {
        id: deleteMessage
        Layout.fillWidth: true
        visible: false
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("Every recorded focus session and break will be deleted from this computer for good. The tasks, the usage history and the settings are kept.")
        actions: [
            Kirigami.Action {
                text: i18n("Delete")
                icon.name: "edit-delete"
                onTriggered: {
                    deleteMessage.visible = false;
                    tab.configRoot.deleteSessions();
                }
            }
        ]
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: tab.configRoot.resultText !== ""
        type: tab.configRoot.resultFailed ? Kirigami.MessageType.Error : Kirigami.MessageType.Positive
        text: tab.configRoot.resultText
    }

    // ── Reset ────────────────────────────────────────────────
    SectionHeader {
        title: i18n("Reset")
    }

    FormRow {
        label: i18n("Focus:")

        PlasmaComponents3.Button {
            text: i18n("Reset all to default")
            icon.name: "edit-undo"
            onClicked: tab.configRoot.resetAll()
        }
    }
}
