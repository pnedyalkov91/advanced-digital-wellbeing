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
import org.kde.kcmutils as KCM
import "controls"

// "Focus" settings page: the Pomodoro timer of the Focus tab. How long the phases are,
// what starts by itself, and what is stored (with a button to delete it).
// The notifications (and their texts) are on the Notifications page, with the others.
KCM.SimpleKCM {
    id: page

    property bool cfg_focusEnabled: true
    property int cfg_focusMinutes: 25
    property int cfg_shortBreakMinutes: 5
    property int cfg_longBreakMinutes: 15
    property int cfg_sessionsBeforeLongBreak: 4
    property bool cfg_autoStartBreaks: false
    property bool cfg_autoStartFocus: false
    property bool cfg_focusPauseOnLock: true
    property int cfg_focusReminderMinutes: 5

    property bool cfg_focusEnabledDefault: true
    property int cfg_focusMinutesDefault: 25
    property int cfg_shortBreakMinutesDefault: 5
    property int cfg_longBreakMinutesDefault: 15
    property int cfg_sessionsBeforeLongBreakDefault: 4
    property bool cfg_autoStartBreaksDefault: false
    property bool cfg_autoStartFocusDefault: false
    property bool cfg_focusPauseOnLockDefault: true
    property int cfg_focusReminderMinutesDefault: 5

    // The focus database, when there is one: how many sessions it holds, or -1
    property int sessionCount: -1
    property bool databaseMissing: false

    Component.onCompleted: readCount()

    // Everything on this page back to how it was when the widget was installed
    function resetAll() {
        cfg_focusEnabled = cfg_focusEnabledDefault;
        cfg_focusMinutes = cfg_focusMinutesDefault;
        cfg_shortBreakMinutes = cfg_shortBreakMinutesDefault;
        cfg_longBreakMinutes = cfg_longBreakMinutesDefault;
        cfg_sessionsBeforeLongBreak = cfg_sessionsBeforeLongBreakDefault;
        cfg_autoStartBreaks = cfg_autoStartBreaksDefault;
        cfg_autoStartFocus = cfg_autoStartFocusDefault;
        cfg_focusPauseOnLock = cfg_focusPauseOnLockDefault;
        cfg_focusReminderMinutes = cfg_focusReminderMinutesDefault;
    }

    // Reads how many sessions are stored. The dialog only looks: the tables are made
    // by the widget, so a computer where the Focus tab was never used has none.
    function readCount() {
        if (focusDb.status !== Loader.Ready || !focusDb.item) {
            databaseMissing = true;
            sessionCount = -1;
            return;
        }
        if (!focusDb.item.open(false)) {
            // No tables yet is not a problem; nothing to delete
            databaseMissing = false;
            sessionCount = 0;
            return;
        }
        var counts = focusDb.item.counts();
        databaseMissing = false;
        sessionCount = counts !== null ? counts.sessions : -1;
    }

    // Deletes every focus session (the timer, if one is running, is kept) and tells the
    // widget to read them again
    function deleteSessions() {
        deleteMessage.visible = false;
        result.visible = false;
        var ok = focusDb.status === Loader.Ready && focusDb.item && focusDb.item.open(false) && focusDb.item.deleteSessions();
        if (ok) {
            var cfg = Plasmoid.configuration;
            cfg.focusHistoryRevision = (cfg.focusHistoryRevision + 1) % 1000000;
            result.type = Kirigami.MessageType.Positive;
            result.text = i18n("The focus sessions were deleted.");
        } else {
            result.type = Kirigami.MessageType.Error;
            result.text = i18n("The focus sessions could not be deleted.");
        }
        result.visible = true;
        readCount();
    }

    // Loaded through a Loader because the Qt module behind it (QtQuick.LocalStorage)
    // may not be installed
    Loader {
        id: focusDb
        visible: false
        source: "../components/core/FocusBackend.qml"
        onLoaded: page.readCount()
        onStatusChanged: {
            if (status === Loader.Error) {
                page.readCount();
            }
        }
    }

    ConfigGrid {
        width: page.availableWidth

        SectionHeader {
            title: i18n("Focus timer")
        }

        FormRow {
            label: i18n("Focus timer:")

            LabeledSwitch {
                id: enabledSwitch
                text: checked ? i18n("Show the Focus tab and the timer") : i18n("Off: the Focus tab, its sections and the timer are hidden")
                checked: page.cfg_focusEnabled
                onToggled: page.cfg_focusEnabled = checked
            }
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("A Pomodoro timer: focus sessions followed by short breaks, and a longer break after every few sessions. It only keeps time and tells you; nothing is blocked or closed.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }

        // ── Lengths ──────────────────────────────────────────────
        SectionHeader {
            title: i18n("Lengths")
        }

        FormRow {
            label: i18n("Focus session (minutes):")
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 1
                to: 180
                value: page.cfg_focusMinutes
                onValueModified: page.cfg_focusMinutes = value
            }
        }

        FormRow {
            label: i18n("Short break (minutes):")
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 1
                to: 60
                value: page.cfg_shortBreakMinutes
                onValueModified: page.cfg_shortBreakMinutes = value
            }
        }

        FormRow {
            label: i18n("Long break (minutes):")
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 1
                to: 120
                value: page.cfg_longBreakMinutes
                onValueModified: page.cfg_longBreakMinutes = value
            }
        }

        FormRow {
            label: i18n("Long break after:")
            labelOnTop: true
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 2
                to: 12
                value: page.cfg_sessionsBeforeLongBreak
                textFromValue: function (value) {
                    return i18np("%1 session", "%1 sessions", value);
                }
                valueFromText: function (text) {
                    var n = parseInt(text, 10);
                    return isNaN(n) ? page.cfg_sessionsBeforeLongBreak : n;
                }
                onValueModified: page.cfg_sessionsBeforeLongBreak = value
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("A change applies from the next phase; the one that is running keeps its length.")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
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
                checked: page.cfg_autoStartBreaks
                onToggled: page.cfg_autoStartBreaks = checked
            }
        }

        FormRow {
            label: i18n("Focus sessions:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: i18n("Start the next focus session by itself when a break ends")
                checked: page.cfg_autoStartFocus
                onToggled: page.cfg_autoStartFocus = checked
            }
        }

        FormRow {
            label: i18n("Screen lock:")
            enabled: enabledSwitch.checked

            LabeledSwitch {
                text: i18n("Pause a focus session while the screen is locked")
                checked: page.cfg_focusPauseOnLock
                onToggled: page.cfg_focusPauseOnLock = checked
            }
        }

        FormRow {
            label: i18n("Reminders (minutes):")
            labelOnTop: true
            enabled: enabledSwitch.checked

            PlasmaComponents3.SpinBox {
                from: 0
                to: 60
                value: page.cfg_focusReminderMinutes
                onValueModified: page.cfg_focusReminderMinutes = value
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("When a phase ends and does not start by itself, you are reminded every this many minutes, up to three times. 0 means no reminders. The notifications themselves are turned on and off, and their texts changed, in the Notifications settings.")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
            }
        }

        // ── Privacy and data ─────────────────────────────────────
        SectionHeader {
            title: i18n("Privacy and data")
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 32
            wrapMode: Text.WordWrap
            text: i18n("Everything stays on this computer, in a database of its own (separate from the usage history); nothing is sent anywhere. For each focus session the start and end, how long it ran and whether it was finished are stored. When the monitoring of applications is on (General settings), the five applications used most during the session are stored too; the applications you excluded there never are. The sessions are deleted with the usage history, after the time set in General settings > Keep history for.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: page.databaseMissing
            type: Kirigami.MessageType.Warning
            text: i18n("The database module of Qt (QtQuick.LocalStorage) is not installed. The timer works, but it forgets a running session when the shell restarts and no sessions are kept.")
        }

        FormRow {
            label: i18n("Stored:")
            visible: page.sessionCount >= 0

            PlasmaComponents3.Label {
                text: i18np("%1 focus session", "%1 focus sessions", page.sessionCount)
            }
        }

        FormRow {
            label: i18n("Delete:")
            visible: page.sessionCount > 0
            labelOnTop: true

            PlasmaComponents3.Button {
                text: i18n("Delete focus history…")
                icon.name: "edit-delete"
                onClicked: deleteMessage.visible = true
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 28
                wrapMode: Text.WordWrap
                text: i18n("Deletes every recorded focus session from this computer. The usage history and the settings are kept.")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
            }
        }

        // Asked before anything is deleted; the close button cancels
        Kirigami.InlineMessage {
            id: deleteMessage
            Layout.fillWidth: true
            visible: false
            type: Kirigami.MessageType.Warning
            showCloseButton: true
            text: i18n("All recorded focus sessions will be deleted for good.")
            actions: [
                Kirigami.Action {
                    text: i18n("Delete")
                    icon.name: "edit-delete"
                    onTriggered: page.deleteSessions()
                }
            ]
        }

        Kirigami.InlineMessage {
            id: result
            Layout.fillWidth: true
            visible: false
            showCloseButton: true
        }

        // ── Reset ────────────────────────────────────────────────
        SectionHeader {
            title: i18n("Reset")
        }

        FormRow {
            label: i18n("Focus:")

            PlasmaComponents3.Button {
                text: i18n("Reset all to default")
                icon.name: "edit-undo"
                onClicked: page.resetAll()
            }
        }
    }
}
