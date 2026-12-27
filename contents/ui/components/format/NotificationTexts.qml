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

import QtQml
import "../../js/notifications.js" as Notify

// The notification messages: the translated defaults, and the user's own versions
// from the settings. Used by TimerEngine to send them and by the settings page to
// edit them.
//
// Placeholders: {name} the application, category or "Screen time", {used} the time
// used today, {limit} the limit or goal, {left} the time left, {end} the end time
// of a schedule.
// The focus messages (Focus tab) have their own: {minutes} the length of the phase
// that starts or ended, {next} the length of the phase that comes next, {count} the focus
// sessions finished today.
QtObject {
    // The messages, in the order the settings page shows them. `flag` is the
    // config entry that turns the message on.
    readonly property var kinds: [
        {
            key: "timerWarn",
            flag: "notifyTimerWarn"
        },
        {
            key: "timerWarnScheduled",
            flag: "notifyTimerWarn"
        },
        {
            key: "timerOver",
            flag: "notifyTimerOver"
        },
        {
            key: "timerOverScheduled",
            flag: "notifyTimerOver"
        },
        {
            key: "goalWarn",
            flag: "notifyGoalWarn"
        },
        {
            key: "goalWarnScheduled",
            flag: "notifyGoalWarn"
        },
        {
            key: "goalOver",
            flag: "notifyGoalOver"
        },
        {
            key: "goalOverScheduled",
            flag: "notifyGoalOver"
        },
        {
            key: "focusStart",
            flag: "notifyFocusStart"
        },
        {
            key: "breakStart",
            flag: "notifyBreakStart"
        },
        {
            key: "focusDone",
            flag: "notifyFocusEnd"
        },
        {
            key: "breakDone",
            flag: "notifyBreakEnd"
        },
        {
            key: "breakWaiting",
            flag: "notifyFocusReminder"
        },
        {
            key: "focusWaiting",
            flag: "notifyFocusReminder"
        }
    ]

    readonly property var defaults: ({
            timerWarn: {
                title: i18n("{name}: almost out of time"),
                text: i18n("{left} left of today's {limit} limit.")
            },
            timerWarnScheduled: {
                title: i18n("{name}: ending soon"),
                text: i18n("Ends at {end}, in {left}.")
            },
            timerOver: {
                title: i18n("Time limit reached"),
                text: i18n("You have used {name} for {limit} today.")
            },
            timerOverScheduled: {
                title: i18n("{name}: time is up"),
                text: i18n("The time for {name} ended at {end}.")
            },
            goalWarn: {
                title: i18n("Screen time: almost at your goal"),
                text: i18n("{left} left of today's {limit} screen time goal.")
            },
            goalWarnScheduled: {
                title: i18n("Screen time: goal ending soon"),
                text: i18n("Your screen time goal ends at {end}, in {left}.")
            },
            goalOver: {
                title: i18n("Screen time goal reached"),
                text: i18n("You have spent {used} on screen today, your goal was {limit}.")
            },
            goalOverScheduled: {
                title: i18n("Screen time goal ended"),
                text: i18n("Your screen time goal ended at {end}.")
            },
            focusStart: {
                title: i18n("Focus session started"),
                text: i18n("{minutes} minutes of focus. Focus sessions finished today: {count}.")
            },
            breakStart: {
                title: i18n("Break started"),
                text: i18n("Enjoy your {minutes}-minute break.")
            },
            focusDone: {
                title: i18n("Focus session finished"),
                text: i18n("Well done! Next up: a {next}-minute break. Focus sessions today: {count}.")
            },
            breakDone: {
                title: i18n("Break is over"),
                text: i18n("Next up: a {next}-minute focus session.")
            },
            breakWaiting: {
                title: i18n("Time for a break"),
                text: i18n("Your focus session has ended. A {next}-minute break is waiting.")
            },
            focusWaiting: {
                title: i18n("Ready to focus again?"),
                text: i18n("Your break is over. Start the next {next}-minute focus session when you are ready.")
            }
        })

    // The title and text to use for a message: the user's, field by field, or the
    // default. `json` is the stored notificationTexts.
    function resolve(json, key) {
        var texts = Notify.parseTexts(json)
        var own = defaults[key]
        var title = Notify.custom(texts, key, "title")
        var text = Notify.custom(texts, key, "text")
        return {
            title: title !== "" ? title : own.title,
            text: text !== "" ? text : own.text
        }
    }
}
