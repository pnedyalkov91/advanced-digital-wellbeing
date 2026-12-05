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
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "controls"
import "editors"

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
        cfg_notificationsEnabled = cfg_notificationsEnabledDefault;
        cfg_notifyTimerWarn = cfg_notifyTimerWarnDefault;
        cfg_notifyTimerOver = cfg_notifyTimerOverDefault;
        cfg_notifyGoalWarn = cfg_notifyGoalWarnDefault;
        cfg_notifyGoalOver = cfg_notifyGoalOverDefault;
        cfg_timerWarnMinutes = cfg_timerWarnMinutesDefault;
        cfg_notificationTexts = cfg_notificationTextsDefault;
    }

    ConfigGrid {
        width: page.availableWidth
        SectionHeader {
            title: i18n("Notifications")
        }

        FormRow {
            label: i18n("Notifications:")

            LabeledSwitch {
                id: masterSwitch
                text: checked ? i18n("On") : i18n("Off")
                checked: page.cfg_notificationsEnabled
                onToggled: page.cfg_notificationsEnabled = checked
            }
        }

        FormRow {
            label: i18n("Warn before the end (minutes):")
            labelOnTop: true
            enabled: masterSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 0
                to: 60
                value: page.cfg_timerWarnMinutes
                onValueModified: page.cfg_timerWarnMinutes = value
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("0 means no warning.")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
            }
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("In a message you can use {name} (the application, category or \"Screen time\"), {used} (time used today), {limit} (the limit or goal), {left} (time left) and {end} (the end time of a schedule). Leave a field empty to use the default.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }

        // ── Timers ───────────────────────────────────────────────
        SectionHeader {
            title: i18n("Timers")
        }

        FormRow {
            label: i18n("Almost out of time:")
            enabled: masterSwitch.checked

            LabeledSwitch {
                id: timerWarnSwitch
                text: i18n("Notify shortly before the end")
                checked: page.cfg_notifyTimerWarn
                onToggled: page.cfg_notifyTimerWarn = checked
            }
        }

        FormRow {
            label: i18n("Daily limit:")
            labelOnTop: true
            enabled: masterSwitch.checked && timerWarnSwitch.checked

            MessageEditor {
                settings: page
                messageKey: "timerWarn"
                sample: page.timerSample
                Layout.fillWidth: true
            }
        }

        FormRow {
            label: i18n("Schedule:")
            labelOnTop: true
            enabled: masterSwitch.checked && timerWarnSwitch.checked

            MessageEditor {
                settings: page
                messageKey: "timerWarnScheduled"
                sample: page.timerSample
                Layout.fillWidth: true
            }
        }

        FormRow {
            label: i18n("Limit reached:")
            enabled: masterSwitch.checked

            LabeledSwitch {
                id: timerOverSwitch
                text: i18n("Notify when the limit is reached")
                checked: page.cfg_notifyTimerOver
                onToggled: page.cfg_notifyTimerOver = checked
            }
        }

        FormRow {
            label: i18n("Daily limit:")
            labelOnTop: true
            enabled: masterSwitch.checked && timerOverSwitch.checked

            MessageEditor {
                settings: page
                messageKey: "timerOver"
                sample: page.timerSample
                Layout.fillWidth: true
            }
        }

        FormRow {
            label: i18n("Schedule:")
            labelOnTop: true
            enabled: masterSwitch.checked && timerOverSwitch.checked

            MessageEditor {
                settings: page
                messageKey: "timerOverScheduled"
                sample: page.timerSample
                Layout.fillWidth: true
            }
        }

        // ── Screen goal ──────────────────────────────────────────
        SectionHeader {
            title: i18n("Screen goal")
        }

        FormRow {
            label: i18n("Almost at the goal:")
            enabled: masterSwitch.checked

            LabeledSwitch {
                id: goalWarnSwitch
                text: i18n("Notify shortly before the end")
                checked: page.cfg_notifyGoalWarn
                onToggled: page.cfg_notifyGoalWarn = checked
            }
        }

        FormRow {
            label: i18n("Daily goal:")
            labelOnTop: true
            enabled: masterSwitch.checked && goalWarnSwitch.checked

            MessageEditor {
                settings: page
                messageKey: "goalWarn"
                sample: page.goalSample
                Layout.fillWidth: true
            }
        }

        FormRow {
            label: i18n("Schedule:")
            labelOnTop: true
            enabled: masterSwitch.checked && goalWarnSwitch.checked

            MessageEditor {
                settings: page
                messageKey: "goalWarnScheduled"
                sample: page.goalSample
                Layout.fillWidth: true
            }
        }

        FormRow {
            label: i18n("Goal reached:")
            enabled: masterSwitch.checked

            LabeledSwitch {
                id: goalOverSwitch
                text: i18n("Notify when the goal is reached")
                checked: page.cfg_notifyGoalOver
                onToggled: page.cfg_notifyGoalOver = checked
            }
        }

        FormRow {
            label: i18n("Daily goal:")
            labelOnTop: true
            enabled: masterSwitch.checked && goalOverSwitch.checked

            MessageEditor {
                settings: page
                messageKey: "goalOver"
                sample: page.goalSample
                Layout.fillWidth: true
            }
        }

        FormRow {
            label: i18n("Schedule:")
            labelOnTop: true
            enabled: masterSwitch.checked && goalOverSwitch.checked

            MessageEditor {
                settings: page
                messageKey: "goalOverScheduled"
                sample: page.goalSample
                Layout.fillWidth: true
            }
        }

        // ── Reset ────────────────────────────────────────────────
        SectionHeader {
            title: i18n("Reset")
        }

        FormRow {
            label: i18n("Notifications:")

            PlasmaComponents3.Button {
                text: i18n("Reset all to default")
                icon.name: "edit-undo"
                onClicked: page.resetAll()
            }
        }
    }
}
