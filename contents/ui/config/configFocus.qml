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
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "controls"
import "tabs"
import "../js/focus.js" as Focus
import "../js/ical.js" as ICal

// "Focus" settings page: the Pomodoro timer of the Focus tab, in four tabs like the
// Appearance page:
//   Timer          the module switch, the lengths and what happens by itself
//   Music          what can be played while you focus
//   Tasks          the Tasks sub-tab and the calendar files
//   Privacy        what is stored, deleting it, and the reset
// The notifications of the timer are on the Notifications page, on its Focus tab.
//
// The page owns every cfg_ value (the settings dialog reads and writes them by name on
// this item), the database and the one player for previews; the tabs get this item as
// `configRoot`.
KCM.SimpleKCM {
    id: page

    property bool cfg_focusEnabled: true
    property string cfg_focusCustomLengths: ""
    property int cfg_focusMinutes: 25
    property int cfg_shortBreakMinutes: 5
    property int cfg_longBreakMinutes: 15
    property int cfg_sessionsBeforeLongBreak: 4
    property bool cfg_autoStartBreaks: false
    property int cfg_focusFlowRatio: 5
    property bool cfg_autoStartFocus: false
    property bool cfg_focusPauseOnLock: true
    property bool cfg_focusDoNotDisturb: false
    property bool cfg_focusAkonadiEnabled: false
    property int cfg_focusAkonadiMinutes: 15
    property bool cfg_focusCalendarEnabled: false
    property string cfg_focusCalendarSources: "[]"
    property int cfg_focusCalendarMinutes: 0
    property bool cfg_focusTasksEnabled: true
    property bool cfg_focusTasksAutoDone: true
    property bool cfg_focusSoundsEnabled: true
    property bool cfg_focusSoundsOnline: false
    property bool cfg_focusSoundsWithTimer: false
    property int cfg_focusSoundsSelected: 0
    property bool cfg_focusSoundsAll: false

    property bool cfg_focusEnabledDefault: true
    property string cfg_focusCustomLengthsDefault: ""
    property int cfg_focusMinutesDefault: 25
    property int cfg_shortBreakMinutesDefault: 5
    property int cfg_longBreakMinutesDefault: 15
    property int cfg_sessionsBeforeLongBreakDefault: 4
    property bool cfg_autoStartBreaksDefault: false
    property int cfg_focusFlowRatioDefault: 5
    property bool cfg_autoStartFocusDefault: false
    property bool cfg_focusPauseOnLockDefault: true
    property bool cfg_focusDoNotDisturbDefault: false
    property bool cfg_focusAkonadiEnabledDefault: false
    property int cfg_focusAkonadiMinutesDefault: 15
    property bool cfg_focusCalendarEnabledDefault: false
    property string cfg_focusCalendarSourcesDefault: "[]"
    property int cfg_focusCalendarMinutesDefault: 0
    property bool cfg_focusTasksEnabledDefault: true
    property bool cfg_focusTasksAutoDoneDefault: true
    property bool cfg_focusSoundsEnabledDefault: true
    property bool cfg_focusSoundsOnlineDefault: false
    property bool cfg_focusSoundsWithTimerDefault: false
    property int cfg_focusSoundsSelectedDefault: 0
    property bool cfg_focusSoundsAllDefault: false

    // The lengths as a set, the template they match ("" for own ones) and whether
    // "Custom" was picked, even if the values still are those of a template
    readonly property var lengths: ({
            focusMin: cfg_focusMinutes,
            shortMin: cfg_shortBreakMinutes,
            longMin: cfg_longBreakMinutes,
            longEvery: cfg_sessionsBeforeLongBreak
        })
    readonly property string template: Focus.templateOf(lengths)
    property bool customLengthsChosen: false

    function useTemplate(key) {
        customLengthsChosen = key === "custom";
        var next = key === "custom" ? Focus.parseLengths(cfg_focusCustomLengths) : Focus.templateLengths(key);
        if (next === null) {
            return;
        }
        // Own lengths are remembered before a template replaces them
        if (template === "") {
            cfg_focusCustomLengths = Focus.lengthsText(lengths);
        }
        cfg_focusMinutes = next.focusMin;
        cfg_shortBreakMinutes = next.shortMin;
        cfg_longBreakMinutes = next.longMin;
        cfg_sessionsBeforeLongBreak = next.longEvery;
    }

    // The focus database, when there is one: how many sessions it holds, or -1
    property int sessionCount: -1
    property int taskCount: 0
    property int soundCount: 0
    // The saved tasks, the same ones as on the Tasks sub-tab of the widget:
    // [{ id, title, done, due, imported, sessions, secs }], open ones first
    property var tasks: []
    // The tasks changed here are saved at once (not with "Apply"); false when that failed
    property bool taskFailed: false
    property int _tasksRev: -1
    // The sounds the person added: [{ id, title, source, online }], read from the database
    property var soundEntries: []
    // What can be chosen to play
    readonly property var libraryEntries: soundEntries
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
    // What went wrong with the last sound that was added or tried
    property string soundProblem: ""
    // What went wrong with the last internet address
    property string addressProblem: ""
    // Picked files are being opened to see whether they can be played
    readonly property bool checkingFiles: probeLoader.item ? probeLoader.item.busy : false
    // How the last deletion went ("" when there is nothing to say)
    property string resultText: ""
    property bool resultFailed: false
    property bool databaseMissing: false
    readonly property var catalog: catalogLoader.item
    readonly property int currentTab: tabBar.currentIndex

    Component.onCompleted: readCount()

    // Everything on this page back to how it was when the widget was installed
    function resetAll() {
        cfg_focusEnabled = cfg_focusEnabledDefault;
        customLengthsChosen = false;
        cfg_focusCustomLengths = cfg_focusCustomLengthsDefault;
        cfg_focusMinutes = cfg_focusMinutesDefault;
        cfg_shortBreakMinutes = cfg_shortBreakMinutesDefault;
        cfg_longBreakMinutes = cfg_longBreakMinutesDefault;
        cfg_sessionsBeforeLongBreak = cfg_sessionsBeforeLongBreakDefault;
        cfg_autoStartBreaks = cfg_autoStartBreaksDefault;
        cfg_focusFlowRatio = cfg_focusFlowRatioDefault;
        cfg_autoStartFocus = cfg_autoStartFocusDefault;
        cfg_focusPauseOnLock = cfg_focusPauseOnLockDefault;
        cfg_focusDoNotDisturb = cfg_focusDoNotDisturbDefault;
        cfg_focusAkonadiEnabled = cfg_focusAkonadiEnabledDefault;
        cfg_focusAkonadiMinutes = cfg_focusAkonadiMinutesDefault;
        cfg_focusCalendarEnabled = cfg_focusCalendarEnabledDefault;
        cfg_focusCalendarSources = cfg_focusCalendarSourcesDefault;
        cfg_focusCalendarMinutes = cfg_focusCalendarMinutesDefault;
        cfg_focusTasksEnabled = cfg_focusTasksEnabledDefault;
        cfg_focusTasksAutoDone = cfg_focusTasksAutoDoneDefault;
        cfg_focusSoundsEnabled = cfg_focusSoundsEnabledDefault;
        cfg_focusSoundsOnline = cfg_focusSoundsOnlineDefault;
        cfg_focusSoundsWithTimer = cfg_focusSoundsWithTimerDefault;
        cfg_focusSoundsSelected = cfg_focusSoundsSelectedDefault;
        cfg_focusSoundsAll = cfg_focusSoundsAllDefault;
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
            tasks = [];
            taskCount = 0;
            soundCount = 0;
            soundEntries = [];
            return;
        }
        if (!focusDb.item.open(false)) {
            // No tables yet is not a problem; nothing to delete
            databaseMissing = false;
            sessionCount = 0;
            tasks = [];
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
        _readTasks();
    }

    function _readTasks() {
        _tasksRev = focusDb.item.tasksRev();
        tasks = focusDb.item.tasks();
        taskCount = tasks.length;
    }

    // What the widget did with the tasks since the last look
    function syncTasks() {
        if (focusDb.status !== Loader.Ready || !focusDb.item || !focusDb.item.open(false)) {
            return;
        }
        if (focusDb.item.tasksRev() !== _tasksRev) {
            _readTasks();
        }
    }

    // Runs `change(backend)` on the database and tells the widget to read the tasks
    // again; false when it could not be saved
    function _changeTasks(change) {
        var ok = focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(true) && change(focusDb.item);
        taskFailed = !ok;
        if (ok) {
            var cfg = Plasmoid.configuration;
            cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
        }
        readCount();
        return !!ok;
    }

    function addTask(title, due) {
        return _changeTasks(db => db.addTask(title, due || "") > 0);
    }

    function renameTask(id, title) {
        return _changeTasks(db => db.renameTask(id, title));
    }

    function setTaskMinutes(id, minutes) {
        return _changeTasks(db => db.setTaskMinutes(id, minutes));
    }

    function setTaskDue(id, due) {
        return _changeTasks(db => db.setTaskDue(id, due));
    }

    // As in the widget: a task that is done is no longer the chosen one, except while a
    // focus session for it goes on
    function setTaskDone(id, done) {
        _changeTasks(db => {
            if (!db.setTaskDone(id, done)) {
                return false;
            }
            var state = db.readState();
            if (done && db.activeTask() === id && !(state && state.phase === "focus")) {
                db.writeActiveTask(0);
            }
            return true;
        });
    }

    function deleteTask(id) {
        _changeTasks(db => db.deleteTask(id));
    }

    // The scans of KDE PIM as the widget runs them now (the applied settings)
    readonly property bool akonadiApplied: Plasmoid.configuration.focusAkonadiEnabled === true
    readonly property int akonadiAppliedMinutes: Plasmoid.configuration.focusAkonadiMinutes || 0
    readonly property real akonadiLastScan: Number(Plasmoid.configuration.focusAkonadiLastScan) || 0
    readonly property string akonadiLastError: Plasmoid.configuration.focusAkonadiLastError || ""

    // Asks the widget to scan KDE PIM now
    function requestScan() {
        Plasmoid.configuration.focusAkonadiScanRequest = String(Date.now());
    }

    function setTaskHidden(id, hidden) {
        _changeTasks(db => db.setTaskHidden(id, hidden));
    }

    function clearDoneTasks() {
        _changeTasks(db => db.clearDoneTasks());
    }

    Timer {
        interval: 1000
        repeat: true
        running: page.visible && tabBar.currentIndex === 2
        onTriggered: page.syncTasks()
    }

    // The widget is told that the sounds changed, so that it reads them again
    function _soundsChanged() {
        var cfg = Plasmoid.configuration;
        cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
        readCount();
    }

    // The files that the person picked ("file:///..." addresses): each is opened first,
    // those that can be played here are added, the others are named in an error
    function pickSoundFiles(urls) {
        var list = [];
        for (var i = 0; i < urls.length; i++) {
            list.push(String(urls[i]));
        }
        if (probeLoader.status !== Loader.Ready) {
            addSoundFiles(list);
            return;
        }
        soundProblem = "";
        probeLoader.item.check(list, function (good, bad) {
            if (good.length > 0) {
                page.addSoundFiles(good);
            }
            if (bad.length > 0) {
                var names = bad.map(u => "“" + page._fileName(u) + "”").join(", ");
                var text = i18np("This file cannot be played on this computer (the format is not supported) and was not added: %2", "These files cannot be played on this computer (the format is not supported) and were not added: %2", bad.length, names);
                page.soundProblem = page.soundProblem === "" ? text : page.soundProblem + "\n" + text;
            }
        });
    }

    function _fileName(url) {
        var name = String(url).split("/").pop();
        try {
            return decodeURIComponent(name);
        } catch (e) {
            return name;
        }
    }

    // Adds files to the list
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
        addressProblem = "";
        var url = String(address).trim();
        if (!cfg_focusSoundsOnline) {
            addressProblem = i18n("Internet addresses are not allowed: turn them on above first.");
            return false;
        }
        if (focusDb.status !== Loader.Ready || !focusDb.item || !focusDb.item.open(true)) {
            addressProblem = i18n("The list of sounds cannot be stored here (the database module of Qt is missing).");
            return false;
        }
        if (focusDb.item.addSound(String(title).trim(), url, true) <= 0) {
            addressProblem = i18n("This is not an address that can be played (it must start with http:// or https://), or the list is full.");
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
        var ok = focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.deleteAllSounds();
        if (ok) {
            var cfg = Plasmoid.configuration;
            cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
        }
        resultFailed = !ok;
        resultText = ok ? i18n("The list of sounds was emptied.") : i18n("The list of sounds could not be emptied.");
        readCount();
    }

    // Deletes every task (the focus sessions are kept, without a task) and tells the
    // widget to read them again
    function deleteTasks() {
        var ok = focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.deleteAllTasks();
        if (ok) {
            var cfg = Plasmoid.configuration;
            cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
        }
        resultFailed = !ok;
        resultText = ok ? i18n("The tasks were deleted.") : i18n("The tasks could not be deleted.");
        readCount();
    }

    // Deletes every focus session (the timer, if one is running, is kept) and tells the
    // widget to read them again
    function deleteSessions() {
        var ok = focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.deleteSessions();
        if (ok) {
            var cfg = Plasmoid.configuration;
            cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
        }
        resultFailed = !ok;
        resultText = ok ? i18n("The focus sessions were deleted.") : i18n("The focus sessions could not be deleted.");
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

    // Opens picked files to see whether they can be played (needs QtMultimedia)
    Loader {
        id: probeLoader
        visible: false
        source: "../components/core/AudioProbe.qml"
    }

    // The names of the sounds of events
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

    header: PlasmaComponents3.TabBar {
        id: tabBar
        objectName: "focusTabs"

        onCurrentIndexChanged: page.resultText = ""

        PlasmaComponents3.TabButton {
            icon.name: "chronometer"
            text: i18n("Timer")
        }
        PlasmaComponents3.TabButton {
            icon.name: "audio-headphones"
            text: i18n("Music")
        }
        PlasmaComponents3.TabButton {
            icon.name: "view-task"
            text: i18n("Tasks")
        }
        PlasmaComponents3.TabButton {
            icon.name: "security-high"
            text: i18n("Privacy")
        }
    }

    ColumnLayout {
        width: page.availableWidth
        spacing: Kirigami.Units.largeSpacing

        RestartNotice {
            Layout.fillWidth: true
            settingsPage: page
            configuration: Plasmoid.configuration
        }

        Kirigami.InlineMessage {
            visible: !page.cfg_focusEnabled && tabBar.currentIndex > 0 && tabBar.currentIndex < 3
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("The Focus tab and the timer are turned off (see the Timer tab), so these settings are not used.")
        }

        ConfigFocusTimerTab {
            visible: tabBar.currentIndex === 0
            configRoot: page
        }

        ConfigFocusMusicTab {
            visible: tabBar.currentIndex === 1
            enabled: page.cfg_focusEnabled
            configRoot: page
        }

        ConfigFocusTasksTab {
            visible: tabBar.currentIndex === 2
            enabled: page.cfg_focusEnabled
            configRoot: page
        }

        ConfigFocusDataTab {
            visible: tabBar.currentIndex === 3
            configRoot: page
        }
    }
}
