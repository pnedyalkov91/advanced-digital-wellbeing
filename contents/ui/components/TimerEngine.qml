import QtQuick
import org.kde.notification
import "../js/usage.js" as Usage
import "../js/formatters.js" as Fmt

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
// Timers and the goal only notify: nothing is blocked or closed.
Item {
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

    function durationText(secs) {
        return Fmt.formatDuration(secs, i18nc("Abbreviation for hours, e.g. 2h 5m", "h"), i18nc("Abbreviation for minutes, e.g. 2h 5m", "m"), i18nc("Abbreviation for seconds, e.g. 45s", "s"));
    }

    function targetName(timer) {
        return timer.kind === "category" ? categoryNames.label(timer.target) : timer.name;
    }

    function notify(kind, timer, status) {
        var name = targetName(timer);
        if (timer.schedule) {
            var end = scheduleFormat.endText(timer.schedule);
            if (kind === "over") {
                note.title = i18n("%1: time is up", name);
                note.text = i18n("The time for %1 ended at %2.", name, end);
            } else {
                note.title = i18n("%1: ending soon", name);
                note.text = i18n("Ends at %1, in %2.", end, durationText(status.remaining));
            }
        } else if (kind === "over") {
            note.title = i18n("Time limit reached");
            note.text = i18n("You have used %1 for %2 today.", name, durationText(timer.limitSecs));
        } else {
            note.title = i18n("%1: almost out of time", name);
            note.text = i18n("%1 left of today's %2 limit.", durationText(status.remaining), durationText(timer.limitSecs));
        }
        note.iconName = timer.kind === "category" ? categoryNames.icon(timer.target) : timer.target;
        note.sendEvent();
    }

    function notifyGoal(kind, status) {
        if (store.goalSchedule) {
            var end = scheduleFormat.endText(store.goalSchedule);
            if (kind === "over") {
                note.title = i18n("Screen time goal ended");
                note.text = i18n("Your screen time goal ended at %1.", end);
            } else {
                note.title = i18n("Screen time: goal ending soon");
                note.text = i18n("Your screen time goal ends at %1, in %2.", end, durationText(status.remaining));
            }
        } else if (kind === "over") {
            note.title = i18n("Screen time goal reached");
            note.text = i18n("You have spent %1 on screen today, your goal was %2.", durationText(status.used), durationText(status.limit));
        } else {
            note.title = i18n("Screen time: almost at your goal");
            note.text = i18n("%1 left of today's %2 screen time goal.", durationText(status.remaining), durationText(status.limit));
        }
        note.iconName = "preferences-system-time";
        note.sendEvent();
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
