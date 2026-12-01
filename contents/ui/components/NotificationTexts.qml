import QtQml
import "../js/notifications.js" as Notify

// The notification messages: the translated defaults, and the user's own versions
// from the settings. Used by TimerEngine to send them and by the settings page to
// edit them.
//
// Placeholders: {name} the application, category or "Screen time", {used} the time
// used today, {limit} the limit or goal, {left} the time left, {end} the end time
// of a schedule.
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
