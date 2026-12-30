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
import QtQuick.Window
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../sections"
import "../format"
import "../widgets"

// The Tasks sub-tab of the Focus tab: a short to-do list of the person's own. Choosing a
// task ("Focus on it") counts the focus sessions for it. Nothing here is shared with
// another program; the tasks are in the focus database of this widget.
// `engine` is the FocusEngine; this only shows it and calls its actions.
ColumnLayout {
    id: page

    property var engine: null
    // FocusCalendar: brings in to-dos from calendar files (null or off: no button)
    property var calendar: null

    // The last try to add a task was refused because there are too many
    property bool limitReached: false

    readonly property bool available: engine !== null && engine.tasksAvailable

    // There is no scan button here: the tasks are read again when this page comes on
    // screen, and on the schedule of the settings
    readonly property bool onScreen: visible && Window.window !== null && Window.window.visible
    onOnScreenChanged: {
        if (onScreen && calendar) {
            calendar.refresh();
        }
    }

    // The due date of the task being typed, "" for none
    property string newDue: ""
    property bool pickingNew: false

    function add() {
        var answer = engine.addTask(field.text, newDue);
        limitReached = answer === "limit";
        if (answer === "ok") {
            field.text = "";
            newDue = "";
            pickingNew = false;
        }
        field.forceActiveFocus();
    }

    DueFormat {
        id: dueFormat
    }

    spacing: Kirigami.Units.largeSpacing

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: page.engine !== null && !page.engine.tasksAvailable
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("Tasks are kept in the focus database, and it is not available (the database module of Qt is missing or refused a write), so they cannot be used now.")
    }

    // ── Add ──────────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        enabled: page.available

        PlasmaComponents3.TextField {
            id: field
            Layout.fillWidth: true
            placeholderText: i18n("Add a task…")
            maximumLength: page.engine ? page.engine.maxTitle : 120
            onAccepted: page.add()
            onTextEdited: page.limitReached = false
        }

        PlasmaComponents3.ToolButton {
            objectName: "newDueButton"
            icon.name: "view-calendar"
            text: page.newDue === "" ? "" : dueFormat.text(page.newDue, page.engine ? page.engine.todayKey : "")
            checkable: true
            checked: page.pickingNew
            onToggled: page.pickingNew = checked
            Accessible.name: i18n("Due date (optional)")
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.text: Accessible.name
        }

        PlasmaComponents3.Button {
            text: i18n("Add")
            icon.name: "list-add"
            enabled: field.text.trim() !== ""
            onClicked: page.add()
        }
    }

    Loader {
        Layout.fillWidth: true
        active: page.pickingNew && page.available
        visible: active
        sourceComponent: DuePicker {
            due: page.newDue
            today: page.engine.todayKey
            onPicked: due => {
                page.newDue = due;
                page.pickingNew = false;
                field.forceActiveFocus();
            }
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: page.limitReached
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: page.engine ? i18n("There are already %1 tasks, the most that can be kept. Finish or delete some to add more.", page.engine.maxTasks) : ""
    }

    // Where the imported tasks come from
    PlasmaComponents3.Label {
        objectName: "akonadiOrigin"
        Layout.fillWidth: true
        visible: page.available && page.calendar !== null && page.calendar.akonadi
        text: i18n("Tasks are imported from KDE Akonadi (Kontact, KOrganizer, Zanshin and their accounts). Hiding one here does not delete it there.")
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.65
        wrapMode: Text.WordWrap
    }

    // ── Open tasks ───────────────────────────────────────────────
    GroupHeader {
        title: page.engine ? i18n("To do (%1)", page.engine.openTasks.length) : ""
        visible: page.available
        Layout.fillWidth: true
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: page.engine ? page.engine.openTasks : []

            FocusTaskRow {
                required property var modelData
                task: modelData
                engine: page.engine
            }
        }
    }

    PlasmaComponents3.Label {
        visible: page.available && page.engine.openTasks.length === 0
        text: page.engine && page.engine.doneTasks.length > 0 ? i18n("Everything is done.") : i18n("No tasks yet. Add one above, then choose “Focus on it” to count your focus sessions for it.")
        opacity: 0.65
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth: true
    }

    // ── Done tasks ───────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        visible: page.available && page.engine.doneTasks.length > 0

        GroupHeader {
            title: page.engine ? i18n("Done (%1)", page.engine.doneTasks.length) : ""
            Layout.fillWidth: true
        }

        PlasmaComponents3.ToolButton {
            text: i18n("Clear done")
            icon.name: "edit-clear-all"
            onClicked: page.engine.clearDoneTasks()
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: page.engine ? page.engine.doneTasks : []

            FocusTaskRow {
                required property var modelData
                task: modelData
                engine: page.engine
            }
        }
    }

    // ── Hidden tasks ─────────────────────────────────────────────
    HiddenTasks {
        Layout.fillWidth: true
        visible: page.available && tasks.length > 0
        tasks: page.engine ? page.engine.hiddenTasks : []
        onShown: id => page.engine.setTaskHidden(id, false)
        onRemoved: id => page.engine.deleteTask(id)
    }
}
