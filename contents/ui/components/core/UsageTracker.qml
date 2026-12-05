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
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5Support
import "../../js/usage.js" as Usage

// Watches the windows through the task manager model (works on both X11 and
// Wayland) and credits elapsed time to the application(s) being counted: the one
// in front, or with the other modes every one with a visible window, every one
// with a window, or the one in front plus any that plays sound (countMode).
//
// Time is only credited when
//   - there is a counted, non-ignored application,
//   - the screen is not locked, and
//   - the gap since the last commit is small (a large gap means the machine
//     was suspended or the shell was stalled, so that time is discarded).
Item {
    id: tracker
    visible: false

    // Injected from main.qml
    property var store: null
    property int lockCheckSeconds: 10
    // "focused", "visible", "audio" or "all"; see Usage.COUNT_MODES
    property string countMode: "focused"
    // True while the widget's own popup is open. Opening it moves the focus to the
    // popup, which is not an application, so the app underneath keeps its time
    // (see sync()).
    property bool popupOpen: false
    // What is recorded (General settings > Monitoring). The screen time is the day's
    // total and the screen state; the applications are the time of each one.
    property bool monitorScreenTime: true
    property bool monitorApps: true
    // Applications left out of the monitoring (General settings): their keys. The
    // time in them is not counted at all, as with the ignored system windows.
    property var excludedKeys: []

    property bool locked: false
    // The application in front (shown as "now using"), and the ones being credited:
    // [{ key, name }], the same one in the default mode.
    property string currentKey: ""
    property string currentName: ""
    property var countedApps: []
    property string countedSig: ""
    // Applications playing sound, from the last check: [{ pid, binary, name }]
    property var audioStreams: []

    readonly property int tickMs: 1000
    readonly property int maxGapMs: 5000
    property real lastCommit: Date.now()

    TaskManager.TasksModel {
        id: tasksModel
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
        filterNotMinimized: false

        onActiveTaskChanged: tracker.sync()
    }

    // Every window, for the modes that count more than the one in front. Only
    // the visible ones (not minimized, on this desktop and activity) in "visible";
    // all of them in "all" and "audio" (which needs them to match sound to windows).
    TaskManager.TasksModel {
        id: windowsModel
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
        filterByVirtualDesktop: tracker.countMode === "visible"
        filterByScreen: false
        filterByActivity: tracker.countMode === "visible"
        filterNotMinimized: tracker.countMode === "visible"
    }

    // Is this application left out: one of the system's own windows, or one the user excluded
    function skipped(key) {
        return Usage.isIgnored(key) || excludedKeys.indexOf(key) >= 0
    }

    // [{ key, name, pid }] of the windows of windowsModel, one per application.
    function readWindows() {
        var out = []
        var seen = {}
        var n = windowsModel.rowCount()
        for (var i = 0; i < n; i++) {
            var idx = windowsModel.index(i, 0)
            if (windowsModel.data(idx, TaskManager.AbstractTasksModel.IsWindow) !== true) {
                continue
            }
            var appId = windowsModel.data(idx, TaskManager.AbstractTasksModel.AppId)
            var appName = windowsModel.data(idx, TaskManager.AbstractTasksModel.AppName)
            var key = Usage.normalizeAppId(appId || appName)
            if (skipped(key) || Object.prototype.hasOwnProperty.call(seen, key)) {
                continue
            }
            seen[key] = true
            out.push({
                key: key,
                name: appName || appId || key,
                pid: Number(windowsModel.data(idx, TaskManager.AbstractTasksModel.AppPid)) || -1
            })
        }
        return out
    }

    // The applications to credit now, given the one in front ({ key, name }).
    function wantedApps(active) {
        var list = active.key !== "" ? [{ key: active.key, name: active.name }] : []
        if (countMode === "focused") {
            return list
        }
        var windows = readWindows()
        var extra = countMode === "audio" ? Usage.audioApps(audioStreams, windows) : windows
        for (var i = 0; i < extra.length; i++) {
            if (!list.some(a => a.key === extra[i].key)) {
                list.push({ key: extra[i].key, name: extra[i].name })
            }
        }
        return list
    }

    // Returns { key, name } of the active application, or empty strings.
    function readActive() {
        var idx = tasksModel.activeTask
        if (!idx || !idx.valid) {
            return { key: "", name: "" }
        }
        var appId = tasksModel.data(idx, TaskManager.AbstractTasksModel.AppId)
        var appName = tasksModel.data(idx, TaskManager.AbstractTasksModel.AppName)
        var key = Usage.normalizeAppId(appId || appName)
        if (skipped(key)) {
            return { key: "", name: "" }
        }
        return { key: key, name: appName || appId || key }
    }

    // Credits the time since the previous commit: to the screen state (on or
    // locked) and, while an app is active on an unlocked screen, to that app.
    // A gap longer than maxGapMs means nothing was running (suspend, logout,
    // a stalled shell): it is counted as screen off.
    function commit() {
        var now = Date.now()
        var delta = now - lastCommit
        var previous = lastCommit
        lastCommit = now
        if (!store || delta <= 0) {
            return
        }
        store.lastSeen = now
        if (delta > maxGapMs) {
            if (monitorScreenTime) {
                store.addOff(previous, now)
            }
            return
        }
        var day = Usage.dateKey(now)
        if (monitorScreenTime) {
            store.addScreen(day, locked ? "locked" : "on", delta / 1000)
        }
        if (countedApps.length === 0 || locked) {
            return
        }
        if (!monitorApps) {
            // No application is recorded, but the day's total still is
            if (monitorScreenTime) {
                store.addTotal(day, delta / 1000)
            }
            return
        }
        // Each app gets the whole time; the day's total only once, and not at all
        // when the screen time is not monitored
        var hour = new Date(now).getHours()
        for (var i = 0; i < countedApps.length; i++) {
            store.add(day, countedApps[i].key, countedApps[i].name, delta / 1000, hour, i > 0 || !monitorScreenTime)
        }
    }

    // A change of what is monitored or excluded takes effect from now: the time up to
    // now is credited under the old rules first
    onMonitorScreenTimeChanged: commit()
    onMonitorAppsChanged: commit()
    onExcludedKeysChanged: {
        commit()
        sync()
    }

    // Switches the counted apps if the windows changed. Always commits the
    // elapsed time to the *previous* ones first.
    function sync() {
        var active = readActive()
        // The popup of this widget has the focus (it is no application, or a
        // plasmashell window that is ignored): the user is still on the app they
        // opened it from, so that app keeps counting.
        if (active.key === "" && popupOpen && currentKey !== "") {
            active = { key: currentKey, name: currentName }
        }
        var wanted = wantedApps(active)
        var sig = wanted.map(a => a.key).join("|")
        if (active.key === currentKey && sig === countedSig) {
            if (active.name) {
                currentName = active.name
            }
            return
        }
        commit()
        currentKey = active.key
        currentName = active.name
        countedApps = wanted
        countedSig = sig
    }

    function applyLockOutput(text) {
        var nowLocked = Usage.parseLockOutput(text)
        if (nowLocked !== locked) {
            commit()
            locked = nowLocked
        }
    }

    Timer {
        interval: tracker.tickMs
        repeat: true
        running: true
        onTriggered: {
            if (!tracker.store) {
                return
            }
            tracker.store.setToday(Usage.dateKey(Date.now()))
            tracker.commit()
            tracker.sync()
        }
    }

    // Lock state polling through the executable engine (Qt 6 QML has no D-Bus module).
    P5Support.DataSource {
        id: lockSource
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            tracker.applyLockOutput(data["stdout"] || "")
        }
    }

    Timer {
        interval: Math.max(2, tracker.lockCheckSeconds) * 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: lockSource.connectSource(Usage.LOCK_COMMAND)
    }

    // Which applications play sound, for the "audio" mode (pactl works with both
    // PulseAudio and PipeWire).
    P5Support.DataSource {
        id: audioSource
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            tracker.audioStreams = Usage.parseSinkInputs(data["stdout"] || "")
            tracker.sync()
        }
    }

    Timer {
        interval: 4000
        repeat: true
        running: tracker.countMode === "audio"
        triggeredOnStart: true
        onTriggered: audioSource.connectSource(Usage.AUDIO_COMMAND)
    }

    // Counting something else from now on
    onCountModeChanged: {
        if (countMode !== "audio") {
            audioStreams = []
        }
        sync()
    }

    Component.onCompleted: {
        lastCommit = Date.now()
        sync()
    }
}
