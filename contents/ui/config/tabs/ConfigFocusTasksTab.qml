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
import QtQuick.Dialogs
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../controls"
import "../../components/core"
import "../../components/focus"
import "../../components/format"
import "../../components/widgets"
import "../../js/usage.js" as Usage
import "../../js/ical.js" as ICal
import "../../js/transfer.js" as Transfer

// Focus > Tasks: the Tasks sub-tab and the calendar files.
ConfigGrid {
    id: tab

    // The settings page (configFocus) that owns the cfg_ values
    required property var configRoot
    // What a due date is compared with
    readonly property string today: Usage.dateKey(Date.now())

    DueFormat {
        id: dueFormat
    }

    DurationFormat {
        id: fmtDuration
    }

    // What "Check what KDE PIM has" found, null before
    property var pimResult: null

    TaskSource {
        id: sourceText
    }

    ScanSchedule {
        id: scanSchedule
    }

    AkonadiProblem {
        id: akonadiProblem
    }

    // ── Tasks ────────────────────────────────────────────────
    SectionHeader {
        title: i18n("Tasks")
    }

    FormRow {
        label: i18n("Tasks:")
        enabled: tab.configRoot.cfg_focusEnabled

        LabeledSwitch {
            text: checked ? i18n("Show the Tasks sub-tab") : i18n("Off: the Tasks sub-tab is hidden")
            checked: tab.configRoot.cfg_focusTasksEnabled
            onToggled: tab.configRoot.cfg_focusTasksEnabled = checked
        }
    }

    FormRow {
        label: i18n("Time reached:")
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusTasksEnabled

        LabeledSwitch {
            objectName: "autoDoneSwitch"
            text: checked ? i18n("A task with its own timer is marked done") : i18n("Tasks are only marked done by hand")
            checked: tab.configRoot.cfg_focusTasksAutoDone
            onToggled: tab.configRoot.cfg_focusTasksAutoDone = checked
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("A short to-do list of your own, kept on this computer. Choose a task in the Focus tab and the focus sessions are counted for it. Below, it can also show the tasks of KDE PIM and the to-dos of calendar files. Turning this off hides the sub-tab and keeps your tasks.")
    }

    // ── Saved tasks ──────────────────────────────────────────
    SectionHeader {
        title: i18n("Saved tasks")
    }

    ColumnLayout {
        id: saved

        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        enabled: tab.configRoot.cfg_focusEnabled

        // The due date of the task being typed, "" for none
        property string newDue: ""
        property bool pickingNew: false

        function add() {
            if (newTask.text.trim() !== "" && tab.configRoot.addTask(newTask.text, newDue)) {
                newTask.text = "";
                newDue = "";
                pickingNew = false;
            }
        }

        RowLayout {
            Layout.fillWidth: true

            PlasmaComponents3.TextField {
                id: newTask
                objectName: "newTask"
                Layout.fillWidth: true
                placeholderText: i18n("Add a task…")
                maximumLength: 120
                onAccepted: saved.add()
            }

            PlasmaComponents3.ToolButton {
                objectName: "newDueButton"
                icon.name: "view-calendar"
                text: saved.newDue === "" ? "" : dueFormat.text(saved.newDue, tab.today)
                checkable: true
                checked: saved.pickingNew
                onToggled: saved.pickingNew = checked
                Accessible.name: i18n("Due date (optional)")
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.text: Accessible.name
            }

            PlasmaComponents3.Button {
                objectName: "addTask"
                text: i18n("Add")
                icon.name: "list-add"
                enabled: newTask.text.trim() !== ""
                onClicked: saved.add()
            }
        }

        Loader {
            Layout.fillWidth: true
            active: saved.pickingNew
            visible: active
            sourceComponent: DuePicker {
                due: saved.newDue
                today: tab.today
                onPicked: due => {
                    saved.newDue = due;
                    saved.pickingNew = false;
                }
            }
        }

        ProblemMessage {
            problem: tab.configRoot.taskFailed ? i18n("The task could not be saved (the list may be full).") : ""
        }

        PlasmaComponents3.Label {
            visible: tab.configRoot.tasks.length === 0
            text: i18n("No tasks yet.")
            opacity: 0.65
        }

        Repeater {
            model: tab.configRoot.tasks.filter(t => !t.hidden)

            ColumnLayout {
                id: taskRow

                required property var modelData
                property bool editing: false
                property bool picking: false
                property bool timing: false
                readonly property string due: modelData.due || ""

                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                function save() {
                    editing = false;
                    var title = titleField.text.trim();
                    if (title !== "" && title !== modelData.title) {
                        tab.configRoot.renameTask(modelData.id, title);
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents3.CheckBox {
                        objectName: "taskDone" + taskRow.modelData.id
                        checked: taskRow.modelData.done
                        onToggled: tab.configRoot.setTaskDone(taskRow.modelData.id, checked)
                        Accessible.name: i18n("Done: %1", taskRow.modelData.title)
                    }

                    PlasmaComponents3.Label {
                        visible: !taskRow.editing
                        Layout.fillWidth: true
                        text: taskRow.modelData.title
                        elide: Text.ElideRight
                        font.strikeout: taskRow.modelData.done
                        opacity: taskRow.modelData.done ? 0.55 : 1
                    }

                    PlasmaComponents3.TextField {
                        id: titleField
                        visible: taskRow.editing
                        Layout.fillWidth: true
                        maximumLength: 120
                        onAccepted: taskRow.save()
                        Keys.onEscapePressed: taskRow.editing = false
                    }

                    PlasmaComponents3.Label {
                        objectName: "dueText" + taskRow.modelData.id
                        readonly property bool late: dueFormat.overdue(taskRow.due, tab.today)
                        visible: taskRow.due !== "" && !taskRow.modelData.done && !taskRow.editing
                        text: dueFormat.text(taskRow.due, tab.today)
                        color: late ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: late || taskRow.due === tab.today ? 1 : 0.65
                    }

                    PlasmaComponents3.Label {
                        objectName: "lengthText" + taskRow.modelData.id
                        visible: taskRow.modelData.minutes > 0 && !taskRow.modelData.done && !taskRow.editing
                        text: tab.configRoot.cfg_focusTasksAutoDone && taskRow.modelData.left > 0 ? i18n("%1-minute timer · %2 left", taskRow.modelData.minutes, fmtDuration.text(Math.ceil(taskRow.modelData.left / 60) * 60)) : i18n("%1-minute timer", taskRow.modelData.minutes)
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.65
                    }

                    PlasmaComponents3.ToolButton {
                        objectName: "lengthButton" + taskRow.modelData.id
                        visible: !taskRow.modelData.done
                        icon.name: "chronometer"
                        checkable: true
                        checked: taskRow.timing
                        onToggled: taskRow.timing = checked
                        Accessible.name: i18n("Timer length of this task")
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.text: Accessible.name
                    }

                    PlasmaComponents3.ToolButton {
                        objectName: "dueButton" + taskRow.modelData.id
                        visible: !taskRow.modelData.done
                        icon.name: "view-calendar"
                        checkable: true
                        checked: taskRow.picking
                        onToggled: taskRow.picking = checked
                        Accessible.name: taskRow.due === "" ? i18n("Set a due date") : i18n("Change the due date")
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.text: Accessible.name
                    }

                    PlasmaComponents3.ToolButton {
                        objectName: "taskRename" + taskRow.modelData.id
                        visible: !taskRow.modelData.done
                        icon.name: taskRow.editing ? "dialog-ok" : "document-edit"
                        onClicked: {
                            if (taskRow.editing) {
                                taskRow.save();
                            } else {
                                titleField.text = taskRow.modelData.title;
                                taskRow.editing = true;
                                titleField.forceActiveFocus();
                            }
                        }
                        Accessible.name: i18n("Change the title")
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.text: i18n("Change the title")
                    }

                    // An imported task is only hidden, unless it is deleted where it
                    // came from
                    PlasmaComponents3.ToolButton {
                        objectName: "taskDelete" + taskRow.modelData.id
                        readonly property bool hideOnly: taskRow.modelData.imported === true && taskRow.modelData.gone !== true
                        icon.name: hideOnly ? "view-hidden" : "edit-delete"
                        onClicked: {
                            if (hideOnly) {
                                tab.configRoot.setTaskHidden(taskRow.modelData.id, true);
                            } else {
                                tab.configRoot.deleteTask(taskRow.modelData.id);
                            }
                        }
                        Accessible.name: hideOnly ? i18n("Hide the task (it is not deleted where it came from)") : i18n("Delete the task")
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.text: Accessible.name
                    }
                }

                PlasmaComponents3.Label {
                    objectName: "sourceText" + taskRow.modelData.id
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.gridUnit * 1.5
                    visible: taskRow.modelData.imported === true
                    text: sourceText.text(taskRow.modelData)
                    elide: Text.ElideRight
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    color: taskRow.modelData.gone === true ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                    opacity: taskRow.modelData.gone === true ? 1 : 0.65
                }

                Loader {
                    Layout.fillWidth: true
                    active: taskRow.timing && !taskRow.modelData.done
                    visible: active
                    sourceComponent: LengthPicker {
                        minutes: taskRow.modelData.minutes
                        fallback: tab.configRoot.cfg_focusMinutes
                        onPicked: minutes => {
                            var task = taskRow.modelData.id;
                            taskRow.timing = false;
                            tab.configRoot.setTaskMinutes(task, minutes);
                        }
                    }
                }

                Loader {
                    Layout.fillWidth: true
                    active: taskRow.picking && !taskRow.modelData.done
                    visible: active
                    sourceComponent: DuePicker {
                        due: taskRow.due
                        today: tab.today
                        onPicked: due => {
                            taskRow.picking = false;
                            tab.configRoot.setTaskDue(taskRow.modelData.id, due);
                        }
                    }
                }
            }
        }

        PlasmaComponents3.Button {
            visible: tab.configRoot.tasks.some(t => t.done && !t.hidden)
            text: i18n("Clear the done tasks")
            icon.name: "edit-clear-all"
            onClicked: tab.configRoot.clearDoneTasks()
        }

        HiddenTasks {
            Layout.fillWidth: true
            tasks: tab.configRoot.tasks.filter(t => t.hidden)
            onShown: id => tab.configRoot.setTaskHidden(id, false)
            onRemoved: id => tab.configRoot.deleteTask(id)
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            opacity: 0.75
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            text: i18n("The same list as on the Tasks sub-tab of the widget. Changes are saved at once, without “Apply”. Tasks imported from KDE PIM (Akonadi) or a calendar file are hidden rather than deleted; one that was deleted in KDE PIM can be deleted here after the next scan.")
        }
    }

    // ── KDE PIM (Akonadi) ────────────────────────────────────
    SectionHeader {
        title: i18n("Tasks from KDE PIM (Akonadi)")
    }

    FormRow {
        label: i18n("KDE PIM:")
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusTasksEnabled

        LabeledSwitch {
            objectName: "akonadiSwitch"
            text: checked ? i18n("On: its tasks are shown on the Tasks sub-tab") : i18n("Off: KDE PIM is not read")
            checked: tab.configRoot.cfg_focusAkonadiEnabled
            onToggled: tab.configRoot.cfg_focusAkonadiEnabled = checked
        }
    }

    Kirigami.InlineMessage {
        objectName: "akonadiInfo"
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("Imports your tasks from KDE Akonadi, where Kontact, KOrganizer and Zanshin keep them, including those of the accounts they sync (Google, Nextcloud, …). Akonadi's database on this computer is only read, with its own command (sqlite3, mariadb or psql): nothing is written or sent anywhere, and only the title, state and due date of each task are kept. Marking a task done or hiding it here does not change it in KDE PIM; a task finished there is marked done here.")
    }

    FormRow {
        label: i18n("Test:")
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusTasksEnabled

        PlasmaComponents3.Button {
            objectName: "akonadiCheck"
            text: pimCheck.busy ? i18n("Looking…") : i18n("Check what KDE PIM has")
            icon.name: "edit-find"
            enabled: !pimCheck.busy
            onClicked: {
                tab.pimResult = null;
                pimCheck.read();
            }
        }
    }

    Kirigami.InlineMessage {
        objectName: "akonadiResult"
        Layout.fillWidth: true
        visible: tab.pimResult !== null && !pimCheck.busy
        type: tab.pimResult && tab.pimResult.ok ? Kirigami.MessageType.Positive : Kirigami.MessageType.Warning
        text: {
            var r = tab.pimResult;
            if (!r) {
                return "";
            }
            if (!r.ok) {
                return akonadiProblem.text(r.error);
            }
            if (r.todos === 0) {
                return i18n("KDE PIM was read, but it has no tasks.");
            }
            var found = i18np("Found %1 task in KDE PIM (%2 open).", "Found %1 tasks in KDE PIM (%2 open).", r.todos, r.open);
            return r.unread > 0 ? found + " " + i18n("Some entries could not be read, so tasks deleted in KDE PIM cannot be recognized.") : found;
        }
    }

    FormRow {
        label: i18n("Scan for new tasks every (minutes):")
        labelOnTop: true
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusTasksEnabled && tab.configRoot.cfg_focusAkonadiEnabled

        PlasmaComponents3.SpinBox {
            objectName: "akonadiMinutes"
            from: 0
            to: 1440
            value: tab.configRoot.cfg_focusAkonadiMinutes
            onValueModified: tab.configRoot.cfg_focusAkonadiMinutes = value
            textFromValue: function (v) {
                return v === 0 ? i18n("Not scheduled") : String(v);
            }
        }
    }

    FormRow {
        label: i18n("Scan:")
        labelOnTop: true
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusTasksEnabled && tab.configRoot.cfg_focusAkonadiEnabled

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                objectName: "settingsScanSchedule"
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: tab.configRoot.akonadiApplied ? scanSchedule.text(tab.configRoot.akonadiLastScan, tab.configRoot.akonadiAppliedMinutes, tab.configRoot.akonadiLastError) : i18n("Press “Apply” to start scanning.")
            }

            // Why the last scan failed (the widget itself does not say)
            Kirigami.InlineMessage {
                objectName: "scanProblem"
                Layout.fillWidth: true
                visible: tab.configRoot.akonadiApplied && tab.configRoot.akonadiLastError !== ""
                type: Kirigami.MessageType.Warning
                text: tab.configRoot.akonadiLastError !== "" ? akonadiProblem.text(tab.configRoot.akonadiLastError) : ""
            }

            PlasmaComponents3.Button {
                objectName: "scanNow"
                text: i18n("Scan now")
                icon.name: "view-refresh"
                enabled: tab.configRoot.akonadiApplied
                onClicked: tab.configRoot.requestScan()
            }
        }
    }

    // Reads KDE PIM once, only to say what it finds (nothing is saved)
    AkonadiReader {
        id: pimCheck
        onFinished: pim => {
            var out = ICal.addAkonadi(ICal.readOutput("", Transfer.decodeFromShell), pim);
            tab.pimResult = out.akonadi;
        }
    }

    // ── Calendar files ───────────────────────────────────────
    SectionHeader {
        title: i18n("Tasks from calendar files (experimental)")
    }

    FormRow {
        label: i18n("Calendar files:")
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusTasksEnabled

        LabeledSwitch {
            text: checked ? i18n("On: the files are read when the Tasks sub-tab is opened") : i18n("Off: no calendar file is read")
            checked: tab.configRoot.cfg_focusCalendarEnabled
            onToggled: tab.configRoot.cfg_focusCalendarEnabled = checked
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("Brings the open to-dos (VTODO) of iCalendar files (.ics) in as tasks, for example the files of KOrganizer or of Akonadi's “iCal” calendar resources, a folder of .ics files, or an export from Thunderbird or Nextcloud. It only reads: nothing is written to the files, nothing is sent anywhere, and only the title, state and due date of each to-do are kept. A to-do that is finished in the file is marked done here; finishing a task here does not change the file. A task that you hide stays hidden. The paths are kept in this widget's settings and are not part of the backup.")
    }

    FormRow {
        label: i18n("Files and folders:")
        labelOnTop: true
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusTasksEnabled && tab.configRoot.cfg_focusCalendarEnabled

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: tab.configRoot.calendarSources()

                RowLayout {
                    id: sourceRow
                    required property string modelData
                    Layout.fillWidth: true

                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: sourceRow.modelData
                        elide: Text.ElideMiddle
                    }

                    PlasmaComponents3.ToolButton {
                        icon.name: "list-remove"
                        onClicked: tab.configRoot.removeCalendarSource(sourceRow.modelData)
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.text: i18n("Stop reading this one")
                    }
                }
            }

            PlasmaComponents3.Label {
                visible: tab.configRoot.calendarSources().length === 0
                text: i18n("None yet. Add a file or a folder.")
                opacity: 0.65
            }

            RowLayout {
                Layout.fillWidth: true

                PlasmaComponents3.TextField {
                    id: sourceField
                    Layout.fillWidth: true
                    placeholderText: i18n("/path/to/calendar.ics or a folder")
                    onAccepted: addSourceButton.clicked()
                }

                PlasmaComponents3.Button {
                    id: addSourceButton
                    text: i18n("Add")
                    icon.name: "list-add"
                    enabled: ICal.cleanPath(sourceField.text) !== ""
                    onClicked: {
                        if (tab.configRoot.addCalendarSource(sourceField.text)) {
                            sourceField.text = "";
                        }
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Button {
                    text: i18n("Choose a file…")
                    icon.name: "document-open"
                    onClicked: calendarFileDialog.open()
                }

                PlasmaComponents3.Button {
                    text: i18n("Choose a folder…")
                    icon.name: "document-open-folder"
                    onClicked: calendarFolderDialog.open()
                }

                PlasmaComponents3.Button {
                    text: finder.running ? i18n("Looking…") : i18n("Look for calendar files")
                    icon.name: "edit-find"
                    enabled: !finder.running
                    onClicked: finder.run()
                }
            }

            PlasmaComponents3.Label {
                visible: finder.searched && finder.found.length === 0 && !finder.running
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.65
                text: i18n("No .ics file was found in the usual places (the folders .local/share, Documents, Downloads and Calendars of your home folder, three levels down). Akonadi keeps the file of a calendar resource where its settings say, in KOrganizer or in Settings > Personal Information > Calendar; add that file or folder by hand.")
            }

            Repeater {
                model: finder.found

                RowLayout {
                    id: foundRow
                    required property string modelData
                    Layout.fillWidth: true

                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: foundRow.modelData
                        elide: Text.ElideMiddle
                    }

                    PlasmaComponents3.ToolButton {
                        text: i18n("Add")
                        icon.name: "list-add"
                        enabled: tab.configRoot.calendarSources().indexOf(foundRow.modelData) < 0
                        onClicked: tab.configRoot.addCalendarSource(foundRow.modelData)
                    }
                }
            }
        }
    }

    FormRow {
        label: i18n("Read the files every (minutes):")
        labelOnTop: true
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusTasksEnabled && tab.configRoot.cfg_focusCalendarEnabled

        PlasmaComponents3.SpinBox {
            from: 0
            to: 1440
            value: tab.configRoot.cfg_focusCalendarMinutes
            onValueModified: tab.configRoot.cfg_focusCalendarMinutes = value
            textFromValue: function (v) {
                return v === 0 ? i18n("Not scheduled") : String(v);
            }
        }
    }

    FileDialog {
        id: calendarFileDialog
        title: i18n("Choose a calendar file")
        fileMode: FileDialog.OpenFile
        nameFilters: [i18n("Calendar files (*.ics)"), i18n("All files (*)")]
        onAccepted: tab.configRoot.addCalendarSource(String(selectedFile))
    }

    FolderDialog {
        id: calendarFolderDialog
        title: i18n("Choose a folder with calendar files")
        onAccepted: tab.configRoot.addCalendarSource(String(selectedFolder))
    }

    // Looks for .ics files in the usual places (it only lists them)
    P5Support.DataSource {
        id: finder
        engine: "executable"
        connectedSources: []

        property bool running: false
        property bool searched: false
        property var found: []

        function run() {
            running = true;
            connectSource("find \"$HOME/.local/share\" \"$HOME/Documents\" \"$HOME/Downloads\" \"$HOME/Calendars\" -maxdepth 4 -type f -name '*.ics' 2>/dev/null | head -n 30");
        }

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            var list = [];
            var lines = String(data["stdout"] || "").split("\n");
            for (var i = 0; i < lines.length; i++) {
                var p = ICal.cleanPath(lines[i]);
                if (p !== "" && list.indexOf(p) < 0) {
                    list.push(p);
                }
            }
            found = list;
            searched = true;
            running = false;
        }
    }
}
