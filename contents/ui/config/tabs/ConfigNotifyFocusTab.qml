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
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import "../controls"

// Notifications > Focus: the events of the Pomodoro timer, the reminders and the texts.
ConfigGrid {
    id: tab

    // The Notifications page, which owns the cfg_ values
    required property var configRoot

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: Plasmoid.configuration.focusEnabled === false
        type: Kirigami.MessageType.Information
        text: i18n("The Focus tab and the timer are turned off (Focus settings), so these settings are not used.")
    }

    SectionHeader {
        title: i18n("Events")
    }

    EventTable {
        configRoot: tab.configRoot
        soundsAllowed: tab.configRoot.cfg_focusAlarmEnabled
        events: [
            {
                id: "focusStart",
                title: i18n("Focus starts"),
                popup: "cfg_notifyFocusStart",
                soundOn: "cfg_focusAlarmFocusStartOn",
                sound: "cfg_focusAlarmFocusStartSound",
                message: "focusStart",
                sample: tab.configRoot.focusSample,
                icon: "chronometer"
            },
            {
                id: "focusEnd",
                title: i18n("Focus ends"),
                popup: "cfg_notifyFocusEnd",
                soundOn: "cfg_focusAlarmFocusEndOn",
                sound: "cfg_focusAlarmFocusSound",
                message: "focusDone",
                sample: tab.configRoot.focusSample,
                icon: "face-smile"
            },
            {
                id: "breakStart",
                title: i18n("Break starts"),
                popup: "cfg_notifyBreakStart",
                soundOn: "cfg_focusAlarmBreakStartOn",
                sound: "cfg_focusAlarmBreakStartSound",
                message: "breakStart",
                sample: tab.configRoot.focusSample,
                icon: "face-smile"
            },
            {
                id: "breakEnd",
                title: i18n("Break ends"),
                popup: "cfg_notifyBreakEnd",
                soundOn: "cfg_focusAlarmBreakEndOn",
                sound: "cfg_focusAlarmBreakSound",
                message: "breakDone",
                sample: tab.configRoot.focusSample,
                icon: "chronometer"
            }
        ]
    }

    // ── Sound ────────────────────────────────────────────────
    SectionHeader {
        title: i18n("Sound")
    }

    FormRow {
        label: i18n("Sounds:")
        enabled: tab.configRoot.notificationsOn

        LabeledSwitch {
            objectName: "allSounds"
            text: checked ? i18n("The sounds chosen above are played") : i18n("Off: no sound for any event")
            checked: tab.configRoot.cfg_focusAlarmEnabled
            onToggled: tab.configRoot.cfg_focusAlarmEnabled = checked
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("“Ends” is when a phase ends by itself, not when you stop or skip it. “Starts” is when a new phase begins (not when a paused one goes on); when it begins by itself right after another ends, only the “ends” popup and sound are used, if they are on. The .oga files are the sounds of your system (in /usr/share/sounds); if one is not installed, a sound of the widget is played instead. A sound plays for at most 15 seconds, at the volume of Plasma.")
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: tab.configRoot.notificationsOn && Plasmoid.configuration.focusDoNotDisturb === true && tab.configRoot.cfg_notifyFocusStart
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("Do Not Disturb is switched on as a focus session starts (Focus settings), so the “Focus starts” popup may only appear in the notification history.")
    }

    // ── Reminders ────────────────────────────────────────────
    SectionHeader {
        title: i18n("Reminders")
    }

    FormRow {
        label: i18n("Reminders:")
        enabled: tab.configRoot.notificationsOn

        LabeledSwitch {
            objectName: "reminders"
            text: i18n("Remind me while the next phase waits to be started")
            checked: tab.configRoot.cfg_notifyFocusReminder
            onToggled: tab.configRoot.cfg_notifyFocusReminder = checked
        }
    }

    FormRow {
        label: i18n("Remind every:")
        enabled: tab.configRoot.notificationsOn && tab.configRoot.cfg_notifyFocusReminder

        PlasmaComponents3.SpinBox {
            from: 0
            to: 60
            value: tab.configRoot.cfg_focusReminderMinutes
            onValueModified: tab.configRoot.cfg_focusReminderMinutes = value
            textFromValue: function (v) {
                return v === 0 ? i18n("Never") : i18np("%1 minute", "%1 minutes", v);
            }
            valueFromText: function (text) {
                var n = parseInt(text, 10);
                return isNaN(n) ? 0 : n;
            }
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.75
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        text: i18n("You are reminded up to three times.")
    }

    // ── Messages ─────────────────────────────────────────────
    SectionHeader {
        title: i18n("Messages")
    }

    EventMessages {
        configRoot: tab.configRoot
        messages: [
            {
                key: "focusStart",
                title: i18n("Focus starts:"),
                soundOn: "cfg_focusAlarmFocusStartOn",
                sound: "cfg_focusAlarmFocusStartSound",
                sample: tab.configRoot.focusSample
            },
            {
                key: "focusDone",
                title: i18n("Focus ends:"),
                soundOn: "cfg_focusAlarmFocusEndOn",
                sound: "cfg_focusAlarmFocusSound",
                sample: tab.configRoot.focusSample
            },
            {
                key: "breakStart",
                title: i18n("Break starts:"),
                soundOn: "cfg_focusAlarmBreakStartOn",
                sound: "cfg_focusAlarmBreakStartSound",
                sample: tab.configRoot.focusSample
            },
            {
                key: "breakDone",
                title: i18n("Break ends:"),
                soundOn: "cfg_focusAlarmBreakEndOn",
                sound: "cfg_focusAlarmBreakSound",
                sample: tab.configRoot.focusSample
            },
            {
                key: "breakWaiting",
                title: i18n("Break is waiting:"),
                sample: tab.configRoot.focusSample
            },
            {
                key: "focusWaiting",
                title: i18n("Focus is waiting:"),
                sample: tab.configRoot.focusSample
            }
        ]
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.75
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        text: i18n("In these messages you can use {minutes} (the length of the phase that starts or ended), {next} (the length of the next one, in minutes) and {count} (focus sessions finished today).")
    }

    SectionHeader {
        title: i18n("Reset")
    }

    FormRow {
        label: i18n("Focus:")

        PlasmaComponents3.Button {
            text: i18n("Reset all to default")
            icon.name: "edit-undo"
            onClicked: tab.configRoot.resetFocus()
        }
    }
}
