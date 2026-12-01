import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

// "Notifications" settings page: turn the notifications on or off, and change the
// title and text of each message. A message left as it is uses the default, in
// the language of the desktop.
KCM.SimpleKCM {
    id: page

    property bool cfg_notificationsEnabled: true
    property bool cfg_notifyTimerWarn: true
    property bool cfg_notifyTimerOver: true
    property bool cfg_notifyGoalWarn: true
    property bool cfg_notifyGoalOver: true
    property int cfg_timerWarnMinutes: 5
    property string cfg_notificationTexts: "{}"

    property bool cfg_notificationsEnabledDefault: true
    property bool cfg_notifyTimerWarnDefault: true
    property bool cfg_notifyTimerOverDefault: true
    property bool cfg_notifyGoalWarnDefault: true
    property bool cfg_notifyGoalOverDefault: true
    property int cfg_timerWarnMinutesDefault: 5
    property string cfg_notificationTextsDefault: "{}"

    // Example values for the previews
    readonly property var timerSample: ({
            name: i18n("Firefox"),
            used: i18np("%1 hour", "%1 hours", 2),
            limit: i18np("%1 hour", "%1 hours", 2),
            left: i18np("%1 minute", "%1 minutes", 5),
            end: "22:00"
        })
    readonly property var goalSample: ({
            name: i18n("Screen time"),
            used: i18np("%1 hour", "%1 hours", 4),
            limit: i18np("%1 hour", "%1 hours", 4),
            left: i18np("%1 minute", "%1 minutes", 5),
            end: "22:00"
        })

    // Everything on this page back to how it was when the widget was installed
    function resetAll() {
        cfg_notificationsEnabled = cfg_notificationsEnabledDefault
        cfg_notifyTimerWarn = cfg_notifyTimerWarnDefault
        cfg_notifyTimerOver = cfg_notifyTimerOverDefault
        cfg_notifyGoalWarn = cfg_notifyGoalWarnDefault
        cfg_notifyGoalOver = cfg_notifyGoalOverDefault
        cfg_timerWarnMinutes = cfg_timerWarnMinutesDefault
        cfg_notificationTexts = cfg_notificationTextsDefault
    }

    Kirigami.FormLayout {
        PlasmaComponents3.Switch {
            id: masterSwitch
            Kirigami.FormData.label: i18n("Notifications:")
            text: checked ? i18n("On") : i18n("Off")
            checked: page.cfg_notificationsEnabled
            onToggled: page.cfg_notificationsEnabled = checked
        }

        PlasmaComponents3.SpinBox {
            Kirigami.FormData.label: i18n("Warn before the end (minutes, 0 = no warning):")
            enabled: masterSwitch.checked
            from: 0
            to: 60
            value: page.cfg_timerWarnMinutes
            onValueModified: page.cfg_timerWarnMinutes = value
        }

        PlasmaComponents3.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("In a message you can use {name} (the application, category or \"Screen time\"), {used} (time used today), {limit} (the limit or goal), {left} (time left) and {end} (the end time of a schedule). Leave a field empty to use the default.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }

        // ── Timers ───────────────────────────────────────────────
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Timers")
        }

        PlasmaComponents3.Switch {
            id: timerWarnSwitch
            Kirigami.FormData.label: i18n("Almost out of time:")
            text: i18n("Notify shortly before the end")
            enabled: masterSwitch.checked
            checked: page.cfg_notifyTimerWarn
            onToggled: page.cfg_notifyTimerWarn = checked
        }

        MessageEditor {
            Kirigami.FormData.label: i18n("Daily limit:")
            enabled: masterSwitch.checked && timerWarnSwitch.checked
            settings: page
            messageKey: "timerWarn"
            sample: page.timerSample
        }

        MessageEditor {
            Kirigami.FormData.label: i18n("Schedule:")
            enabled: masterSwitch.checked && timerWarnSwitch.checked
            settings: page
            messageKey: "timerWarnScheduled"
            sample: page.timerSample
        }

        PlasmaComponents3.Switch {
            id: timerOverSwitch
            Kirigami.FormData.label: i18n("Limit reached:")
            text: i18n("Notify when the limit is reached")
            enabled: masterSwitch.checked
            checked: page.cfg_notifyTimerOver
            onToggled: page.cfg_notifyTimerOver = checked
        }

        MessageEditor {
            Kirigami.FormData.label: i18n("Daily limit:")
            enabled: masterSwitch.checked && timerOverSwitch.checked
            settings: page
            messageKey: "timerOver"
            sample: page.timerSample
        }

        MessageEditor {
            Kirigami.FormData.label: i18n("Schedule:")
            enabled: masterSwitch.checked && timerOverSwitch.checked
            settings: page
            messageKey: "timerOverScheduled"
            sample: page.timerSample
        }

        // ── Screen goal ──────────────────────────────────────────
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Screen goal")
        }

        PlasmaComponents3.Switch {
            id: goalWarnSwitch
            Kirigami.FormData.label: i18n("Almost at the goal:")
            text: i18n("Notify shortly before the end")
            enabled: masterSwitch.checked
            checked: page.cfg_notifyGoalWarn
            onToggled: page.cfg_notifyGoalWarn = checked
        }

        MessageEditor {
            Kirigami.FormData.label: i18n("Daily goal:")
            enabled: masterSwitch.checked && goalWarnSwitch.checked
            settings: page
            messageKey: "goalWarn"
            sample: page.goalSample
        }

        MessageEditor {
            Kirigami.FormData.label: i18n("Schedule:")
            enabled: masterSwitch.checked && goalWarnSwitch.checked
            settings: page
            messageKey: "goalWarnScheduled"
            sample: page.goalSample
        }

        PlasmaComponents3.Switch {
            id: goalOverSwitch
            Kirigami.FormData.label: i18n("Goal reached:")
            text: i18n("Notify when the goal is reached")
            enabled: masterSwitch.checked
            checked: page.cfg_notifyGoalOver
            onToggled: page.cfg_notifyGoalOver = checked
        }

        MessageEditor {
            Kirigami.FormData.label: i18n("Daily goal:")
            enabled: masterSwitch.checked && goalOverSwitch.checked
            settings: page
            messageKey: "goalOver"
            sample: page.goalSample
        }

        MessageEditor {
            Kirigami.FormData.label: i18n("Schedule:")
            enabled: masterSwitch.checked && goalOverSwitch.checked
            settings: page
            messageKey: "goalOverScheduled"
            sample: page.goalSample
        }

        // ── Reset ────────────────────────────────────────────────
        Item {
            Kirigami.FormData.isSection: true
        }

        PlasmaComponents3.Button {
            text: i18n("Reset all to default")
            icon.name: "edit-undo"
            onClicked: page.resetAll()
        }
    }
}
