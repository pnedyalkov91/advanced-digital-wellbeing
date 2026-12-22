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
// widget does not record anyway. A finished session stores its times and, only when
// the monitoring of applications is on, the (at most five) applications that had the
// most time in it, taken from what the usage tracker counts (so the applications
// that are excluded in the General settings are not in it either).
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
    readonly property real plannedMs: idle ? Focus.phaseMs(settings, phaseState.next) : phaseState.plannedMs
    // The time to show: what is left, or while waiting the length of what comes next
    readonly property real displayMs: idle ? plannedMs : Focus.remaining(phaseState, nowMs)
    readonly property real remainingMs: idle ? 0 : displayMs
    readonly property string clockText: Focus.clock(displayMs)
    // 0..1, how much of the phase is over
    readonly property real progress: idle || plannedMs <= 0 ? 0 : Math.min(1, Math.max(0, 1 - displayMs / plannedMs))
    // Focus sessions done since the last long break, and how many make a cycle
    readonly property int cycle: phaseState.cycle
    readonly property int cycleLength: settings.longEvery

    readonly property string phaseTitle: {
        if (idle) {
            return Focus.isBreak(phaseState.next) ? i18n("Time for a break") : i18n("Ready to focus");
        }
        return phase === "focus" ? i18n("Focus") : phase === "long" ? i18n("Long break") : i18n("Short break");
    }
    readonly property string phaseIcon: Focus.isBreak(shownPhase) ? "face-smile" : "chronometer"

    // Today's sessions (every session that was started today)
    property int todayCount: 0
    property int todayCompleted: 0
    property int todaySecs: 0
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
        autoFocus: config ? config.autoStartFocus === true : false
    })

    // ── Actions ───────────────────────────────────────────────

    // Starts the next phase, or resumes a paused one
    function start() {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        var next = Focus.start(phaseState, settings, Date.now());
        if (next !== phaseState) {
            _commit(next, null);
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

    // Pauses what runs, starts what waits and resumes what is paused
    function toggle() {
        if (running) {
            pause();
        } else {
            start();
        }
    }

    // Gives up the phase. A focus session that ran for a minute or more is recorded as
    // not completed.
    function stop() {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        var out = Focus.stop(phaseState, Date.now());
        if (out.state !== phaseState) {
            _decorate(out.session);
            _commit(out.state, out.session);
        }
    }

    function skipBreak() {
        if (!moduleEnabled) {
            return;
        }
        _syncFromStore();
        var next = Focus.skipBreak(phaseState);
        if (next !== phaseState) {
            _commit(next, null);
        }
    }

    // { count, completed, secs } of the sessions that were started from day `first` to
    // day `last` (YYYY-MM-DD). Views bind it to historyRevision to follow the changes.
    function statsFor(first, last) {
        return backend !== null ? backend.stats(first, last) : { count: 0, completed: 0, secs: 0 };
    }

    // The `count` applications with the most time in the focus sessions of the period:
    // [{ key, name, secs }]
    function topAppsFor(first, last, count) {
        if (backend === null) {
            return [];
        }
        return Focus.mergeApps(backend.appLists(first, last).map(Focus.parseApps), count);
    }

    // The latest `count` sessions, newest first: [{ started, ended, secs, completed }]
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
        var out = Focus.complete(phaseState, settings, now);
        if (out.event === null) {
            return;
        }
        _decorate(out.session);
        if (!_commit(out.state, out.session)) {
            return;
        }
        if (out.event.stale) {
            return;
        }
        var values = { minutes: out.event.minutes, next: out.event.nextMinutes, count: todayCompleted };
        var waiting = out.state.phase === "idle";
        if (out.event.kind === "focusDone") {
            _notify("focusDone", values, "face-smile", waiting ? "break" : "");
        } else {
            _notify("breakDone", values, "chronometer", waiting ? "focus" : "");
        }
    }

    // Another reminder that a phase is waiting to be started
    function _remind(s, now) {
        var every = (config ? Number(config.focusReminderMinutes) : 5) * 60000;
        if (!Focus.reminderDue(s, now, every)) {
            return;
        }
        var kind = Focus.reminderKind(s);
        if (_commit(Focus.markReminded(s), null)) {
            var values = { minutes: 0, next: Math.round(Focus.phaseMs(settings, s.next) / 60000), count: todayCompleted };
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
        if (config && (config.notificationsEnabled === false || config[flag] === false)) {
            return;
        }
        var message = messages.resolve(config ? config.notificationTexts : "", key);
        var title = Notify.fill(message.title, values);
        var text = Notify.fill(message.text, values);
        if (notifierLoader.status === Loader.Ready && notifierLoader.item) {
            notifierLoader.item.send(title, text, icon, buttons);
        } else {
            plainNote.title = title;
            plainNote.text = text;
            plainNote.iconName = icon;
            plainNote.sendEvent();
        }
    }

    // Makes `next` the timer, and stores `session` (or null) with it, unless another
    // widget changed the timer first. False when this change was not made.
    function _commit(next, session) {
        var now = Date.now();
        if (persistent) {
            if (!backend.commit(phaseState.rev, next, session, now)) {
                if (_takeOver()) {
                    return false;
                }
                // The database does not take it: on in memory, as if there was none
                console.warn("DigitalWellbeing: the focus database refused a change, the timer goes on in memory");
                _failed = true;
            }
        }
        _adopt(next);
        if (session) {
            historyRevision++;
            if (persistent) {
                _refreshToday();
            } else if (session.day === _day) {
                todayCount++;
                todaySecs += session.secs;
                todayCompleted += session.completed ? 1 : 0;
            }
        }
        return true;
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
    }
}
