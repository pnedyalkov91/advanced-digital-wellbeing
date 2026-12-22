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
import "../components/format"
import "../js/formatters.js" as Formatters
import "../js/panel.js" as Panel
import "../js/usage.js" as Usage

// What the widget shows in the panel next to its icon: the items the user turned on
// (Appearance > Panel > Items), in their order, each as one or more entries
//   [ { icon, text, over } ]
// The panel's compact view only draws them (one line, or several lines that rotate).
//
// `entries` is built from `json`, so it only changes (and the panel is only laid out
// again) when what it says changes. The store's revision makes it follow the usage.
Item {
    id: content

    visible: false

    property var store: null
    // Plasmoid.configuration
    property var config: null
    // Whether the screen state is recorded (General > Monitoring): the screen time
    // is the time the screen was on; without it, the time in applications
    property bool monitorScreenTime: true
    // The Focus timer (a FocusEngine); the "focus" item shows it while a phase runs
    property var focusEngine: null

    CategoryNames {
        id: categoryNames
    }

    ScheduleFormat {
        id: scheduleFormat
    }

    DurationFormat {
        id: longFormat
        // The panel has a setting of its own for this
        style: "words"
    }

    // A length of time as short ("2h 5m") or in words ("2 hours 5 minutes")
    function duration(secs) {
        if (config && config.panelDurationFormat === "long") {
            return longFormat.text(secs);
        }
        return Formatters.formatDuration(secs,
            i18nc("Hours, abbreviated, as in 2h 5m", "h"),
            i18nc("Minutes, abbreviated, as in 2h 5m", "m"),
            i18nc("Seconds, abbreviated, as in 42s", "s"));
    }

    function _join(label, value) {
        return label !== "" ? label + " " + value : value;
    }

    // The goal or a timer: how far it is, how much is left, or (with a schedule) until
    // when it runs or when it starts again
    function limitText(used, limitSecs, schedule, mode, now) {
        if (schedule) {
            var span = Usage.scheduleStatus(schedule, now, 0);
            if (!span.active) {
                return scheduleFormat.nextText(schedule, now);
            }
            return mode === "left" ? i18n("%1 left", duration(span.remaining)) : i18n("until %1", scheduleFormat.endText(schedule));
        }
        if (mode === "left") {
            return i18n("%1 left", duration(Math.max(0, limitSecs - used)));
        }
        return i18n("%1 / %2", duration(used), duration(limitSecs));
    }

    function build() {
        var items = Panel.enabledItems(config.panelItems);
        var now = new Date();
        var day = Usage.has(store.records, store.todayKey) ? store.records[store.todayKey] : null;
        var out = [];

        for (var n = 0; n < items.length; n++) {
            var item = items[n];
            switch (item.id) {
            case "screenTime":
                out.push({
                    icon: item.icon ? "preferences-system-time" : "",
                    text: _join(item.label ? i18n("Screen time") : "", duration(monitorScreenTime ? Usage.screenTimeToday(store.records, store.todayKey) : store.todaySecs)),
                    over: false
                });
                break;

            case "goal":
                if (store.goalSecs > 0) {
                    var goalUsed = Usage.goalUsed(store.records, store.todayKey, store.goalBaseSecs, store.goalBaseDay, null);
                    out.push({
                        icon: item.icon ? "flag" : "",
                        text: _join(item.label ? i18n("Goal") : "", limitText(goalUsed, store.goalSecs, store.goalSchedule, item.mode, now)),
                        over: !store.goalSchedule && goalUsed >= store.goalSecs
                    });
                }
                break;

            case "timers":
                var shown = Math.min(store.timers.length, item.count);
                for (var t = 0; t < shown; t++) {
                    var timer = store.timers[t];
                    var isCategory = timer.kind === "category";
                    var used = Usage.timerUsed(day, store.categories, timer, store.todayKey);
                    // A timer without a name or an icon would be a bare number
                    var timerName = item.label || !item.icon;
                    out.push({
                        icon: item.icon ? (isCategory ? (Usage.CATEGORY_ICONS[timer.target] || "applications-other") : store.appIcons.iconFor(timer.target)) : "",
                        text: _join(timerName ? (isCategory ? categoryNames.label(timer.target) : timer.name) : "", limitText(used, timer.limitSecs, timer.schedule, item.mode, now)),
                        over: !timer.schedule && used >= timer.limitSecs
                    });
                }
                break;

            case "topApps":
                var apps = Usage.appsForPeriod(store.records, store.months, store.todayKey, "today");
                var appCount = Math.min(apps.length, item.count);
                for (var a = 0; a < appCount; a++) {
                    out.push({
                        icon: item.icon ? store.appIcons.iconFor(apps[a].key) : "",
                        text: _join(item.label || !item.icon ? (apps[a].name || apps[a].key) : "", duration(apps[a].secs)),
                        over: false
                    });
                }
                break;

            case "topCategories":
                var cats = Usage.categoriesForDay(day, store.categories);
                var catCount = Math.min(cats.length, item.count);
                for (var c = 0; c < catCount; c++) {
                    out.push({
                        icon: item.icon ? categoryNames.icon(cats[c].id) : "",
                        text: _join(item.label || !item.icon ? categoryNames.label(cats[c].id) : "", duration(cats[c].secs)),
                        over: false
                    });
                }
                break;

            case "focus":
                // Only while a focus session or a break runs or is paused: waiting for
                // the next one, the panel has nothing to say
                if (focusEngine && focusEngine.moduleEnabled && !focusEngine.idle) {
                    var clock = focusEngine.paused ? i18n("%1 (paused)", focusEngine.clockText) : focusEngine.clockText;
                    out.push({
                        icon: item.icon ? focusEngine.phaseIcon : "",
                        text: _join(item.label || !item.icon ? focusEngine.phaseTitle : "", clock),
                        over: false
                    });
                }
                break;
            }
        }
        return out;
    }

    readonly property string json: {
        if (!store || !config) {
            return "[]";
        }
        // Read here so the text is made again when the usage or a setting changes
        var follow = store.revision + config.panelItems + config.panelDurationFormat + monitorScreenTime;
        return follow !== undefined ? JSON.stringify(build()) : "[]";
    }

    readonly property var entries: JSON.parse(json)
}
