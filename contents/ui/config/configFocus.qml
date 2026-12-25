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
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "controls"
import "../js/ical.js" as ICal
import "../js/usage.js" as Usage

// "Focus" settings page: the Pomodoro timer of the Focus tab. How long the phases are,
// what starts by itself, and what is stored (with a button to delete it).
// The notifications (and their texts) are on the Notifications page, with the others.
KCM.SimpleKCM {
    id: page

    property bool cfg_focusEnabled: true
    property int cfg_focusMinutes: 25
    property int cfg_shortBreakMinutes: 5
    property int cfg_longBreakMinutes: 15
    property int cfg_sessionsBeforeLongBreak: 4
    property bool cfg_autoStartBreaks: false
    property bool cfg_autoStartFocus: false
    property bool cfg_focusPauseOnLock: true
    property bool cfg_focusDoNotDisturb: false
    property bool cfg_focusCalendarEnabled: false
    property string cfg_focusCalendarSources: "[]"
    property int cfg_focusCalendarMinutes: 0
    property bool cfg_focusTasksEnabled: true
    property bool cfg_focusSoundsEnabled: true
    property bool cfg_focusSoundsOnline: false
    property bool cfg_focusSoundsWithTimer: false
    property int cfg_focusSoundsSelected: 0
    property bool cfg_focusSoundsAll: false
    property bool cfg_focusAlarmEnabled: true
    property string cfg_focusAlarmFocusSound: "builtin:bell"
    property string cfg_focusAlarmBreakSound: "builtin:chime"
    property int cfg_focusReminderMinutes: 5

    property bool cfg_focusEnabledDefault: true
    property int cfg_focusMinutesDefault: 25
    property int cfg_shortBreakMinutesDefault: 5
    property int cfg_longBreakMinutesDefault: 15
    property int cfg_sessionsBeforeLongBreakDefault: 4
    property bool cfg_autoStartBreaksDefault: false
    property bool cfg_autoStartFocusDefault: false
    property bool cfg_focusPauseOnLockDefault: true
    property bool cfg_focusDoNotDisturbDefault: false
    property bool cfg_focusCalendarEnabledDefault: false
    property string cfg_focusCalendarSourcesDefault: "[]"
    property int cfg_focusCalendarMinutesDefault: 0
    property bool cfg_focusTasksEnabledDefault: true
    property bool cfg_focusSoundsEnabledDefault: true
    property bool cfg_focusSoundsOnlineDefault: false
    property bool cfg_focusSoundsWithTimerDefault: false
    property int cfg_focusSoundsSelectedDefault: 0
    property bool cfg_focusSoundsAllDefault: false
    property bool cfg_focusAlarmEnabledDefault: true
    property string cfg_focusAlarmFocusSoundDefault: "builtin:bell"
    property string cfg_focusAlarmBreakSoundDefault: "builtin:chime"
    property int cfg_focusReminderMinutesDefault: 5

    // The focus database, when there is one: how many sessions it holds, or -1
    property int sessionCount: -1
    property int taskCount: 0
    property int soundCount: 0
    // The sounds the person added: [{ id, title, source, online }], read from the database
    property var soundEntries: []
    // The sounds that come with the widget, then the person's: what can be chosen to play
    readonly property var libraryEntries: (catalogLoader.item ? catalogLoader.item.musicEntries : []).concat(soundEntries)
    // The one that is played: the chosen one, or the first
    readonly property int effectiveSelected: {
        for (var i = 0; i < libraryEntries.length; i++) {
            if (libraryEntries[i].id === cfg_focusSoundsSelected) {
                return cfg_focusSoundsSelected;
            }
        }
        return libraryEntries.length > 0 ? libraryEntries[0].id : 0;
    }
    // What is playing in the preview now (an address), "" when nothing
    property string previewUrl: ""
    // What went wrong with the last sound that was tried
    property string soundProblem: ""
    property bool databaseMissing: false

    Component.onCompleted: readCount()

    // Everything on this page back to how it was when the widget was installed
    function resetAll() {
        cfg_focusEnabled = cfg_focusEnabledDefault;
        cfg_focusMinutes = cfg_focusMinutesDefault;
        cfg_shortBreakMinutes = cfg_shortBreakMinutesDefault;
        cfg_longBreakMinutes = cfg_longBreakMinutesDefault;
        cfg_sessionsBeforeLongBreak = cfg_sessionsBeforeLongBreakDefault;
        cfg_autoStartBreaks = cfg_autoStartBreaksDefault;
        cfg_autoStartFocus = cfg_autoStartFocusDefault;
        cfg_focusPauseOnLock = cfg_focusPauseOnLockDefault;
        cfg_focusDoNotDisturb = cfg_focusDoNotDisturbDefault;
        cfg_focusCalendarEnabled = cfg_focusCalendarEnabledDefault;
        cfg_focusCalendarSources = cfg_focusCalendarSourcesDefault;
        cfg_focusCalendarMinutes = cfg_focusCalendarMinutesDefault;
        cfg_focusTasksEnabled = cfg_focusTasksEnabledDefault;
        cfg_focusSoundsEnabled = cfg_focusSoundsEnabledDefault;
        cfg_focusSoundsOnline = cfg_focusSoundsOnlineDefault;
        cfg_focusSoundsWithTimer = cfg_focusSoundsWithTimerDefault;
        cfg_focusSoundsSelected = cfg_focusSoundsSelectedDefault;
        cfg_focusSoundsAll = cfg_focusSoundsAllDefault;
        cfg_focusAlarmEnabled = cfg_focusAlarmEnabledDefault;
        cfg_focusAlarmFocusSound = cfg_focusAlarmFocusSoundDefault;
        cfg_focusAlarmBreakSound = cfg_focusAlarmBreakSoundDefault;
        cfg_focusReminderMinutes = cfg_focusReminderMinutesDefault;
    }

    // The calendar files and folders that are set (clean paths)
    function calendarSources() {
        return ICal.cleanSources(cfg_focusCalendarSources);
    }

    // Adds a path (or file:// address); false when it is not a usable path or there are too many
    function addCalendarSource(text) {
        var path = ICal.cleanPath(text);
        var list = calendarSources();
        if (path === "" || list.length >= ICal.MAX_SOURCES) {
            return false;
        }
        if (list.indexOf(path) < 0) {
            list.push(path);
            cfg_focusCalendarSources = JSON.stringify(list);
        }
        return true;
    }

    function removeCalendarSource(path) {
        cfg_focusCalendarSources = JSON.stringify(calendarSources().filter(p => p !== path));
    }

    // Reads how many sessions are stored. The dialog only looks: the tables are made
    // by the widget, so a computer where the Focus tab was never used has none.
    function readCount() {
        if (focusDb.status !== Loader.Ready || !focusDb.item) {
            databaseMissing = true;
            sessionCount = -1;
            taskCount = 0;
            soundCount = 0;
            soundEntries = [];
            return;
        }
        if (!focusDb.item.open(false)) {
            // No tables yet is not a problem; nothing to delete
            databaseMissing = false;
            sessionCount = 0;
            taskCount = 0;
            soundCount = 0;
            soundEntries = [];
            return;
        }
        var counts = focusDb.item.counts();
        databaseMissing = false;
        sessionCount = counts !== null ? counts.sessions : -1;
        taskCount = counts !== null ? counts.tasks : 0;
        soundCount = counts !== null ? counts.sounds : 0;
        soundEntries = focusDb.item.sounds();
    }

    // The widget is told that the sounds changed, so that it reads them again
    function _soundsChanged() {
        var cfg = Plasmoid.configuration;
        cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
        readCount();
    }

    // Adds the files that the person picked ("file:///..." addresses) to the list
    function addSoundFiles(urls) {
        soundProblem = "";
        if (focusDb.status !== Loader.Ready || !focusDb.item || !focusDb.item.open(true)) {
            soundProblem = i18n("The list of sounds cannot be stored here (the database module of Qt is missing).");
            return 0;
        }
        var added = 0;
        for (var i = 0; i < urls.length; i++) {
            if (focusDb.item.addSound("", String(urls[i]), false) > 0) {
                added++;
            }
        }
        if (added < urls.length) {
            soundProblem = i18n("Not every file could be added (the list holds up to 50 sounds, and only files on this computer can be added here).");
        }
        _soundsChanged();
        return added;
    }

    // Adds an internet address (only when addresses are allowed above)
    function addSoundAddress(title, address) {
        soundProblem = "";
        var url = String(address).trim();
        if (!cfg_focusSoundsOnline) {
            soundProblem = i18n("Internet addresses are not allowed: turn them on above first.");
            return false;
        }
        if (focusDb.status !== Loader.Ready || !focusDb.item || !focusDb.item.open(true)) {
            soundProblem = i18n("The list of sounds cannot be stored here (the database module of Qt is missing).");
            return false;
        }
        if (focusDb.item.addSound(String(title).trim(), url, true) <= 0) {
            soundProblem = i18n("This is not an address that can be played (it must start with http:// or https://), or the list is full.");
            return false;
        }
        _soundsChanged();
        return true;
    }

    function renameSoundEntry(id, title) {
        if (focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.renameSound(id, String(title).trim())) {
            _soundsChanged();
        }
    }

    function removeSoundEntry(id) {
        if (focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.deleteSound(id)) {
            if (cfg_focusSoundsSelected === id) {
                cfg_focusSoundsSelected = 0;
            }
            _soundsChanged();
        }
    }

    // Hears an address: plays it, or stops it when it is the one that is playing.
    function preview(url) {
        var player = previewLoader.item;
        if (!player || url === "") {
            soundProblem = i18n("Sound cannot be played here (the sound module of Qt, QtMultimedia, is missing).");
            return;
        }
        soundProblem = "";
        if (previewUrl === url) {
            player.halt();
            previewUrl = "";
            previewCut.stop();
            return;
        }
        player.loop = false;
        previewUrl = url;
        player.start(url);
        previewCut.restart();
    }

    // Empties the playlist of the Sounds (the files themselves are not touched)
    function deleteSounds() {
        deleteSoundsMessage.visible = false;
        result.visible = false;
        var ok = focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.deleteAllSounds();
        if (ok) {
            var cfg = Plasmoid.configuration;
            cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
            result.type = Kirigami.MessageType.Positive;
            result.text = i18n("The list of sounds was emptied.");
        } else {
            result.type = Kirigami.MessageType.Error;
            result.text = i18n("The list of sounds could not be emptied.");
        }
        result.visible = true;
        readCount();
    }

    // Deletes every task (the focus sessions are kept, without a task) and tells the
    // widget to read them again
    function deleteTasks() {
        deleteTasksMessage.visible = false;
        result.visible = false;
        var ok = focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.deleteAllTasks();
        if (ok) {
            var cfg = Plasmoid.configuration;
            cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
            result.type = Kirigami.MessageType.Positive;
            result.text = i18n("The tasks were deleted.");
        } else {
            result.type = Kirigami.MessageType.Error;
            result.text = i18n("The tasks could not be deleted.");
        }
        result.visible = true;
        readCount();
    }

    // Deletes every focus session (the timer, if one is running, is kept) and tells the
    // widget to read them again
    function deleteSessions() {
        deleteMessage.visible = false;
        result.visible = false;
        var ok = focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.deleteSessions();
        if (ok) {
            var cfg = Plasmoid.configuration;
            cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
            result.type = Kirigami.MessageType.Positive;
            result.text = i18n("The focus sessions were deleted.");
        } else {
            result.type = Kirigami.MessageType.Error;
            result.text = i18n("The focus sessions could not be deleted.");
        }
        result.visible = true;
        readCount();
    }

    // Loaded through a Loader because the Qt module behind it (QtQuick.LocalStorage)
    // may not be installed
    Loader {
        id: focusDb
        visible: false
        source: "../components/core/FocusBackend.qml"
        onLoaded: page.readCount()
        onStatusChanged: {
            if (status === Loader.Error) {
                page.readCount();
            }
        }
    }

    // The names of the sounds that come with the widget
    Loader {
        id: catalogLoader
        visible: false
        source: "../components/core/FocusSoundCatalog.qml"
    }

    // The one player of the page, for hearing a sound before choosing it (QtMultimedia may
    // be missing: then there is just no sound here)
    Loader {
        id: previewLoader
        visible: false
        source: "../components/core/FocusPlayer.qml"
    }

    Connections {
        target: previewLoader.item
        enabled: previewLoader.item !== null

        function onEnded() {
            page.previewUrl = "";
        }

        function onFailed(message) {
            page.previewUrl = "";
            page.soundProblem = i18n("This sound could not be played: %1", message);
        }
    }

    // A sound that is heard here is cut off after 20 seconds
    Timer {
        id: previewCut
        interval: 20000
        onTriggered: {
            if (previewLoader.item) {
                previewLoader.item.halt();
            }
            page.previewUrl = "";
        }
    }

    ConfigGrid {
        width: page.availableWidth

        SectionHeader {
            title: i18n("Focus timer")
        }

        FormRow {
            label: i18n("Focus timer:")

            LabeledSwitch {
                id: enabledSwitch
                text: checked ? i18n("Show the Focus tab and the timer") : i18n("Off: the Focus tab, its sections and the timer are hidden")
                checked: page.cfg_focusEnabled
                onToggled: page.cfg_focusEnabled = checked
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("A Pomodoro timer: focus sessions followed by short breaks, and a longer break after every few sessions. It only keeps time and tells you; nothing is blocked or closed.")
        }

        // ── Lengths ──────────────────────────────────────────────
        SectionHeader {
            title: i18n("Lengths")
        }

        FormRow {
            label: i18n("Focus session (minutes):")
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 1
                to: 180
                value: page.cfg_focusMinutes
                onValueModified: page.cfg_focusMinutes = value
            }
        }

        FormRow {
            label: i18n("Short break (minutes):")
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 1
                to: 60
                value: page.cfg_shortBreakMinutes
                onValueModified: page.cfg_shortBreakMinutes = value
            }
        }

        FormRow {
            label: i18n("Long break (minutes):")
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 1
                to: 120
                value: page.cfg_longBreakMinutes
                onValueModified: page.cfg_longBreakMinutes = value
            }
        }

        FormRow {
            label: i18n("Long break after:")
            labelOnTop: true
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 2
                to: 12
                value: page.cfg_sessionsBeforeLongBreak
                textFromValue: function (value) {
                    return i18np("%1 session", "%1 sessions", value);
                }
                valueFromText: function (text) {
                    var n = parseInt(text, 10);
                    return isNaN(n) ? page.cfg_sessionsBeforeLongBreak : n;
                }
                onValueModified: page.cfg_sessionsBeforeLongBreak = value
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("These are the usual lengths. A change applies from the next phase; the one that is running keeps its length. In the Focus tab you can choose another length for the next phase only, and these stay as they are.")
        }

        // ── Behaviour ────────────────────────────────────────────
        SectionHeader {
            title: i18n("Behavior")
        }

        FormRow {
            label: i18n("Breaks:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: i18n("Start a break by itself when a focus session ends")
                checked: page.cfg_autoStartBreaks
                onToggled: page.cfg_autoStartBreaks = checked
            }
        }

        FormRow {
            label: i18n("Focus sessions:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: i18n("Start the next focus session by itself when a break ends")
                checked: page.cfg_autoStartFocus
                onToggled: page.cfg_autoStartFocus = checked
            }
        }

        FormRow {
            label: i18n("Screen lock:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: i18n("Pause a focus session while the screen is locked")
                checked: page.cfg_focusPauseOnLock
                onToggled: page.cfg_focusPauseOnLock = checked
            }
        }

        FormRow {
            label: i18n("Do Not Disturb:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: i18n("Hold back notifications while a focus session runs")
                checked: page.cfg_focusDoNotDisturb
                onToggled: page.cfg_focusDoNotDisturb = checked
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("Plasma's own Do Not Disturb is switched on when a focus session starts and off when it is paused, stopped or over, so other applications stay quiet while you work. It ends a few seconds before the planned end of the session, so the “session finished” message of this widget is shown, and it ends by itself even if Plasma is restarted. Nothing is changed if Do Not Disturb is already on (by you, by a schedule or by an application), and if you switch it off yourself during a session it stays off. Notifications that arrive meanwhile are kept in the notification history.")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: page.cfg_focusDoNotDisturb && enabledSwitch.checked && dndProbe.status === Loader.Error
            type: Kirigami.MessageType.Warning
            showCloseButton: true
            text: i18n("This Plasma does not offer the module that sets Do Not Disturb (org.kde.notificationmanager), so this option has no effect here.")
        }

        // Only to find out whether the module is there
        Loader {
            id: dndProbe
            visible: false
            active: page.cfg_focusDoNotDisturb
            source: "../components/core/FocusDnd.qml"
        }

        FormRow {
            label: i18n("Reminders (minutes):")
            labelOnTop: true
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 0
                to: 60
                value: page.cfg_focusReminderMinutes
                onValueModified: page.cfg_focusReminderMinutes = value
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("When a phase ends and does not start by itself, you are reminded every this many minutes, up to three times. 0 means no reminders. The notifications themselves are turned on and off, and their texts changed, in the Notifications settings.")
        }

        // ── Tasks ────────────────────────────────────────────────
        SectionHeader {
            title: i18n("Tasks")
        }

        FormRow {
            label: i18n("Tasks:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: checked ? i18n("Show the Tasks sub-tab") : i18n("Off: the Tasks sub-tab is hidden")
                checked: page.cfg_focusTasksEnabled
                onToggled: page.cfg_focusTasksEnabled = checked
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("A short to-do list of your own, kept on this computer. Choose a task in the Focus tab and the focus sessions are counted for it. The widget does not connect to any other task manager; below, it can read the to-dos of calendar files. Turning this off hides the sub-tab and keeps your tasks.")
        }

        // ── Calendar files ───────────────────────────────────────
        SectionHeader {
            title: i18n("Tasks from calendar files (experimental)")
        }

        FormRow {
            label: i18n("Calendar files:")
            enabled: enabledSwitch.checked && page.cfg_focusTasksEnabled

            LabeledSwitch {
                text: checked ? i18n("On: the Tasks sub-tab has an “Import from calendar files” button") : i18n("Off: no calendar file is read")
                checked: page.cfg_focusCalendarEnabled
                onToggled: page.cfg_focusCalendarEnabled = checked
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("Brings the open to-dos (VTODO) of iCalendar files (.ics) in as tasks, for example the files of KOrganizer or of Akonadi's “iCal” calendar resources, a folder of .ics files, or an export from Thunderbird or Nextcloud. The widget cannot read Akonadi's database or Zanshin directly, only such files. It only reads: nothing is written to the files, nothing is sent anywhere, and only the title and state of each to-do are kept. A to-do that is finished in the file is marked done here; finishing a task here does not change the file. A task that you delete is not brought back. The paths are kept in this widget's settings and are not part of the backup.")
        }

        FormRow {
            label: i18n("Files and folders:")
            labelOnTop: true
            enabled: enabledSwitch.checked && page.cfg_focusTasksEnabled && page.cfg_focusCalendarEnabled

            ColumnLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 40
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: page.calendarSources()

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
                            onClicked: page.removeCalendarSource(sourceRow.modelData)
                            PlasmaComponents3.ToolTip.visible: hovered
                            PlasmaComponents3.ToolTip.text: i18n("Stop reading this one")
                        }
                    }
                }

                PlasmaComponents3.Label {
                    visible: page.calendarSources().length === 0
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
                            if (page.addCalendarSource(sourceField.text)) {
                                sourceField.text = "";
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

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
                            enabled: page.calendarSources().indexOf(foundRow.modelData) < 0
                            onClicked: page.addCalendarSource(foundRow.modelData)
                        }
                    }
                }
            }
        }

        FormRow {
            label: i18n("Read again every (minutes):")
            labelOnTop: true
            enabled: enabledSwitch.checked && page.cfg_focusTasksEnabled && page.cfg_focusCalendarEnabled

            PlasmaComponents3.SpinBox {
                from: 0
                to: 1440
                value: page.cfg_focusCalendarMinutes
                onValueModified: page.cfg_focusCalendarMinutes = value
                textFromValue: function (v) {
                    return v === 0 ? i18n("Only on request") : String(v);
                }
            }
        }

        FileDialog {
            id: calendarFileDialog
            title: i18n("Choose a calendar file")
            fileMode: FileDialog.OpenFile
            nameFilters: [i18n("Calendar files (*.ics)"), i18n("All files (*)")]
            onAccepted: page.addCalendarSource(String(selectedFile))
        }

        FolderDialog {
            id: calendarFolderDialog
            title: i18n("Choose a folder with calendar files")
            onAccepted: page.addCalendarSource(String(selectedFolder))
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

        // ── Alarm sounds ─────────────────────────────────────────
        SectionHeader {
            title: i18n("Alarm sounds")
        }

        FormRow {
            label: i18n("Alarm:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: checked ? i18n("A sound plays when a focus session or a break ends") : i18n("Off: no sound at the end")
                checked: page.cfg_focusAlarmEnabled
                onToggled: page.cfg_focusAlarmEnabled = checked
            }
        }

        FormRow {
            label: i18n("End of a focus session:")
            enabled: enabledSwitch.checked && page.cfg_focusAlarmEnabled

            AlarmSoundBox {
                catalog: catalogLoader.item
                value: page.cfg_focusAlarmFocusSound
                previewing: catalogLoader.item !== null && value !== "" && page.previewUrl === catalogLoader.item.alarmUrl(value)
                onPicked: v => page.cfg_focusAlarmFocusSound = v
                onPreview: v => page.preview(catalogLoader.item ? catalogLoader.item.alarmUrl(v) : "")
            }
        }

        FormRow {
            label: i18n("End of a break:")
            enabled: enabledSwitch.checked && page.cfg_focusAlarmEnabled

            AlarmSoundBox {
                catalog: catalogLoader.item
                value: page.cfg_focusAlarmBreakSound
                previewing: catalogLoader.item !== null && value !== "" && page.previewUrl === catalogLoader.item.alarmUrl(value)
                onPicked: v => page.cfg_focusAlarmBreakSound = v
                onPreview: v => page.preview(catalogLoader.item ? catalogLoader.item.alarmUrl(v) : "")
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("The sound plays when a focus session or a break ends by itself, not when you stop or skip it, for at most 15 seconds. The sounds that come with the widget are small files made for it and free to use (see the folder “sounds” in the widget). Choose “Choose a file…” for a sound of your own: it is played from where it is and never copied. How loud it is, is the volume of Plasma: change it in the audio volume applet of the panel (this widget has its own slider under Applications).")
        }

        // ── Music ────────────────────────────────────────────────
        SectionHeader {
            title: i18n("Music")
        }

        FormRow {
            label: i18n("Music:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: checked ? i18n("On: the Timer page has a “Play music” button") : i18n("Off: no music")
                checked: page.cfg_focusSoundsEnabled
                onToggled: page.cfg_focusSoundsEnabled = checked
            }
        }

        FormRow {
            label: i18n("With the timer:")
            enabled: enabledSwitch.checked && page.cfg_focusSoundsEnabled

            LabeledSwitch {
                text: i18n("Play while I focus")
                checked: page.cfg_focusSoundsWithTimer
                onToggled: page.cfg_focusSoundsWithTimer = checked
            }
        }

        FormRow {
            label: i18n("Play:")
            enabled: enabledSwitch.checked && page.cfg_focusSoundsEnabled

            PlasmaComponents3.ComboBox {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 18
                Layout.maximumWidth: Kirigami.Units.gridUnit * 18
                Layout.fillWidth: true
                model: [i18n("The chosen sound again and again"), i18n("The whole list, one after the other")]
                currentIndex: page.cfg_focusSoundsAll ? 1 : 0
                onActivated: index => page.cfg_focusSoundsAll = index === 1
            }
        }

        FormRow {
            label: i18n("Sounds:")
            labelOnTop: true
            enabled: enabledSwitch.checked && page.cfg_focusSoundsEnabled

            ColumnLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 40
                spacing: Kirigami.Units.smallSpacing

                // The sounds that come with the widget, then the ones that were added
                Repeater {
                    model: page.libraryEntries

                    RowLayout {
                        id: entryRow

                        required property var modelData
                        property bool editing: false
                        readonly property bool previewing: page.previewUrl === modelData.source

                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents3.RadioButton {
                            checked: page.effectiveSelected === entryRow.modelData.id
                            onClicked: page.cfg_focusSoundsSelected = entryRow.modelData.id
                            visible: !entryRow.editing
                            Layout.fillWidth: true
                            text: entryRow.modelData.title + (entryRow.modelData.online ? " · " + i18n("internet") : "") + (entryRow.modelData.builtin ? "" : "")
                        }

                        PlasmaComponents3.TextField {
                            id: renameField
                            visible: entryRow.editing
                            Layout.fillWidth: true
                            text: entryRow.modelData.title
                            maximumLength: 120
                            onAccepted: {
                                page.renameSoundEntry(entryRow.modelData.id, text);
                                entryRow.editing = false;
                            }
                            Keys.onEscapePressed: entryRow.editing = false
                        }

                        PlasmaComponents3.ToolButton {
                            icon.name: entryRow.previewing ? "media-playback-stop" : "media-playback-start"
                            enabled: !entryRow.modelData.online || page.cfg_focusSoundsOnline
                            onClicked: page.preview(entryRow.modelData.source)
                            PlasmaComponents3.ToolTip.visible: hovered
                            PlasmaComponents3.ToolTip.text: entryRow.previewing ? i18n("Stop") : i18n("Hear it")
                        }

                        PlasmaComponents3.ToolButton {
                            visible: !entryRow.modelData.builtin
                            icon.name: entryRow.editing ? "dialog-ok" : "edit-rename"
                            onClicked: {
                                if (entryRow.editing) {
                                    renameField.accepted();
                                } else {
                                    entryRow.editing = true;
                                    renameField.forceActiveFocus();
                                }
                            }
                            PlasmaComponents3.ToolTip.visible: hovered
                            PlasmaComponents3.ToolTip.text: i18n("Rename")
                        }

                        PlasmaComponents3.ToolButton {
                            visible: !entryRow.modelData.builtin
                            icon.name: "list-remove"
                            onClicked: page.removeSoundEntry(entryRow.modelData.id)
                            PlasmaComponents3.ToolTip.visible: hovered
                            PlasmaComponents3.ToolTip.text: i18n("Remove from the list (the file is not touched)")
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    PlasmaComponents3.Button {
                        text: i18n("Add files…")
                        icon.name: "list-add"
                        onClicked: soundFilesDialog.open()
                    }

                    PlasmaComponents3.Button {
                        visible: page.soundCount > 0
                        text: i18n("Empty my list…")
                        icon.name: "edit-delete"
                        onClicked: deleteSoundsMessage.visible = true
                    }
                }
            }
        }

        // The switch and the fields that it unlocks, together. The fields are always
        // there, and read-only while addresses are not allowed.
        FormRow {
            label: i18n("Internet addresses:")
            labelOnTop: true
            enabled: enabledSwitch.checked && page.cfg_focusSoundsEnabled

            ColumnLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 40
                spacing: Kirigami.Units.smallSpacing

                LabeledSwitch {
                    text: checked ? i18n("Allowed: you can add the address of a stream") : i18n("Not allowed: only files on this computer")
                    checked: page.cfg_focusSoundsOnline
                    onToggled: page.cfg_focusSoundsOnline = checked
                }

                PlasmaComponents3.TextField {
                    id: addressField
                    objectName: "addressField"
                    Layout.fillWidth: true
                    readOnly: !page.cfg_focusSoundsOnline
                    opacity: readOnly ? 0.6 : 1
                    placeholderText: i18n("https://… address of a stream or of an audio file")
                }

                RowLayout {
                    Layout.fillWidth: true

                    PlasmaComponents3.TextField {
                        id: addressName
                        objectName: "addressName"
                        Layout.fillWidth: true
                        readOnly: !page.cfg_focusSoundsOnline
                        opacity: readOnly ? 0.6 : 1
                        placeholderText: i18n("Name")
                        maximumLength: 120
                    }

                    PlasmaComponents3.Button {
                        text: i18n("Add address")
                        icon.name: "list-add"
                        enabled: page.cfg_focusSoundsOnline && addressField.text.trim() !== ""
                        onClicked: {
                            if (page.addSoundAddress(addressName.text, addressField.text)) {
                                addressField.text = "";
                                addressName.text = "";
                            }
                        }
                    }
                }

                PlasmaComponents3.Label {
                    visible: page.soundProblem !== ""
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    color: Kirigami.Theme.negativeTextColor
                    text: page.soundProblem
                }
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("The widget comes with a few calm loops (soft rain, calm pads, a music box, ocean waves) that were made for it and are free to use; they are about 0.1 to 0.3 MB each and are played from the widget's folder, so nothing is downloaded. Add your own audio files if you like: they are played from where they are and never copied. Nothing plays until you press “Play music” on the Timer page, or turn on “Play while I focus”, which starts the music with a focus session and pauses it when the session is paused, locked or over, or a break begins. Internet addresses are off by default, because playing one makes this computer connect to that server, which can see your IP address; nothing is fetched unless you add an address yourself and play it. Your list is kept in the focus database and is not included in the backup. The volume is the one of Plasma: use the audio volume applet of the panel (this widget has its own slider under Applications).")
        }

        Kirigami.InlineMessage {
            id: deleteSoundsMessage
            Layout.fillWidth: true
            visible: false
            type: Kirigami.MessageType.Warning
            showCloseButton: true
            text: i18n("Your list of sounds will be emptied. The sounds that come with the widget and the files on this computer are not touched.")
            actions: [
                Kirigami.Action {
                    text: i18n("Empty the list")
                    icon.name: "edit-delete"
                    onTriggered: page.deleteSounds()
                }
            ]
        }

        FileDialog {
            id: soundFilesDialog
            title: i18n("Choose sounds")
            fileMode: FileDialog.OpenFiles
            nameFilters: [i18n("Audio files (*.ogg *.oga *.opus *.mp3 *.flac *.wav *.m4a *.aac)"), i18n("All files (*)")]
            onAccepted: page.addSoundFiles(selectedFiles)
        }

        // ── Privacy and data ─────────────────────────────────────
        SectionHeader {
            title: i18n("Privacy and data")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("Everything stays on this computer, in a database of its own (separate from the usage history); nothing is sent anywhere (the one exception is an internet address that you add to the Sounds and then play). For each focus session the start and end, how long it ran and whether it was finished are stored, and which task it was for (as a number; the title is only kept with the task itself). Your tasks and the list of sounds (the names, and the file or internet address of each) are stored as you typed or picked them. When the monitoring of applications is on (General settings), the five applications used most during the session are stored too; the applications you excluded there never are. Sessions, and tasks that have been done for longer, are deleted after the time set in General settings > Keep history for.")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 40
            visible: page.databaseMissing
            type: Kirigami.MessageType.Warning
            showCloseButton: true
            text: i18n("The database module of Qt (QtQuick.LocalStorage) is not installed. The timer works, but it forgets a running session when the shell restarts and no sessions are kept.")
        }

        FormRow {
            label: i18n("Stored:")
            visible: page.sessionCount >= 0

            PlasmaComponents3.Label {
                text: i18np("%1 focus session", "%1 focus sessions", page.sessionCount) + " · " + i18np("%1 task", "%1 tasks", page.taskCount) + " · " + i18np("%1 sound", "%1 sounds", page.soundCount)
            }
        }

        FormRow {
            label: i18n("Delete sessions:")
            visible: page.sessionCount > 0
            labelOnTop: true

            PlasmaComponents3.Button {
                text: i18n("Delete focus history…")
                icon.name: "edit-delete"
                onClicked: deleteMessage.visible = true
            }
        }

        FormRow {
            label: i18n("Delete tasks:")
            visible: page.taskCount > 0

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
                    onTriggered: page.deleteTasks()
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
            text: i18n("Every recorded focus session will be deleted from this computer for good. The tasks, the usage history and the settings are kept.")
            actions: [
                Kirigami.Action {
                    text: i18n("Delete")
                    icon.name: "edit-delete"
                    onTriggered: page.deleteSessions()
                }
            ]
        }

        Kirigami.InlineMessage {
            id: result
            Layout.fillWidth: true
            visible: false
            showCloseButton: true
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
                onClicked: page.resetAll()
            }
        }
    }
}
