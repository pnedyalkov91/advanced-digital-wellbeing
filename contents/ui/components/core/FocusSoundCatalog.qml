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

// The sounds of the system that can be chosen for events (no sound files come with the
// widget), and how a sound that the person chose is turned into an address.
QtObject {
    id: catalog

    // Sounds of the system's sound themes that can be chosen
    readonly property var system: ["dialog-information", "dialog-question", "completion-success", "message-attention", "bell", "alarm-clock-elapsed"]

    // Settings saved by an earlier version can name a sound that came with the widget:
    // the system sound that takes its place
    readonly property var replaced: ({
            "builtin:bell": "system:dialog-information",
            "builtin:chime": "system:dialog-question",
            "builtin:beeps": "system:message-attention",
            "builtin:clock": "system:alarm-clock-elapsed"
        })

    // The setting as it is read now
    function normalize(setting) {
        var s = String(setting === undefined || setting === null ? "" : setting);
        return replaced.hasOwnProperty(s) ? replaced[s] : s;
    }

    // Where the themes are: Plasma's own (Ocean) first, then the freedesktop one
    readonly property var systemFolders: ["file:///usr/share/sounds/ocean/stereo/", "file:///usr/share/sounds/freedesktop/stereo/"]

    // The addresses to try, in order, for a setting; [] for no sound (or for anything else)
    function alarmCandidates(setting) {
        var s = normalize(setting);
        if (s.indexOf("system:") === 0) {
            if (system.indexOf(s.slice(7)) < 0) {
                return [];
            }
            var file = s.slice(7) + ".oga";
            return systemFolders.map(f => f + file);
        }
        var url = alarmUrl(s);
        return url === "" ? [] : [url];
    }

    // What a setting of a sound means: "" (no sound), "system:<name>" or a file://
    // address. Returns the (first) address to play, or "" for none.
    function alarmUrl(setting) {
        var s = normalize(setting);
        if (s.indexOf("system:") === 0) {
            var list = alarmCandidates(s);
            return list.length > 0 ? list[0] : "";
        }
        return s.indexOf("file:///") === 0 && !/[\u0000-\u001f\u007f]/.test(s) && s.length <= 2000 ? s : "";
    }

    // The name of an alarm setting for the person: "None", the name of the system sound,
    // or the name of the file
    function alarmTitle(setting) {
        var s = normalize(setting);
        if (s === "") {
            return i18n("No sound");
        }
        if (s.indexOf("system:") === 0) {
            return alarmUrl(s) === "" ? i18n("No sound") : s.slice(7) + ".oga";
        }
        var name = decodeURIComponent(s.slice(s.lastIndexOf("/") + 1));
        return name === "" ? i18n("No sound") : name;
    }
}
