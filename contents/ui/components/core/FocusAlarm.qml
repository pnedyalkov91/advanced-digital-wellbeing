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

// The sounds of the focus events: a focus session or a break starts, or ends by itself
// (not when it is stopped or skipped). Each can be turned on in the Notifications
// settings, with a sound of the system, of the widget or of the person's own. Only the
// widget that makes the change plays it, so two widgets do not ring twice.
EventSound {
    id: alarm

    property var engine: null
    property var config: null

    readonly property bool wanted: engine !== null && engine.moduleEnabled && config !== null && config.notificationsEnabled !== false && config.focusAlarmEnabled !== false

    // The sound of an event, when it is turned on. `name`: "FocusStart", "FocusEnd",
    // "BreakStart" or "BreakEnd". False when nothing was played.
    function _event(name) {
        if (!wanted || !config || !name) {
            return false;
        }
        // Not set (undefined) counts as on for the ends and as off for the starts
        var on = config["focusAlarm" + name + "On"];
        if (name.slice(-5) === "Start" ? on !== true : on === false) {
            return false;
        }
        var key = name === "FocusEnd" ? "focusAlarmFocusSound" : name === "BreakEnd" ? "focusAlarmBreakSound" : "focusAlarm" + name + "Sound";
        return play(config[key]);
    }

    Connections {
        target: alarm.engine
        enabled: alarm.engine !== null

        // kind: "focus" (a session ended) or "break"; started: the phase that began by
        // itself with it, or "". One sound: that of the end, else that of the start.
        function onPhaseEnded(kind, started) {
            if (!alarm._event(kind === "focus" ? "FocusEnd" : "BreakEnd") && started) {
                alarm._event(started === "focus" ? "FocusStart" : "BreakStart");
            }
        }

        // A phase that the person started
        function onPhaseStarted(kind) {
            alarm._event(kind === "focus" ? "FocusStart" : "BreakStart");
        }
    }
}
