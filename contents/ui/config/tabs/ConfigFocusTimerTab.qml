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
import "../controls"
import "../../components/widgets"

// Focus > Timer: the module switch, the lengths and what happens by itself.
ConfigGrid {
    id: tab

    // The settings page (configFocus) that owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Focus timer")
    }

    FormRow {
        label: i18n("Focus timer:")

        LabeledSwitch {
            id: enabledSwitch
            objectName: "enabledSwitch"
            text: checked ? i18n("Show the Focus tab and the timer") : i18n("Off: the Focus tab, its sections and the timer are hidden")
            checked: tab.configRoot.cfg_focusEnabled
            onToggled: tab.configRoot.cfg_focusEnabled = checked
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("A Pomodoro timer: focus sessions followed by short breaks, and a longer break after every few sessions. It only keeps time and tells you; nothing is blocked or closed.")
    }

    // ── Lengths ──────────────────────────────────────────────
    SectionHeader {
        title: i18n("Lengths")
    }

    FormRow {
        label: i18n("Template:")
        enabled: enabledSwitch.checked

        FocusTemplateBox {
            objectName: "templateBox"
            Layout.fillWidth: true
            template: tab.configRoot.customLengthsChosen ? "" : tab.configRoot.template
            onPicked: key => tab.configRoot.useTemplate(key)
        }
    }

    FormRow {
        label: i18n("Focus session (minutes):")
        enabled: enabledSwitch.checked

        PlasmaComponents3.SpinBox {
            from: 1
            to: 180
            value: tab.configRoot.cfg_focusMinutes
            onValueModified: tab.configRoot.cfg_focusMinutes = value
        }
    }

    FormRow {
        label: i18n("Short break (minutes):")
        enabled: enabledSwitch.checked

        PlasmaComponents3.SpinBox {
            from: 1
            to: 60
            value: tab.configRoot.cfg_shortBreakMinutes
            onValueModified: tab.configRoot.cfg_shortBreakMinutes = value
        }
    }

    FormRow {
        label: i18n("Long break (minutes):")
        enabled: enabledSwitch.checked

        PlasmaComponents3.SpinBox {
            from: 1
            to: 120
            value: tab.configRoot.cfg_longBreakMinutes
            onValueModified: tab.configRoot.cfg_longBreakMinutes = value
        }
    }

    FormRow {
        label: i18n("Long break after:")
        labelOnTop: true
        enabled: enabledSwitch.checked

        PlasmaComponents3.SpinBox {
            from: 2
            to: 12
            value: tab.configRoot.cfg_sessionsBeforeLongBreak
            textFromValue: function (value) {
                return i18np("%1 session", "%1 sessions", value);
            }
            valueFromText: function (text) {
                var n = parseInt(text, 10);
                return isNaN(n) ? tab.configRoot.cfg_sessionsBeforeLongBreak : n;
            }
            onValueModified: tab.configRoot.cfg_sessionsBeforeLongBreak = value
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("These are the usual lengths. A change applies from the next phase; the one that is running keeps its length. In the Focus tab you can choose another length for the next phase only, and these stay as they are.")
    }

    // ── Flowmodoro ───────────────────────────────────────────
    SectionHeader {
        title: i18n("Flowmodoro")
    }

    FormRow {
        label: i18n("Minutes of focus for 1 minute of break:")
        labelOnTop: true
        enabled: enabledSwitch.checked

        PlasmaComponents3.SpinBox {
            objectName: "flowRatio"
            from: 2
            to: 10
            value: tab.configRoot.cfg_focusFlowRatio
            onValueModified: tab.configRoot.cfg_focusFlowRatio = value
        }
    }

    // ── Behaviour ────────────────────────────────────────────
    SectionHeader {
        title: i18n("Behavior")
    }

    FormRow {
        label: i18n("Breaks:")
        enabled: enabledSwitch.checked

        LabeledSwitch {
            text: i18n("Start a break by itself when a focus session ends")
            checked: tab.configRoot.cfg_autoStartBreaks
            onToggled: tab.configRoot.cfg_autoStartBreaks = checked
        }
    }

    FormRow {
        label: i18n("Focus sessions:")
        enabled: enabledSwitch.checked

        LabeledSwitch {
            text: i18n("Start the next focus session by itself when a break ends")
            checked: tab.configRoot.cfg_autoStartFocus
            onToggled: tab.configRoot.cfg_autoStartFocus = checked
        }
    }

    FormRow {
        label: i18n("Screen lock:")
        enabled: enabledSwitch.checked

        LabeledSwitch {
            text: i18n("Pause a focus session while the screen is locked")
            checked: tab.configRoot.cfg_focusPauseOnLock
            onToggled: tab.configRoot.cfg_focusPauseOnLock = checked
        }
    }

    FormRow {
        label: i18n("Do Not Disturb:")
        enabled: enabledSwitch.checked

        LabeledSwitch {
            text: i18n("Hold back notifications while a focus session runs")
            checked: tab.configRoot.cfg_focusDoNotDisturb
            onToggled: tab.configRoot.cfg_focusDoNotDisturb = checked
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("Plasma's own Do Not Disturb is switched on when a focus session starts and off when it is paused, stopped or over, so other applications stay quiet while you work. It ends a few seconds before the planned end of the session, so the “session finished” message of this widget is shown, and it ends by itself even if Plasma is restarted. Nothing is changed if Do Not Disturb is already on (by you, by a schedule or by an application), and if you switch it off yourself during a session it stays off. Notifications that arrive meanwhile are kept in the notification history.")
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: tab.configRoot.cfg_focusDoNotDisturb && enabledSwitch.checked && dndProbe.status === Loader.Error
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("This Plasma does not offer the module that sets Do Not Disturb (org.kde.notificationmanager), so this option has no effect here.")
    }

    // Only to find out whether the module is there
    Loader {
        id: dndProbe
        visible: false
        active: tab.configRoot.cfg_focusDoNotDisturb
        source: "../../components/core/FocusDnd.qml"
    }
}
