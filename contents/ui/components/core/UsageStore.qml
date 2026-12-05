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
import "../../js/usage.js" as Usage

// In-memory usage store with throttled persistence.
//
// Dependencies are injected from main.qml (config = Plasmoid.configuration) so
// this file has no direct dependency on the Plasmoid attached type. To move
// storage elsewhere (own JSON file, SQLite, a daemon), replace load() and
// flush(); the rest of the widget only uses `records`, `months`, `categories`,
// `todaySecs`, `todayKey` and `revision`.
//
// Days older than Usage.DAILY_KEEP are folded into per-month records, which are
// kept for `retentionMonths` months (0 = for ever). The days themselves are saved in two parts:
// the last Usage.RECENT_DAYS in `usageData` (rewritten every few seconds) and the
// older ones in `usageArchive` (rewritten only when they change).
Item {
    id: store
    visible: false

    // Injected
    property var config: null
    // 0 keeps the monthly records for ever
    property int retentionMonths: 120

    // Day-keyed usage, see usage.js for the shape. Mutated in place.
    property var records: ({})
    // Month-keyed ("YYYY-MM") usage of days that were folded out of `records`.
    property var months: ({})
    // appKey -> category id (see Usage.CATEGORY_IDS), filled in by CategoryResolver.
    property var categories: ({})
    // Daily limits (see Usage.parseTimers) and which notifications were already
    // sent for them today: { timerId: { day, warned, reached } }.
    // Minutes before a timer ends to warn about it; 0 = no warning.
    property int timerWarnMinutes: 5
    property var timers: []
    property var timerState: ({})
    // Daily screen time goal in seconds (0 = none) and which of its
    // notifications were already sent today: { day, warned, reached }.
    // The goal only counts time after it was set: goalBaseSecs of goalBaseDay
    // were already used then.
    property real goalSecs: 0
    // When the goal is active (see Usage.normalizeSchedule), null = always
    property var goalSchedule: null
    property real goalBaseSecs: 0
    property string goalBaseDay: ""
    property var goalState: ({})
    // When the tracker last ticked (ms since epoch). The gap to the next start
    // is counted as screen off.
    property real lastSeen: 0
    property string todayKey: ""
    property real todaySecs: 0

    // Bumped (throttled) whenever the records changed, so views know to refresh.
    property int revision: 0

    // The icons of the applications (AppIconCatalog), read when a list asks for them
    readonly property alias appIcons: appIconCatalog
    AppIconCatalog {
        id: appIconCatalog
    }

    // True while this store is writing timers or the goal to the config. Each
    // key it writes emits a change signal at once, and the config then holds a
    // half-written state (the new goal secs with the old schedule, say); the
    // adopt functions must not read that back over what was just saved.
    property bool _persisting: false

    // Set while a window of its own (the file chooser of the timer editor) is open,
    // so main.qml keeps the popup from closing when it loses the focus.
    property bool popupPinned: false

    property bool _dirty: false
    // Days older than Usage.RECENT_DAYS are written to their own config entry, only
    // when they changed: the first day not in the archive when it was last written,
    // and whether it changed since (a day moved in, or the time off was filed on one)
    property string _archiveCutoff: ""
    property bool _archiveDirty: false
    property bool _monthsDirty: false
    property bool _categoriesDirty: false
    property bool _displayDirty: false

    // Emitted while an app without a known category is being used.
    signal appSeen(string appKey)
    // Emitted once the stored records have been read.
    signal loaded()

    // Folds old days into months and drops expired months. Marks what changed.
    function _maintain(key) {
        if (Usage.foldOldDays(records, months, Usage.DAILY_KEEP, key)) {
            _dirty = true
            _archiveDirty = true
            _monthsDirty = true
        }
        if (Usage.pruneHours(records, Usage.HOURLY_KEEP, key)) {
            _dirty = true
            _archiveDirty = true
        }
        if (retentionMonths > 0 && Usage.pruneMonths(months, retentionMonths, key)) {
            _monthsDirty = true
        }
    }

    function load() {
        // Recent days and the archive are one set of records in memory; they are
        // told apart again when written (see flush)
        records = Object.assign({}, Usage.parseStored(config ? config.usageArchive : "{}"), Usage.parseStored(config ? config.usageData : "{}"))
        months = Usage.parseStored(config ? config.usageMonths : "{}")
        categories = Usage.parseStored(config ? config.appCategories : "{}")
        timers = Usage.parseTimers(config ? config.timers : "[]")
        timerState = Usage.parseStored(config ? config.timerState : "{}")
        goalSecs = Usage.parseGoal(config ? config.screenGoalSecs : 0)
        goalSchedule = Usage.normalizeSchedule(config ? config.screenGoalSchedule : "")
        goalBaseSecs = config ? Math.max(0, Number(config.screenGoalBaseSecs) || 0) : 0
        goalBaseDay = config ? String(config.screenGoalBaseDay || "") : ""
        goalState = Usage.parseStored(config ? config.screenGoalState : "{}")
        var now = Date.now()
        todayKey = Usage.dateKey(now)
        lastSeen = config ? config.lastSeen : 0
        if (lastSeen > 0 && now - lastSeen > 5000) {
            Usage.addOffTime(records, lastSeen, now)
            _dirty = true
            _archiveDirty = true
        }
        lastSeen = now
        _maintain(todayKey)
        todaySecs = Usage.totalFor(records, todayKey)
        revision++
        _publishKnownApps()
        loaded()
    }

    // The settings dialog imported history (see transfer.js): it wrote the merged
    // records to the config and asked for this. They replace what is in memory; the
    // dialog saved ours first (see the flush request below) and merged into that, so
    // nothing recorded is lost.
    function reloadHistory() {
        if (!config) {
            return
        }
        records = Object.assign({}, Usage.parseStored(config.usageArchive), Usage.parseStored(config.usageData))
        months = Usage.parseStored(config.usageMonths)
        categories = Usage.parseStored(config.appCategories)
        _maintain(todayKey)
        todaySecs = Usage.totalFor(records, todayKey)
        // Written back whole, so the config holds the maintained state (old days
        // folded, expired months dropped)
        _dirty = true
        _archiveDirty = true
        _monthsDirty = true
        _categoriesDirty = true
        revision++
        flush()
    }

    // Called every tick by the tracker; handles day rollover.
    function setToday(key) {
        if (key === todayKey) {
            return
        }
        todayKey = key
        _maintain(key)
        todaySecs = Usage.totalFor(records, key)
        _dirty = true
        revision++
    }

    // Records categories found for apps ({ appKey: categoryId }).
    function setCategories(found) {
        var changed = false
        var merged = Object.assign({}, categories)
        for (var key in found) {
            if (merged[key] !== found[key]) {
                merged[key] = found[key]
                changed = true
            }
        }
        if (changed) {
            categories = merged
            _categoriesDirty = true
            revision++
        }
    }

    // Adds a timer, or replaces the one for the same target or id. It starts
    // counting from now (what its target has used today is not held against it)
    // and its notifications start over. Written to the config at once: timers are
    // rare edits and must survive a crash.
    function saveTimer(timer) {
        var day = Usage.has(records, todayKey) ? records[todayKey] : null
        timer = Usage.freshTimer(timer, day, categories, todayKey)
        var state = Object.assign({}, timerState)
        delete state[timer.id]
        timerState = state
        timers = Usage.withTimer(timers, timer)
        _persistTimers()
    }

    // Starts a timer's count over from now, keeping its limit, target and schedule.
    // What was recorded stays in the history; only the timer stops counting it,
    // and its notifications may be sent again.
    function resetTimer(id) {
        for (var i = 0; i < timers.length; i++) {
            if (timers[i].id === id) {
                saveTimer(timers[i])
                return
            }
        }
    }

    function removeTimer(id) {
        timers = Usage.withoutTimer(timers, id)
        var state = Object.assign({}, timerState)
        delete state[id]
        timerState = state
        _persistTimers()
    }

    function setTimerState(state) {
        timerState = state
        _persistTimers()
    }

    function _persistTimers() {
        if (!config) {
            return
        }
        _persisting = true
        try {
            config.timers = JSON.stringify(timers)
            config.timerState = JSON.stringify(timerState)
        } catch (e) {
            console.warn("DigitalWellbeing: could not persist timers:", e)
        }
        _persisting = false
    }

    // Sets the daily screen time goal. It starts counting from now (today's
    // screen time so far is not held against it) and its notifications start
    // over. Written at once, like the timers.
    function setGoal(secs, schedule) {
        // Baseline, schedule and state first, so the engine reacting to the new
        // limit sees a clean slate
        var sched = Usage.normalizeSchedule(schedule)
        goalBaseSecs = Usage.goalUsed(records, todayKey, 0, "", sched)
        goalBaseDay = todayKey
        goalState = ({})
        goalSchedule = sched
        goalSecs = Usage.parseGoal(secs)
        _persistGoal()
    }

    function clearGoal() {
        setGoal(0)
    }

    // Starts the goal's count over from now, keeping its amount or schedule.
    function resetGoal() {
        if (goalSecs > 0) {
            setGoal(goalSecs, goalSchedule)
        }
    }

    function setGoalState(state) {
        goalState = state
        _persistGoal()
    }

    function _persistGoal() {
        if (!config) {
            return
        }
        _persisting = true
        try {
            config.screenGoalSecs = goalSecs
            config.screenGoalSchedule = goalSchedule ? JSON.stringify(goalSchedule) : ""
            config.screenGoalBaseSecs = goalBaseSecs
            config.screenGoalBaseDay = goalBaseDay
            config.screenGoalState = JSON.stringify(goalState)
        } catch (e) {
            console.warn("DigitalWellbeing: could not persist the screen goal:", e)
        }
        _persisting = false
    }

    // Applications seen so far, for choosing a timer target: [{ key, name }].
    function appChoices() {
        return Usage.knownApps(records, months)
    }

    // The settings dialog edits the same timers and goal through the config.
    // These adopt what it wrote. A timer that is new or changed starts counting
    // from now; one that is unchanged keeps its baseline and notification state
    // (the dialog does not know about them and may hold an older copy).
    function _adoptTimers() {
        if (!config || _persisting) {
            return
        }
        var incoming = Usage.parseTimers(config.timers)
        // Compare as parsed lists, so formatting differences do not count
        if (JSON.stringify(incoming) === JSON.stringify(Usage.parseTimers(JSON.stringify(timers)))) {
            return
        }
        var day = Usage.has(records, todayKey) ? records[todayKey] : null
        var state = Object.assign({}, timerState)
        var merged = []
        for (var i = 0; i < incoming.length; i++) {
            var old = null
            for (var j = 0; j < timers.length; j++) {
                if (timers[j].id === incoming[i].id) {
                    old = timers[j]
                    break
                }
            }
            if (old !== null && Usage.sameTimerDefinition(old, incoming[i])) {
                merged.push(old)
            } else {
                merged.push(Usage.freshTimer(incoming[i], day, categories, todayKey))
                delete state[incoming[i].id]
            }
        }
        var live = {}
        for (var k = 0; k < merged.length; k++) {
            live[merged[k].id] = true
        }
        for (var id in state) {
            if (!live[id]) {
                delete state[id]
            }
        }
        timerState = state
        timers = merged
        _persistTimers()
    }

    function _adoptGoal() {
        if (!config || _persisting) {
            return
        }
        var secs = Usage.parseGoal(config.screenGoalSecs)
        var sched = Usage.normalizeSchedule(config.screenGoalSchedule)
        if (secs === goalSecs && JSON.stringify(sched) === JSON.stringify(goalSchedule)) {
            return
        }
        setGoal(secs, sched)
    }

    // The list of apps for the settings dialog, which has no access to the usage
    // records. Only rewritten when it changes.
    function _publishKnownApps() {
        if (!config) {
            return
        }
        try {
            var json = JSON.stringify(appChoices())
            if (config.knownApps !== json) {
                config.knownApps = json
            }
        } catch (e) {
            console.warn("DigitalWellbeing: could not publish the app list:", e)
        }
    }

    Connections {
        target: store.config
        ignoreUnknownSignals: true
        function onTimersChanged() {
            store._adoptTimers()
        }
        function onScreenGoalSecsChanged() {
            store._adoptGoal()
        }
        function onScreenGoalScheduleChanged() {
            store._adoptGoal()
        }
        function onKnownAppsChanged() {
            // The dialog writes back the copy it opened with; keep ours
            store._publishKnownApps()
        }
        // The settings dialog exports and imports the history through the config.
        // Before it reads it for an export it asks for everything to be saved ...
        function onSyncFlushRequestChanged() {
            store.flush()
        }
        // ... and after it wrote imported history it asks for it to be read again.
        function onSyncReloadRequestChanged() {
            store.reloadHistory()
        }
    }

    // Screen state of the last tick: kind is "on" or "locked".
    function addScreen(day, kind, secs) {
        Usage.addScreenTime(records, day, kind, secs)
        _dirty = true
        _displayDirty = true
    }

    // The computer was off or asleep from startMs to endMs.
    function addOff(startMs, endMs) {
        Usage.addOffTime(records, startMs, endMs)
        _dirty = true
        _archiveDirty = true
        _displayDirty = true
    }

    // `hour` (0-23) is the local hour of day the time was spent in. `noTotal`: the
    // app gets the time but the day's total does not (see Usage.addUsage).
    function add(day, appKey, appName, secs, hour, noTotal) {
        if (!Object.prototype.hasOwnProperty.call(categories, appKey)) {
            appSeen(appKey)
        }
        var total = Usage.addUsage(records, day, appKey, appName, secs, hour, noTotal === true)
        if (day === todayKey) {
            todaySecs = total
        }
        _dirty = true
        _displayDirty = true
    }

    // Only the day's total (no application): the applications are not monitored
    function addTotal(day, secs) {
        var total = Usage.addTotal(records, day, secs)
        if (day === todayKey) {
            todaySecs = total
        }
        _dirty = true
        _displayDirty = true
    }

    function flush() {
        if (!(_dirty || _monthsDirty || _categoriesDirty) || !config) {
            return
        }
        _publishKnownApps()
        try {
            if (_categoriesDirty) {
                config.appCategories = JSON.stringify(categories)
                _categoriesDirty = false
            }
            // Months first: if only the second write lands, a day may be counted
            // twice after a crash, which is better than losing it.
            if (_monthsDirty) {
                config.usageMonths = JSON.stringify(months)
                _monthsDirty = false
            }
            if (_dirty) {
                var parts = Usage.splitArchive(records, todayKey)
                // The archive first, like the months: a day in both copies after a
                // crash is the same day (the recent copy wins when loading)
                if (_archiveDirty || parts.cutoff !== _archiveCutoff) {
                    config.usageArchive = JSON.stringify(parts.archive)
                    _archiveCutoff = parts.cutoff
                    _archiveDirty = false
                }
                config.lastSeen = lastSeen
                config.usageData = JSON.stringify(parts.recent)
                _dirty = false
            }
        } catch (e) {
            console.warn("DigitalWellbeing: could not persist usage records:", e)
        }
    }

    function clear() {
        records = {}
        months = {}
        todaySecs = 0
        _dirty = true
        _archiveDirty = true
        _monthsDirty = true
        revision++
        flush()
    }

    // Views refresh once a second at most (the tracker ticks every second).
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: {
            if (store._displayDirty) {
                store._displayDirty = false
                store.revision++
            }
        }
    }

    // Persist at most twice a minute.
    Timer {
        interval: 10000
        repeat: true
        running: true
        onTriggered: store.flush()
    }

    Component.onCompleted: load()
}
