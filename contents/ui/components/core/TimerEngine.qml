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
import "../../js/notifications.js" as Notify
import "../../js/usage.js" as Usage

// Watches the timers and the daily screen goal and sends a desktop notification
// when one is about to end (store.timerWarnMinutes before; 0 = never) and when
// its limit is reached. Each notification is sent once per day and timer (or
// goal); the store remembers what was sent, so restarting the shell does not
// repeat them.
//
// A timer or goal with a schedule has no amount of time: it ends at the
// schedule's end time. It notifies store.timerWarnMinutes before that and when it
// arrives, on the schedule's days only, and stays quiet outside them. The clock is
// checked every 30 seconds, since nothing else happens when the end time passes.
//
// Each of these events can have a popup, a sound, both or neither (Notifications
// settings). Timers and the goal only notify: nothing is blocked or closed.
Item {
    DurationFormat {
        id: fmtDuration
    }

    id: engine
    visible: false

    // Injected
    property var store: null

    // Ids of scheduled timers (and "goal") seen running; "time is up" is only sent
    // for one of these, not for a timer saved after its end time had passed.
    property var seenRunning: ({})

    CategoryNames {
        id: categoryNames
    }

    ScheduleFormat {
        id: scheduleFormat
    }

    Timer {
        interval: 30000
        repeat: true
        running: true
        onTriggered: engine.check()
    }

    Notification {
        id: note
        componentName: "plasma_workspace"
        eventId: "notification"
        iconName: "preferences-system-time"
    }

    EventSound {
        id: sound
    }

    function durationText(secs) {
        return fmtDuration.text(secs);
    }

    function targetName(timer) {
        return timer.kind === "category" ? categoryNames.label(timer.target) : timer.name;
    }

    NotificationTexts {
        id: messages
    }

    // Tells about one event: its sound if that is turned on, and its message unless
    // this kind of message is turned off; nothing at all while the notifications are
    // turned off (General settings). The title and text are the user's own or the
    // default, with the values put in.
    function send(key, values, icon) {
        var cfg = store.config;
        var flag = messages.kinds.find(k => k.key === key).flag;
        if (cfg && cfg.notificationsEnabled === false) {
            return;
        }
        // The sound does not depend on the popup
        if (cfg && cfg[flag + "SoundOn"] === true) {
            sound.play(cfg[flag + "Sound"]);
        }
        if (cfg && cfg[flag] === false) {
            return;
        }
        var message = messages.resolve(cfg ? cfg.notificationTexts : "", key);
        note.title = Notify.fill(message.title, values);
        note.text = Notify.fill(message.text, values);
        note.iconName = icon;
        note.sendEvent();
    }

    function notify(kind, timer, status) {
        var values = {
            name: targetName(timer),
            used: durationText(status.used),
            limit: durationText(timer.limitSecs),
            left: durationText(status.remaining),
            end: timer.schedule ? scheduleFormat.endText(timer.schedule) : ""
        };
        var key = "timer" + (kind === "over" ? "Over" : "Warn") + (timer.schedule ? "Scheduled" : "");
        send(key, values, timer.kind === "category" ? categoryNames.icon(timer.target) : timer.target);
    }

    function notifyGoal(kind, status) {
        var values = {
            name: i18n("Screen time"),
            used: durationText(status.used),
            limit: durationText(status.limit),
            left: durationText(status.remaining),
            end: store.goalSchedule ? scheduleFormat.endText(store.goalSchedule) : ""
        };
        var key = "goal" + (kind === "over" ? "Over" : "Warn") + (store.goalSchedule ? "Scheduled" : "");
        send(key, values, "preferences-system-time");
    }

    function checkGoal() {
        if (!store || store.todayKey === "") {
            return;
        }
        if (store.goalSecs <= 0) {
            // Goal removed: forget what was sent for it
            if (Object.keys(store.goalState).length > 0) {
                store.setGoalState({});
            }
            delete seenRunning.goal;
            return;
        }
        var warn = store.timerWarnMinutes * 60;
        var status;
        if (store.goalSchedule) {
            status = scheduledStatus("goal", store.goalSchedule, warn);
        } else {
            var used = Usage.goalUsed(store.records, store.todayKey, store.goalBaseSecs, store.goalBaseDay, null);
            status = Usage.goalStatus(store.goalSecs, used, warn);
        }
        var due = Usage.timerDue(status, store.goalState, store.todayKey);
        if (JSON.stringify(due.sent) !== JSON.stringify(store.goalState)) {
            store.setGoalState(due.sent);
        }
        if (due.notify !== null) {
            if (due.notify === "over") {
                delete seenRunning.goal;
            }
            notifyGoal(due.notify, status);
        }
    }

    // Where a schedule stands (see Usage.scheduleStatus). "Time is up" only counts
    // for a schedule seen running, so saving one after its end time is quiet.
    function scheduledStatus(id, schedule, warnSecs) {
        var status = Usage.scheduleStatus(schedule, new Date(), warnSecs);
        if (status.active) {
            seenRunning[id] = true;
        } else if (status.level === "over" && !seenRunning[id]) {
            status.level = "ok";
        }
        return status;
    }

    function check() {
        checkGoal();
        checkTimers();
    }

    function checkTimers() {
        if (!store || store.todayKey === "" || store.timers.length === 0) {
            return;
        }
        var day = Usage.has(store.records, store.todayKey) ? store.records[store.todayKey] : null;
        var state = Object.assign({}, store.timerState);
        var changed = false;
        var live = {};
        var warn = store.timerWarnMinutes * 60;
        for (var i = 0; i < store.timers.length; i++) {
            var timer = store.timers[i];
            live[timer.id] = true;
            var status = timer.schedule ? scheduledStatus(timer.id, timer.schedule, warn) : Usage.timerStatus(timer, Usage.timerUsed(day, store.categories, timer, store.todayKey), warn);
            var due = Usage.timerDue(status, state[timer.id], store.todayKey);
            if (JSON.stringify(due.sent) !== JSON.stringify(state[timer.id])) {
                state[timer.id] = due.sent;
                changed = true;
            }
            if (due.notify !== null) {
                if (due.notify === "over") {
                    delete seenRunning[timer.id];
                }
                notify(due.notify, timer, status);
            }
        }
        for (var id in state) {
            if (!live[id]) {
                delete state[id];
                delete seenRunning[id];
                changed = true;
            }
        }
        if (changed) {
            store.setTimerState(state);
        }
    }

    Connections {
        target: engine.store
        function onRevisionChanged() {
            engine.check();
        }
        function onTimersChanged() {
            engine.check();
        }
        function onGoalSecsChanged() {
            engine.checkGoal();
        }
        function onGoalScheduleChanged() {
            engine.checkGoal();
        }
    }

    Component.onCompleted: check()
}
