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
import org.kde.plasma.plasmoid
import "controls"
import "../components/core"
import "../components/sections"
import "../js/usage.js" as Usage

// "Timers" settings page: the daily screen goal and the timers, each with the
// days of the week and end time it runs on.
//
// It shows the very same Screen goal and Timers sections as the widget's
// Dashboard, so both look and work alike, and both edit the same data: the
// widget saves to the config at once, the dialog saves it when Apply is pressed,
// and the widget adopts what the dialog wrote (see UsageStore). The sections
// here have no Save and Cancel buttons (liveEditing): edits go to the dialog's
// values as they are made, Apply saves them and the dialog's Cancel discards them. Changes made in
// the widget while this page is open show up the next time it is opened.
KCM.SimpleKCM {
    id: page

    // The timers (JSON list), the goal and its schedule, and the apps the widget
    // has seen, for choosing a timer target. The widget keeps the app list up to date.
    property string cfg_timers
    property int cfg_screenGoalSecs
    property string cfg_screenGoalSchedule
    property string cfg_knownApps

    property string cfg_timersDefault: "[]"
    property int cfg_screenGoalSecsDefault: 0
    property string cfg_screenGoalScheduleDefault: ""
    property string cfg_knownAppsDefault: "[]"

    AppIconCatalog {
        id: pageIcons
    }

    // Looks like the widget's UsageStore to the two sections, but is backed by
    // the cfg_ values above. There is no usage here, so nothing shows progress.
    QtObject {
        id: adapter

        readonly property var appIcons: pageIcons
        readonly property var records: ({})
        readonly property var months: ({})
        readonly property var categories: ({})
        readonly property string todayKey: ""
        readonly property int timerWarnMinutes: 5
        readonly property int revision: 0
        readonly property real goalBaseSecs: 0
        readonly property string goalBaseDay: ""

        readonly property var timers: Usage.parseTimers(page.cfg_timers)
        readonly property real goalSecs: Usage.parseGoal(page.cfg_screenGoalSecs)
        readonly property var goalSchedule: Usage.normalizeSchedule(page.cfg_screenGoalSchedule)

        function appChoices() {
            try {
                var list = JSON.parse(page.cfg_knownApps);
                return Array.isArray(list) ? list : [];
            } catch (e) {
                return [];
            }
        }

        function saveTimer(timer) {
            page.cfg_timers = JSON.stringify(Usage.withTimer(timers, timer));
        }

        function removeTimer(id) {
            page.cfg_timers = JSON.stringify(Usage.withoutTimer(timers, id));
        }

        function setGoal(secs, schedule) {
            page.cfg_screenGoalSecs = Usage.parseGoal(secs);
            var sched = Usage.normalizeSchedule(schedule);
            page.cfg_screenGoalSchedule = sched ? JSON.stringify(sched) : "";
        }

        function clearGoal() {
            setGoal(0, null);
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing * 2

        RestartNotice {
            Layout.fillWidth: true
            settingsPage: page
            configuration: Plasmoid.configuration
        }

        PlasmaComponents3.Label {
            text: i18n("Set a daily screen time goal and daily limits for applications and categories. Each can instead run on certain days of the week until an end time, and you get a notification when that time is near and when it arrives. Press Apply to save; the widget picks the changes up at once, and anything you set in the widget shows up here too.")
            wrapMode: Text.WordWrap
            opacity: 0.75
            Layout.fillWidth: true
        }

        ScreenGoalSection {
            store: adapter
            showProgress: false
            liveEditing: true
            Layout.fillWidth: true
        }

        TimersSection {
            store: adapter
            showProgress: false
            liveEditing: true
            Layout.fillWidth: true
        }
    }
}
