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
import org.kde.notification
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "controls"
import "tabs"
import "../components/core"
import "../components/format"
import "../js/notifications.js" as Notify

// "Notifications" settings page, in three tabs (the switch that turns all notifications
// off is on the General page; while it is off, this page is read-only):
//   Timers       the limits of applications and categories
//   Screen Goal  the daily goal of screen time
//   Focus        the Pomodoro timer
// Each has a table of its events (popup, sound, test button), the texts of the messages
// (each with a test button) and a reset of its own. A message left as it is uses the default, in the language of
// the desktop.
//
// The page owns every cfg_ value (the settings dialog reads and writes them by name on
// this item) and does the testing; the tabs get this item as `configRoot`.
KCM.SimpleKCM {
    id: page

    // All notifications, as set and applied on the General page
    readonly property bool notificationsOn: Plasmoid.configuration.notificationsEnabled !== false

    property int cfg_timerWarnMinutes: 5
    property string cfg_notificationTexts: "{}"
    property bool cfg_notifyTimerWarn: true
    property bool cfg_notifyTimerOver: true
    property bool cfg_notifyTimerWarnSoundOn: false
    property string cfg_notifyTimerWarnSound: "system:dialog-information"
    property bool cfg_notifyTimerOverSoundOn: false
    property string cfg_notifyTimerOverSound: "system:message-attention"
    property bool cfg_notifyGoalWarn: true
    property bool cfg_notifyGoalOver: true
    property bool cfg_notifyGoalWarnSoundOn: false
    property string cfg_notifyGoalWarnSound: "system:dialog-information"
    property bool cfg_notifyGoalOverSoundOn: false
    property string cfg_notifyGoalOverSound: "system:message-attention"
    property bool cfg_notifyFocusStart: false
    property bool cfg_notifyFocusEnd: true
    property bool cfg_notifyBreakStart: false
    property bool cfg_notifyBreakEnd: true
    property bool cfg_notifyFocusReminder: true
    property int cfg_focusReminderMinutes: 5
    property bool cfg_focusAlarmEnabled: true
    property bool cfg_focusAlarmFocusStartOn: false
    property bool cfg_focusAlarmFocusEndOn: true
    property bool cfg_focusAlarmBreakStartOn: false
    property bool cfg_focusAlarmBreakEndOn: true
    property string cfg_focusAlarmFocusStartSound: "system:dialog-information"
    property string cfg_focusAlarmFocusSound: "system:dialog-question"
    property string cfg_focusAlarmBreakStartSound: "system:dialog-information"
    property string cfg_focusAlarmBreakSound: "system:dialog-question"

    property int cfg_timerWarnMinutesDefault: 5
    property string cfg_notificationTextsDefault: "{}"
    property bool cfg_notifyTimerWarnDefault: true
    property bool cfg_notifyTimerOverDefault: true
    property bool cfg_notifyTimerWarnSoundOnDefault: false
    property string cfg_notifyTimerWarnSoundDefault: "system:dialog-information"
    property bool cfg_notifyTimerOverSoundOnDefault: false
    property string cfg_notifyTimerOverSoundDefault: "system:message-attention"
    property bool cfg_notifyGoalWarnDefault: true
    property bool cfg_notifyGoalOverDefault: true
    property bool cfg_notifyGoalWarnSoundOnDefault: false
    property string cfg_notifyGoalWarnSoundDefault: "system:dialog-information"
    property bool cfg_notifyGoalOverSoundOnDefault: false
    property string cfg_notifyGoalOverSoundDefault: "system:message-attention"
    property bool cfg_notifyFocusStartDefault: false
    property bool cfg_notifyFocusEndDefault: true
    property bool cfg_notifyBreakStartDefault: false
    property bool cfg_notifyBreakEndDefault: true
    property bool cfg_notifyFocusReminderDefault: true
    property int cfg_focusReminderMinutesDefault: 5
    property bool cfg_focusAlarmEnabledDefault: true
    property bool cfg_focusAlarmFocusStartOnDefault: false
    property bool cfg_focusAlarmFocusEndOnDefault: true
    property bool cfg_focusAlarmBreakStartOnDefault: false
    property bool cfg_focusAlarmBreakEndOnDefault: true
    property string cfg_focusAlarmFocusStartSoundDefault: "system:dialog-information"
    property string cfg_focusAlarmFocusSoundDefault: "system:dialog-question"
    property string cfg_focusAlarmBreakStartSoundDefault: "system:dialog-information"
    property string cfg_focusAlarmBreakSoundDefault: "system:dialog-question"

    // Example values for the previews and the tests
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
    readonly property var focusSample: ({
            minutes: 25,
            next: 5,
            count: 3
        })

    // The names of the sounds, for the boxes of the tables
    readonly property var catalog: soundCatalog
    // Which event's test is making the sound now
    property string testTag: ""
    readonly property bool testPlaying: player.playing
    property string soundProblem: ""

    // Switched off while a test is playing: it stops
    onNotificationsOnChanged: {
        if (!notificationsOn) {
            player.stop();
            testTag = "";
        }
    }

    FocusSoundCatalog {
        id: soundCatalog
    }

    EventSound {
        id: player
        onErrorChanged: {
            if (error !== "") {
                page.soundProblem = i18n("This sound could not be played: %1", error);
            }
        }
    }

    NotificationTexts {
        id: messageTexts
    }

    Notification {
        id: testNote
        componentName: "plasma_workspace"
        eventId: "notification"
    }

    // Does what the event would do, with the settings as they are on the page now (saved
    // or not): the popup if it is on, the sound if it is on. Pressed again while the
    // sound plays, it stops it.
    function test(event) {
        if (!notificationsOn) {
            return;
        }
        var again = testTag === event.id && player.playing;
        player.stop();
        testTag = "";
        soundProblem = "";
        if (again) {
            return;
        }
        if (page[event.popup]) {
            _popup(event.message, event.sample, event.icon);
        }
        _sound(event.id, event.soundOn, event.sound);
    }

    // The test button under a message: shows that message as a notification, whether its
    // popup is on or not, with the sound of its event when that one is on.
    // `message`: { key, sample, soundOn, sound } (see EventMessages)
    function testMessage(message) {
        if (!notificationsOn) {
            return;
        }
        player.stop();
        testTag = "";
        soundProblem = "";
        var key = message.key;
        var icon = key.indexOf("timer") === 0 || key.indexOf("goal") === 0 ? "preferences-system-time" : key === "focusDone" || key === "breakStart" ? "face-smile" : "chronometer";
        _popup(key, message.sample, icon);
        if (message.sound) {
            _sound(key, message.soundOn, message.sound);
        }
    }

    function _popup(key, sample, icon) {
        var message = messageTexts.resolve(cfg_notificationTexts, key);
        testNote.title = Notify.fill(message.title, sample);
        testNote.text = Notify.fill(message.text, sample);
        testNote.iconName = icon;
        testNote.sendEvent();
    }

    // Plays the sound that the settings `soundOn` and `sound` stand for, if it is on.
    // `tag`: which test it is (an event of a table, or a message)
    function _sound(tag, soundOn, sound) {
        var focus = tag.indexOf("focus") === 0 || tag.indexOf("break") === 0;
        if ((focus && !cfg_focusAlarmEnabled) || !page[soundOn] || page[sound] === "") {
            return;
        }
        testTag = tag;
        if (!player.play(page[sound])) {
            testTag = "";
            soundProblem = i18n("Sound cannot be played here (the sound module of Qt, QtMultimedia, is missing).");
        }
    }

    // A sound picked in a table, for the setting `key`. A file of the person's own is
    // opened first: what cannot be played here is not taken.
    function pickSound(key, value) {
        soundProblem = "";
        if (value.indexOf("file:///") !== 0 || probeLoader.status !== Loader.Ready) {
            page[key] = value;
            return;
        }
        probeLoader.item.check([value], function (good, bad) {
            if (bad.length === 0) {
                page[key] = value;
                return;
            }
            page.soundProblem = i18n("“%1” cannot be played on this computer: the format is not supported. The sound was not changed.", soundCatalog.alarmTitle(value));
        });
    }

    // Opens a file to see whether it can be played (needs QtMultimedia)
    Loader {
        id: probeLoader
        visible: false
        source: "../components/core/AudioProbe.qml"
    }

    // Removes the user's own messages whose name starts with one of `starts`
    function _defaultTexts(starts) {
        var texts = Notify.parseTexts(cfg_notificationTexts);
        var kept = {};
        for (var key in texts) {
            if (!starts.some(s => key.indexOf(s) === 0)) {
                kept[key] = texts[key];
            }
        }
        cfg_notificationTexts = JSON.stringify(kept);
    }

    // The "Reset all to default" of each tab: only what is on that tab (the minutes of
    // the warning are on both Timers and Screen Goal)
    function resetTimers() {
        cfg_notifyTimerWarn = cfg_notifyTimerWarnDefault;
        cfg_notifyTimerOver = cfg_notifyTimerOverDefault;
        cfg_notifyTimerWarnSoundOn = cfg_notifyTimerWarnSoundOnDefault;
        cfg_notifyTimerWarnSound = cfg_notifyTimerWarnSoundDefault;
        cfg_notifyTimerOverSoundOn = cfg_notifyTimerOverSoundOnDefault;
        cfg_notifyTimerOverSound = cfg_notifyTimerOverSoundDefault;
        cfg_timerWarnMinutes = cfg_timerWarnMinutesDefault;
        _defaultTexts(["timer"]);
    }

    function resetGoal() {
        cfg_notifyGoalWarn = cfg_notifyGoalWarnDefault;
        cfg_notifyGoalOver = cfg_notifyGoalOverDefault;
        cfg_notifyGoalWarnSoundOn = cfg_notifyGoalWarnSoundOnDefault;
        cfg_notifyGoalWarnSound = cfg_notifyGoalWarnSoundDefault;
        cfg_notifyGoalOverSoundOn = cfg_notifyGoalOverSoundOnDefault;
        cfg_notifyGoalOverSound = cfg_notifyGoalOverSoundDefault;
        cfg_timerWarnMinutes = cfg_timerWarnMinutesDefault;
        _defaultTexts(["goal"]);
    }

    function resetFocus() {
        cfg_notifyFocusStart = cfg_notifyFocusStartDefault;
        cfg_notifyFocusEnd = cfg_notifyFocusEndDefault;
        cfg_notifyBreakStart = cfg_notifyBreakStartDefault;
        cfg_notifyBreakEnd = cfg_notifyBreakEndDefault;
        cfg_notifyFocusReminder = cfg_notifyFocusReminderDefault;
        cfg_focusReminderMinutes = cfg_focusReminderMinutesDefault;
        cfg_focusAlarmEnabled = cfg_focusAlarmEnabledDefault;
        cfg_focusAlarmFocusStartOn = cfg_focusAlarmFocusStartOnDefault;
        cfg_focusAlarmFocusEndOn = cfg_focusAlarmFocusEndOnDefault;
        cfg_focusAlarmBreakStartOn = cfg_focusAlarmBreakStartOnDefault;
        cfg_focusAlarmBreakEndOn = cfg_focusAlarmBreakEndOnDefault;
        cfg_focusAlarmFocusStartSound = cfg_focusAlarmFocusStartSoundDefault;
        cfg_focusAlarmFocusSound = cfg_focusAlarmFocusSoundDefault;
        cfg_focusAlarmBreakStartSound = cfg_focusAlarmBreakStartSoundDefault;
        cfg_focusAlarmBreakSound = cfg_focusAlarmBreakSoundDefault;
        _defaultTexts(["focus", "break"]);
    }

    header: PlasmaComponents3.TabBar {
        id: tabBar
        objectName: "notificationTabs"

        onCurrentIndexChanged: page.soundProblem = ""

        PlasmaComponents3.TabButton {
            icon.name: "chronometer"
            text: i18n("Timers")
        }
        PlasmaComponents3.TabButton {
            icon.name: "flag"
            text: i18n("Screen Goal")
        }
        PlasmaComponents3.TabButton {
            icon.name: "preferences-system-time"
            text: i18n("Focus")
        }
    }

    ColumnLayout {
        width: page.availableWidth
        spacing: Kirigami.Units.largeSpacing

        RestartNotice {
            Layout.fillWidth: true
            settingsPage: page
            configuration: Plasmoid.configuration
        }

        Kirigami.InlineMessage {
            objectName: "notificationsOff"
            Layout.fillWidth: true
            visible: !page.notificationsOn
            type: Kirigami.MessageType.Warning
            text: i18n("Notifications are turned off, so no notification is shown and no sound is played, and these settings are read-only. Turn them on under General.")
        }

        ConfigNotifyTimersTab {
            visible: tabBar.currentIndex === 0
            configRoot: page
        }

        ConfigNotifyGoalTab {
            visible: tabBar.currentIndex === 1
            configRoot: page
        }

        ConfigNotifyFocusTab {
            visible: tabBar.currentIndex === 2
            configRoot: page
        }
    }
}
