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
import org.kde.notification
import "../format"
import "../../js/focus.js" as Focus
import "../../js/focusdb.js" as Db
import "../../js/notifications.js" as Notify
import "../../js/usage.js" as Usage

// The Pomodoro timer of the Focus tab: focus sessions and breaks, with notifications
// and reminders, and the history of the sessions.
//
// The rules are in js/focus.js (pure functions, tested outside of Plasma) and the
// storage in FocusBackend.qml; this file is the clock that ties them to the screen:
// it ticks once a second, applies what the pure functions say and tells the person.
//
// Privacy: nothing leaves the computer and nothing is recorded about the person that the
// widget does not record anyway. A break stores its times and its kind. A finished
// session stores its times and, only when the monitoring of applications is on, the
// (at most five) applications that had the most time in it, taken from what the
// usage tracker counts (so the applications that are excluded in the General
// settings are not in it either).
//
// The timer is kept in the database (a state with a revision), so it goes on after the
// shell restarts and two widgets (say, one in each panel) show the same timer: a change
// is only stored when the timer is still the one it was made from, so a phase that ends
// is recorded and announced once. Without the database (the Qt module is missing)
// everything works in memory only.
Item {
    id: engine
    visible: false

    // Injected from main.qml
    property var config: null
    // SettingsKeeper, or null
    property var settingsKeeper: null
    property var tracker: null
    property int retentionMonths: 120
    // Whether the applications are monitored (General settings)
    property bool monitorApps: true

    // ── The timer, for the views ──────────────────────────────

    // The Focus tab, its Dashboard and Reports sections, the panel item and the menu
    // are there while this is true (Focus settings > "Enable the Focus timer")
    readonly property bool moduleEnabled: config ? config.focusEnabled !== false : true

    // The timer (see js/focus.js for its fields)
    property var phaseState: Focus.idleState("focus", 0, 0, 0)
    // The time the views count from; it moves every second while a phase is running
    property real nowMs: Date.now()

    // "idle", "focus", "short" or "long"
    readonly property string phase: phaseState.phase
    readonly property bool idle: phase === "idle"
    readonly property bool running: phaseState.running
    readonly property bool paused: !idle && !running
    readonly property bool pausedByLock: paused && phaseState.pausedBy === "lock"
    // A break is running or paused
    readonly property bool inBreak: Focus.isBreak(phase)
    // Nothing runs and a break is next
    readonly property bool breakWaiting: idle && Focus.isBreak(phaseState.next)
    // A break is there to skip: running, paused or waiting
    readonly property bool canSkipBreak: Focus.hasBreak(phaseState)
    // What a click on Start begins or resumes: "focus", "short" or "long"
    readonly property string shownPhase: idle ? phaseState.next : phase
    // Flowmodoro is chosen (it stays through the breaks); a Flowmodoro session runs or
    // is paused; and the same as `shownPhase`, with "flow" for its focus sessions
    readonly property bool flow: phaseState.flow === true
    readonly property bool flowSession: Focus.isFlow(phaseState)
    readonly property bool flowBreak: Focus.isFlowBreak(phaseState)
    // The tab of the Focus tab: the break of a Flowmodoro session stays with Flowmodoro
    readonly property string shownMode: flowBreak || (flow && shownPhase === "focus") ? "flow" : shownPhase
    // What to color by: that break has the color of a break
    readonly property string colorMode: flowBreak ? "short" : shownMode
    readonly property real plannedMs: idle ? Focus.plannedNext(phaseState, timerSettings) : phaseState.plannedMs
    // The time to show: what is left, or while waiting the length of what comes next; a
    // Flowmodoro session shows the time focused so far
    readonly property real displayMs: flowSession ? Math.floor(Focus.activeMs(phaseState, nowMs) / 1000) * 1000 : idle ? plannedMs : Focus.remaining(phaseState, nowMs)
    readonly property real remainingMs: idle || flowSession ? 0 : displayMs
    // The break a Flowmodoro session has earned so far; it can be taken after a minute
    readonly property int flowBreakMinutes: flowSession ? Focus.flowBreakMinutes(displayMs, settings.flowRatio) : 0
    readonly property bool canFinishFlow: flowSession && displayMs >= Focus.MIN_RECORD_MS
    readonly property string clockText: Focus.clock(displayMs)
    // 0..1, how much of the phase is over; a Flowmodoro session goes round once an hour
    readonly property real progress: flowSession ? (displayMs % 3600000) / 3600000 : idle || plannedMs <= 0 ? 0 : Math.min(1, Math.max(0, 1 - displayMs / plannedMs))
    // The length of what waits to be started, in minutes, and where it comes from: the
    // settings (`defaultMinutes`) or a length chosen in the Focus tab for this phase only
    readonly property int lengthMinutes: Math.round(plannedMs / 60000)
    readonly property int defaultMinutes: Math.round(Focus.phaseMs(timerSettings, shownPhase) / 60000)
    readonly property int maxMinutes: Focus.maxMinutes(shownPhase)
    readonly property bool lengthChosen: idle && phaseState.nextMin > 0 && phaseState.earned !== true
    // Focus sessions done since the last long break, and how many make a cycle
    readonly property int cycle: phaseState.cycle
    readonly property int cycleLength: settings.longEvery

    readonly property string phaseTitle: {
        if (idle) {
            return Focus.isBreak(phaseState.next) ? i18n("Time for a break") : i18n("Ready to focus");
        }
        if (flowSession) {
            return i18n("Flow");
        }
        return phase === "focus" ? i18n("Focus") : flowBreak ? i18n("Flow break") : phase === "long" ? i18n("Long break") : i18n("Short break");
    }
    readonly property string phaseIcon: Focus.isBreak(shownPhase) ? "face-smile" : "chronometer"

    // Today's sessions (every session that was started today)
    property int todayCount: 0
    property int todayCompleted: 0
    property int todaySecs: 0
    // Time of today's breaks
    property int todayBreakSecs: 0
    // Counts every change of the stored sessions, so a view that reads them follows
    property int historyRevision: 0

    // Is there a database: the timer survives a restart and the sessions are kept
    readonly property bool historyAvailable: persistent

    // What the settings hold, every value in its range
    readonly property var settings: Focus.normalizeSettings({
        focusMin: config ? config.focusMinutes : 25,
        shortMin: config ? config.shortBreakMinutes : 5,
        longMin: config ? config.longBreakMinutes : 15,
        longEvery: config ? config.sessionsBeforeLongBreak : 4,
        autoBreak: config ? config.autoStartBreaks === true : false,
        autoFocus: config ? config.autoStartFocus === true : false,
        flowRatio: config ? config.focusFlowRatio : 5
    })

    // The focus length of the chosen task, in minutes; 0 when it has none of its own
    readonly property int taskMinutes: {
        var task = tasksEnabled ? tasks.find(t => t.id === activeTaskId) : undefined;
        if (task === undefined || task.minutes <= 0) {
            return 0;
        }
        // With automatic completion the timer goes by what is left of the task
        return tasksAutoDone && task.left >= doneSlackSecs ? Math.ceil(task.left / 60) : task.minutes;
    }
    // A task with a length of its own is marked done once that much time was focused
    // on it (Focus settings > Tasks)
    readonly property bool tasksAutoDone: tasksEnabled && (config ? config.focusTasksAutoDone !== false : true)
    // Less than this left counts as reached
    readonly property int doneSlackSecs: 30
    // The task that was last marked done that way, { id, title, minutes }, or null
    property var autoDoneTask: null
    // The lengths the timer goes by: those of the settings, except that a chosen task
    // with a focus length of its own sets that one. (`settings` stays what the settings
    // hold: the templates and the person's own lengths are about that.)
    readonly property var timerSettings: taskMinutes > 0 ? Object.assign({}, settings, {
        focusMin: taskMinutes
    }) : settings

    // The template that the settings match, "" for lengths of the person's own
    readonly property string template: Focus.templateOf(settings)

    // Takes the lengths of a template, or with "custom" the person's own ones again.
    // They are written to the settings. A running phase keeps its length.
    function useTemplate(key) {
        if (!moduleEnabled || !config) {
            return;
        }
        var lengths = key === "custom" ? Focus.parseLengths(config.focusCustomLengths) : Focus.templateLengths(key);
        if (lengths === null) {
            return;
        }
        // Own lengths are remembered before a template replaces them
        if (template === "") {
            config.focusCustomLengths = Focus.lengthsText(settings);
        }
        setLengths(lengths);
    }

    // Writes lengths to the settings: any of { focusMin, shortMin, longMin, longEvery }
    function setLengths(lengths) {
        if (!moduleEnabled || !config) {
            return;
        }
        var names = {
            focusMin: "focusMinutes",
            shortMin: "shortBreakMinutes",
            longMin: "longBreakMinutes",
            longEvery: "sessionsBeforeLongBreak"
        };
        for (var name in names) {
            if (lengths[name] !== undefined) {
                config[names[name]] = lengths[name];
            }
        }
        // A length chosen for this one phase is dropped: the new ones are meant
        if (idle && phaseState.nextMin > 0) {
            setLength(0);
        }
    }

    // ── Tasks ─────────────────────────────────────────────────
    // The person's own to-do list (Tasks sub-tab). It lives in the focus database, so it
    // is there only where the database is: `tasksAvailable`.

    readonly property bool tasksEnabled: moduleEnabled && (config ? config.focusTasksEnabled !== false : true)
    readonly property bool tasksAvailable: persistent
    // Every task: [{ id, title, done, created, finished, due, minutes, sessions, secs }], open ones
    // first, by due date
    property var tasks: []
    // Today, "YYYY-MM-DD": what a due date is compared with
    readonly property string todayKey: _day
    // The task that the focus sessions are for now (an id, 0 for none)
    property int activeTaskId: 0
    readonly property var openTasks: tasks.filter(t => !t.done && !t.hidden)
    readonly property var doneTasks: tasks.filter(t => t.done && !t.hidden)
    // Imported tasks that the person has hidden
    readonly property var hiddenTasks: tasks.filter(t => t.hidden)
    // The open task that is chosen, or null
    readonly property var activeTask: {
        var list = openTasks;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === activeTaskId) {
                return list[i];
            }
        }
        return null;
    }
    readonly property int maxTasks: Db.MAX_TASKS
    // Importing to-dos from calendar files is on (Settings > Focus; off by default)
    readonly property bool calendarEnabled: tasksEnabled && persistent && config !== null && config.focusCalendarEnabled === true
    // Showing the tasks of KDE PIM (Akonadi) is on (Settings > Focus; off by default)
    readonly property bool akonadiEnabled: tasksEnabled && persistent && config !== null && config.focusAkonadiEnabled === true
    readonly property bool importEnabled: calendarEnabled || akonadiEnabled

    // Puts the to-dos that were read from calendar files or KDE PIM among the tasks:
    // [{ uid, title, done, due }] -> { added, completed, renamed, redated, skipped, full,
    // gone }, or null. `there` is what a complete scan of KDE PIM saw, or null
    function importTasks(items, there) {
        if (!importEnabled) {
            return null
        }
        var result = backend.importTasks(items, there)
        if (result !== null) {
            _loadLists()
        }
        return result
    }
    readonly property int maxTitle: Db.MAX_TITLE

    // Adds a task, with a due date ("YYYY-MM-DD") or without. "ok", "empty" (nothing typed), "limit" (there are maxTasks) or
    // "unavailable" (no database)
    function addTask(title, due) {
        if (!tasksEnabled || !persistent) {
            return "unavailable";
        }
        _syncFromStore();
        if (Db.cleanTitle(title) === "") {
            return "empty";
        }
        if (tasks.length - hiddenTasks.length >= Db.MAX_TASKS) {
            return "limit";
        }
        var id = backend.addTask(title, due || "");
        _loadLists();
        return id > 0 ? "ok" : "limit";
    }

    function renameTask(id, title) {
        if (tasksEnabled && persistent && backend.renameTask(id, title)) {
            _loadLists();
            return true;
        }
        return false;
    }

    // Sets the due date of a task, "" to remove it
    function setTaskDue(id, due) {
        if (tasksEnabled && persistent && backend.setTaskDue(id, due)) {
            _loadLists();
            return true;
        }
        return false;
    }

    // Says afterwards what the focus session that started at `started` was for (0: no
    // task). An open task given to the latest session is also remembered for the next
    // ones, when none is chosen and no focus session is going on.
    function setSessionTask(started, id) {
        if (tasksEnabled && persistent && backend.setSessionTask(started, id)) {
            var latest = recentSessions(1)[0];
            if (activeTaskId === 0 && phase !== "focus" && latest !== undefined && latest.started === started && openTasks.some(t => t.id === id)) {
                _chooseTask(id);
            }
            _loadLists();
            _completeIfReached(id);
            historyRevision++;
            return true;
        }
        return false;
    }

    // A task that is done is no longer the chosen one, except while a focus session for it
    // goes on: that session still counts for it, and the choice ends with the session
    function setTaskDone(id, done) {
        if (!tasksEnabled || !persistent) {
            return;
        }
        backend.setTaskDone(id, done);
        if (autoDoneTask !== null && autoDoneTask.id === id) {
            autoDoneTask = null;
        }
        if (done && id === activeTaskId && phase !== "focus") {
            backend.writeActiveTask(0);
        }
        _loadLists();
    }

    // Hides an imported task or shows it again; where it came from is not touched
    function setTaskHidden(id, hidden) {
        if (tasksEnabled && persistent && backend.setTaskHidden(id, hidden)) {
            _loadLists();
        }
    }

    // Deletes a task of the person's own (an imported one is only hidden); the sessions
    // that were for it stay, without it
    function deleteTask(id) {
        if (tasksEnabled && persistent) {
            backend.deleteTask(id);
            _loadLists();
            historyRevision++;
        }
    }

    function clearDoneTasks() {
        if (tasksEnabled && persistent) {
            backend.clearDoneTasks();
            _loadLists();
            historyRevision++;
        }
    }

    // Chooses the task that the focus sessions are for; 0 for none
    function selectTask(id) {
        if (!tasksEnabled || !persistent) {
            return;
        }
        var ok = id === 0 || openTasks.some(t => t.id === id);
        if (ok) {
            _chooseTask(id);
        }
    }

    // Stores the chosen task. A length chosen by hand for what waits was for the task
    // before: it is dropped when that one or this one has a length of its own.
    function _chooseTask(id) {
        var before = activeTaskId;
        var own = taskMinutes > 0;
        if (!backend.writeActiveTask(id)) {
            return;
        }
        _loadLists();
        if (id !== before && (own || taskMinutes > 0)) {
            _dropChosenLength();
        }
    }

    function _dropChosenLength() {
        if (idle && phaseState.next === "focus" && lengthChosen) {
            setLength(0);
        }
    }

    // The focus length of a task, in minutes (0: that of the settings). A running phase
    // keeps its length.
    function setTaskMinutes(id, minutes) {
        if (!tasksEnabled || !persistent || !backend.setTaskMinutes(id, minutes)) {
            return false;
        }
        _loadLists();
        if (id === activeTaskId) {
            _dropChosenLength();
        }
        _completeIfReached(id);
        return true;
    }

    // ── Sounds ────────────────────────────────────────────────
    // The playlist of the Sounds sub-tab, in the focus database like the tasks. The
    // playing itself is FocusSounds.qml.

    readonly property bool soundsEnabled: moduleEnabled && (config ? config.focusSoundsEnabled !== false : true)
    // Internet addresses can be added and played only when this is turned on (off by default)
    readonly property bool soundsOnline: soundsEnabled && (config ? config.focusSoundsOnline === true : false)
    readonly property bool soundsAvailable: persistent
    // [{ id, title, source, online, added }]
    property var sounds: []
    readonly property int maxSounds: Db.MAX_SOUNDS

    // A change of the focus timer that this widget made (not one that it took over from
    // another widget): `phase` is what runs now ("idle", "focus", "short", "long") and
    // `running` whether it is counting (not paused). The sound follows it.
    signal timerChanged(string phase, bool running)
    // A phase ended by itself, and this widget is the one that records it: "focus" (a
    // session) or "break". It is what the alarm sound follows.
    signal phaseEnded(string kind, string started)
    // The person started a new focus session ("focus") or break ("break")
    signal phaseStarted(string kind)

    // Adds a sound: a file:// address, or with `online` an internet address. "ok",
    // "invalid", "blocked" (internet addresses are not allowed), "limit" or "unavailable"
    function addSound(title, source, online) {
        if (!soundsEnabled || !persistent) {
            return "unavailable";
        }
        if (online && !soundsOnline) {
            return "blocked";
        }
        _syncFromStore();
        if (Db.cleanSource(source, online) === "") {
            return "invalid";
        }
        if (sounds.length >= Db.MAX_SOUNDS) {
            return "limit";
        }
        var id = backend.addSound(title, source, online);
        _loadLists();
        return id > 0 ? "ok" : "limit";
    }

    function renameSound(id, title) {
        if (soundsEnabled && persistent && backend.renameSound(id, title)) {
            _loadLists();
            return true;
        }
        return false;
    }

    function deleteSound(id) {
        if (soundsEnabled && persistent) {
            backend.deleteSound(id);
            _loadLists();
        }
    }

    // ── Actions ───────────────────────────────────────────────

    // Starts the next phase, or resumes a paused one
    function start() {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        // A new phase, not a paused one that goes on
        var fresh = phaseState.phase === "idle";
        autoDoneTask = null;
        var next = Focus.start(phaseState, timerSettings, Date.now());
        if (next !== phaseState && _commit(next, null) && fresh) {
            var kind = next.phase === "focus" ? "focus" : "break";
            phaseStarted(kind);
            _notifyStarted(next);
        }
    }

    function pause() {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        var next = Focus.pause(phaseState, Date.now(), "user");
        if (next !== phaseState) {
            _commit(next, null);
        }
    }

    // The tabs of the Focus tab: what Start begins ("focus", "short" or "long"). Only
    // while nothing runs.
    function selectPhase(name) {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        var next = Focus.setNext(phaseState, name);
        if (next !== phaseState) {
            _commit(next, null);
        }
    }

    // The length of what waits, chosen in the Focus tab. It is for that one phase; the
    // lengths in the settings are not changed. 0 goes back to the settings' length.
    function setLength(minutes) {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        var next = Focus.setNextMinutes(phaseState, timerSettings, minutes > 0 ? minutes : defaultMinutes);
        if (next !== phaseState) {
            _commit(next, null);
        }
    }

    // Pauses what runs, starts what waits and resumes what is paused
    function toggle() {
        if (running) {
            pause();
        } else {
            start();
        }
    }

    // Gives up the phase. A focus session that ran for a minute or more is recorded (see
    // focus.js stop).
    function stop() {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        var now = Date.now();
        var rest = Focus.breakRecord(phaseState, now);
        var out = Focus.stop(phaseState, now);
        if (out.state !== phaseState) {
            _decorate(out.session);
            _commit(out.state, out.session, rest);
        }
    }

    // "Take a break": ends the Flowmodoro session; the break is a part of its length
    function finishFlow() {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        var out = Focus.finishFlow(phaseState, settings, Date.now());
        if (out.state === phaseState) {
            return;
        }
        _decorate(out.session);
        if (_commit(out.state, out.session)) {
            phaseStarted("break");
            _notifyStarted(out.state);
        }
    }

    // Writes how much focus earns a minute of Flowmodoro break to the settings
    function setFlowRatio(ratio) {
        if (moduleEnabled && config) {
            config.focusFlowRatio = Math.max(2, Math.min(10, ratio));
        }
    }

    function skipBreak() {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        // What was rested until now counts; a break that only waited has nothing
        var rest = Focus.breakRecord(phaseState, Date.now());
        var next = Focus.skipBreak(phaseState);
        if (next !== phaseState) {
            _commit(next, null, rest);
        }
    }

    // { count, completed, secs } of the sessions that were started from day `first` to
    // day `last` (YYYY-MM-DD). Views bind it to historyRevision to follow the changes.
    function statsFor(first, last) {
        return backend !== null ? backend.stats(first, last) : { count: 0, completed: 0, secs: 0 };
    }

    // The sessions of the period for the statistics (see Focus.breakdown)
    function sessionsFor(first, last) {
        return backend !== null ? backend.sessions(first, last) : [];
    }

    // The breaks of the period, the same way
    function breaksFor(first, last) {
        return backend !== null ? backend.breaks(first, last) : [];
    }

    // Seconds of break in the period
    function breakSecsFor(first, last) {
        return breaksFor(first, last).reduce((sum, b) => sum + b.secs, 0);
    }

    // The `count` applications with the most time in the focus sessions of the period:
    // [{ key, name, secs }]
    function topAppsFor(first, last, count) {
        if (backend === null) {
            return [];
        }
        return Focus.mergeApps(backend.appLists(first, last).map(Focus.parseApps), count);
    }

    // The latest `count` sessions, newest first: [{ started, ended, secs, completed, task,
    // taskId }]
    function recentSessions(count) {
        return backend !== null ? backend.recent(count) : [];
    }

    // Remembers when the timer last ran, for the next start of the shell (see _init)
    function saveNow() {
        if (_ready && persistent) {
            backend.writeTick(Date.now());
            _saveApps();
        }
    }

    // ── Inside ────────────────────────────────────────────────

    // The database (a FocusBackend), or null; it is loaded on demand, so where
    // QtQuick.LocalStorage is missing the Loader fails and the timer works without it
    property var backend: null
    // A write the database refused: the timer goes on in memory only
    property bool _failed: false
    readonly property bool persistent: backend !== null && !_failed
    property bool _ready: false
    property real _lastTick: 0
    property int _ticks: 0
    property string _day: ""
    // The applications of the running focus session (see Focus.addApps), and the
    // session they belong to (its start)
    property var _apps: ({})
    property real _appsId: 0

    NotificationTexts {
        id: messages
    }

    Loader {
        id: backendLoader
        asynchronous: false
    }

    // Notifications with buttons; where they do not load, plain ones are sent
    Loader {
        id: notifierLoader
        asynchronous: false
        source: "FocusNotifier.qml"
    }

    Connections {
        target: notifierLoader.item
        ignoreUnknownSignals: true

        // A click on a button of a notification that is older than the timer's state does
        // nothing: it only counts while what it offered is still what waits
        function onStartRequested() {
            if (engine.phase === "idle") {
                engine.start();
            }
        }

        function onSkipRequested() {
            engine.skipBreak();
        }
    }

    Notification {
        id: plainNote
        componentName: "plasma_workspace"
        eventId: "notification"
        iconName: "chronometer"
    }

    Timer {
        interval: 1000
        repeat: true
        running: engine.moduleEnabled && engine._ready
        onTriggered: engine._tick()
    }

    // The screen lock pauses a focus session (not a break) and unlocking goes on
    Connections {
        target: engine.tracker
        ignoreUnknownSignals: true

        function onLockedChanged() {
            engine._lockChanged();
        }
    }

    // The settings dialog deleted the sessions
    Connections {
        target: engine.config
        ignoreUnknownSignals: true

        function onFocusHistoryRevisionChanged() {
            if (engine._ready) {
                engine._refreshToday();
                engine._loadLists();
                engine.historyRevision++;
            }
        }
    }

    // The settings make the engine start or stop while it runs. Not before it is complete:
    // while it is made the injected configuration arrives and the switch "changes"
    // before the database Loader exists.
    property bool _started: false

    onModuleEnabledChanged: {
        if (!_started) {
            return;
        }
        if (moduleEnabled) {
            _init();
        } else {
            _ready = false;
        }
    }

    Component.onCompleted: {
        // Saved settings first (see SettingsKeeper.qml): they set the lengths and how
        // long sessions are kept
        if (settingsKeeper) {
            settingsKeeper.restore();
        }
        _started = true;
        if (moduleEnabled) {
            _init();
        }
    }

    // Opens the database and takes the timer from it: what ran while the shell did not
    // is dealt with (a focus session waits for it, or after a long time is given up).
    function _init() {
        var now = Date.now();
        _lastTick = now;
        _ticks = 0;
        _day = Usage.dateKey(now);
        _failed = false;
        _openBackend();
        if (backend !== null) {
            // The timer first, then the time it last ran: another widget that starts at
            // the same time stores its change together with that time, so this order
            // never takes a gap that was already dealt with for a new one.
            var stored = backend.readState();
            _adopt(Focus.normalizeState(stored));
            var saved = backend.readApps();
            if (saved !== null && saved.id === phaseState.startedAt && phaseState.phase === "focus") {
                _apps = Focus.appsFromList(saved.apps);
            }
            var lastRun = backend.readTick();
            if (lastRun > 0) {
                _handleGap(lastRun, now);
            }
            _prune();
            _refreshToday();
            _loadLists();
            historyRevision++;
        } else {
            _adopt(Focus.idleState("focus", 0, 0, 0));
        }
        if (phaseState.running && Focus.isDue(phaseState, now)) {
            _finish(now);
        }
        _ready = true;
    }

    function _openBackend() {
        if (backendLoader.status !== Loader.Ready) {
            backendLoader.source = "FocusBackend.qml";
        }
        if (backendLoader.status === Loader.Ready && backendLoader.item && backendLoader.item.open(true)) {
            backend = backendLoader.item;
        } else {
            console.warn("DigitalWellbeing: the focus database is not available, the timer keeps no history");
            backend = null;
        }
    }

    // One second of the clock
    function _tick() {
        var now = Date.now();
        var previous = _lastTick;
        var gap = previous > 0 ? now - previous : 1000;
        _lastTick = now;
        _ticks++;

        var day = Usage.dateKey(now);
        if (day !== _day) {
            _day = day;
            _prune();
            _refreshToday();
        }

        // The computer slept or the shell stalled
        if (gap > Focus.MAX_GAP_MS) {
            _handleGap(previous, now);
        }
        if (_ticks % 3 === 0) {
            _syncFromStore();
        }

        var s = phaseState;
        if (s.running) {
            nowMs = now;
            if (Focus.isDue(s, now)) {
                _finish(now);
                return;
            }
            // The applications used while focusing, as the tracker counts them
            if (s.phase === "focus" && gap <= Focus.MAX_GAP_MS && monitorApps && tracker && !tracker.locked && tracker.countedApps) {
                Focus.addApps(_apps, tracker.countedApps, gap / 1000);
            }
            if (_ticks % 15 === 0 && persistent) {
                backend.writeTick(now);
                _saveApps();
            }
        } else if (s.phase === "idle") {
            _remind(s, now);
        }
    }

    // A focus session was running while the shell was not (the computer was off or
    // asleep, the shell was busy): it waits for the person, or, after more than an hour,
    // is given up at the time it last ran. A break goes on by the clock, as sleeping
    // through a break is resting. True when the timer changed.
    function _handleGap(lastRun, now) {
        var s = phaseState;
        var gap = now - lastRun;
        if (!s.running || s.phase !== "focus" || !(gap > Focus.MAX_GAP_MS)) {
            return false;
        }
        if (gap > Focus.ABANDON_MS) {
            var out = Focus.stop(s, Math.max(lastRun, s.runSince));
            _decorate(out.session);
            return _commit(out.state, out.session);
        }
        return _commit(Focus.absorbGap(s, gap), null);
    }

    // The running phase reached its end: the session is recorded, the person told and,
    // when the settings say so, the next phase begins. Only the widget whose change is
    // stored tells the person, so two widgets send one notification.
    function _finish(now) {
        var out = Focus.complete(phaseState, timerSettings, now);
        if (out.event === null) {
            return;
        }
        var rest = Focus.breakRecord(phaseState, now);
        _decorate(out.session);
        if (!_commit(out.state, out.session, rest)) {
            return;
        }
        if (out.event.stale) {
            return;
        }
        var values = { minutes: out.event.minutes, next: out.event.nextMinutes, count: todayCompleted };
        var waiting = out.state.phase === "idle";
        var started = waiting ? "" : out.state.phase === "focus" ? "focus" : "break";
        phaseEnded(out.event.kind === "focusDone" ? "focus" : "break", started);
        var told;
        if (out.event.kind === "focusDone") {
            told = _notify("focusDone", values, "face-smile", waiting ? "break" : "");
        } else {
            told = _notify("breakDone", values, "chronometer", waiting ? "focus" : "");
        }
        // One message: that of the end, else that of what began by itself
        if (!told && !waiting) {
            _notifyStarted(out.state);
        }
    }

    function _notifyStarted(s) {
        var focus = s.phase === "focus";
        var following = focus ? (s.cycle + 1 >= settings.longEvery ? "long" : "short") : "focus";
        var values = { minutes: Math.round(s.plannedMs / 60000), next: Math.round(Focus.phaseMs(timerSettings, following) / 60000), count: todayCompleted };
        _notify(focus ? "focusStart" : "breakStart", values, focus ? "chronometer" : "face-smile", "");
    }

    // Another reminder that a phase is waiting to be started
    function _remind(s, now) {
        var every = (config ? Number(config.focusReminderMinutes) : 5) * 60000;
        if (!Focus.reminderDue(s, now, every)) {
            return;
        }
        var kind = Focus.reminderKind(s);
        if (_commit(Focus.markReminded(s), null)) {
            var values = { minutes: 0, next: Math.round(Focus.plannedNext(s, timerSettings) / 60000), count: todayCompleted };
            _notify(kind, values, kind === "breakWaiting" ? "face-smile" : "chronometer", kind === "breakWaiting" ? "break" : "focus");
        }
    }

    function _lockChanged() {
        if (!_ready || !moduleEnabled || !tracker || !config || config.focusPauseOnLock === false) {
            return;
        }
        _syncFromStore();
        var s = phaseState;
        if (tracker.locked) {
            if (s.running && s.phase === "focus") {
                _commit(Focus.pause(s, Date.now(), "lock"), null);
            }
        } else if (!s.running && s.pausedBy === "lock") {
            _commit(Focus.resume(s, Date.now()), null);
        }
    }

    // Shows a notification, unless the notifications or this kind of message are turned
    // off in the settings (Notifications). The title and the text are the person's own
    // or the default, with the values put in. `buttons`: "break", "focus" or "".
    function _notify(key, values, icon, buttons) {
        var flag = messages.kinds.find(k => k.key === key).flag;
        // The "starts" messages are off unless turned on; the others on unless turned off
        var optIn = key === "focusStart" || key === "breakStart";
        if (config && (config.notificationsEnabled === false || (optIn ? config[flag] !== true : config[flag] === false))) {
            return false;
        }
        var message = messages.resolve(config ? config.notificationTexts : "", key);
        var title = Notify.fill(message.title, values);
        var text = Notify.fill(message.text, values);
        // A Flowmodoro session has no set length: a message that names one says this
        if (flow && key === "focusStart" && message.text.indexOf("{minutes}") >= 0) {
            text = i18n("The time counts up. Take a break when you need one.");
        } else if (flow && (key === "breakDone" || key === "focusWaiting") && message.text.indexOf("{next}") >= 0) {
            text = i18n("Your break is over. Start focusing again when you are ready.");
        }
        if (notifierLoader.status === Loader.Ready && notifierLoader.item) {
            notifierLoader.item.send(title, text, icon, buttons);
        } else {
            plainNote.title = title;
            plainNote.text = text;
            plainNote.iconName = icon;
            plainNote.sendEvent();
        }
        return true;
    }

    // Makes `next` the timer, and stores `session` (or null) and the break `rest` (or
    // none) with it, unless another widget changed the timer first. False when this
    // change was not made.
    function _commit(next, session, rest) {
        var now = Date.now();
        if (rest) {
            rest.day = Usage.dateKey(rest.started);
        }
        if (persistent) {
            if (!backend.commit(phaseState.rev, next, session, now, rest || null)) {
                if (_takeOver()) {
                    return false;
                }
                // The database does not take it: on in memory, as if there was none
                console.warn("DigitalWellbeing: the focus database refused a change, the timer goes on in memory");
                _failed = true;
            }
        }
        _adopt(next);
        timerChanged(next.phase, next.running === true);
        if (session) {
            historyRevision++;
            if (persistent) {
                _refreshToday();
                _afterSession(session);
            } else if (session.day === _day) {
                todayCount++;
                todaySecs += session.secs;
                todayCompleted += session.completed ? 1 : 0;
            }
        }
        if (rest) {
            historyRevision++;
            if (persistent) {
                _refreshToday();
            }
        }
        return true;
    }

    // A session was stored: its task has more sessions now, and a task that was finished
    // during the session is no longer the chosen one
    function _afterSession(session) {
        if (!tasksEnabled) {
            return;
        }
        _loadLists();
        _completeIfReached(session.task);
        var chosen = tasks.find(t => t.id === activeTaskId);
        if (chosen !== undefined && chosen.done) {
            backend.writeActiveTask(0);
            _loadLists();
        }
    }

    // The stored timer is not the one a change was made from: another widget changed it.
    // Takes its timer. False when the stored one is this one (the write failed).
    function _takeOver() {
        var raw = backend.readState();
        if (raw === null) {
            return false;
        }
        var stored = Focus.normalizeState(raw);
        if (stored.rev === phaseState.rev) {
            return false;
        }
        _adopt(stored);
        _refreshToday();
        historyRevision++;
        return true;
    }

    // What another widget did since the last look
    function _syncFromStore() {
        if (!persistent) {
            return;
        }
        // The tasks, or the chosen task, were changed by another widget or in the settings.
        // (Looked at first: there is no stored timer before the first one is started.)
        if (backend.tasksRev() !== _tasksRev) {
            _loadLists();
            // the latest sessions show their tasks
            historyRevision++;
        }
        var raw = backend.readState();
        if (raw === null) {
            return;
        }
        var stored = Focus.normalizeState(raw);
        if (stored.rev !== phaseState.rev) {
            _adopt(stored);
            _refreshToday();
            historyRevision++;
        }
    }

    property int _tasksRev: 0

    // Reads the tasks and the chosen task. Not before the sessions are known: a finished
    // session changes the counts of its task.
    // Marks the task done when its own length has been focused
    function _completeIfReached(id) {
        if (!tasksAutoDone || !persistent) {
            return;
        }
        var task = tasks.find(t => t.id === id);
        if (task === undefined || task.done || task.minutes <= 0 || task.left >= doneSlackSecs) {
            return;
        }
        if (!backend.setTaskDone(id, true)) {
            return;
        }
        // While a focus session runs on it, it stays chosen until that one ends
        if (id === activeTaskId && phase !== "focus") {
            backend.writeActiveTask(0);
            _dropChosenLength();
        }
        _loadLists();
        autoDoneTask = {
            id: id,
            title: task.title,
            minutes: task.minutes
        };
    }

    function _loadLists() {
        if (backend === null) {
            tasks = [];
            sounds = [];
            activeTaskId = 0;
            return;
        }
        _tasksRev = backend.tasksRev();
        sounds = backend.sounds();
        tasks = backend.tasks();
        var chosen = backend.activeTask();
        activeTaskId = tasks.some(t => t.id === chosen) ? chosen : 0;
    }

    // Takes `next` as the timer. The applications belong to one focus session: a
    // different one starts with none.
    function _adopt(next) {
        phaseState = next;
        nowMs = Date.now();
        if (next.phase === "focus") {
            if (next.startedAt !== _appsId) {
                _apps = {};
                _appsId = next.startedAt;
            }
        } else {
            _apps = {};
            _appsId = 0;
        }
    }

    // The day and the applications of a session about to be stored (no-op for null)
    function _decorate(session) {
        if (!session) {
            return;
        }
        session.day = Usage.dateKey(session.started);
        session.apps = monitorApps ? Focus.topApps(_apps, 5) : [];
        session.task = tasksEnabled && persistent ? activeTaskId : 0;
    }

    function _saveApps() {
        if (phaseState.phase === "focus" && _appsId > 0) {
            backend.writeApps({ id: _appsId, apps: Focus.topApps(_apps, 20) });
        }
    }

    function _refreshToday() {
        if (backend === null) {
            return;
        }
        var stats = backend.stats(_day, _day);
        todayCount = stats.count;
        todayCompleted = stats.completed;
        todaySecs = stats.secs;
        todayBreakSecs = breakSecsFor(_day, _day);
    }

    // Deletes the sessions older than the retention of the history (General settings)
    function _prune() {
        if (backend === null || retentionMonths <= 0) {
            return;
        }
        var cutoff = Usage.shiftMonthKey(Usage.monthKey(_day), -retentionMonths) + "-01";
        if (backend.pruneBefore(cutoff)) {
            historyRevision++;
        }
        // The done tasks that are older than the history go with it
        var parts = cutoff.split("-");
        backend.pruneTasksBefore(new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2])).getTime());
    }
}
