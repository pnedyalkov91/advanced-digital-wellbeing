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

// The sounds that come with the widget (the folder "sounds" of the package: calm loops and
// alarms, made for it and free to use, see sounds/README.txt), and how a sound that the
// person chose is turned into an address.
QtObject {
    id: catalog

    // Where the files are
    readonly property url folder: Qt.resolvedUrl("../../../sounds/")

    // Calm loops. Their ids are negative so that they never clash with the sounds that the
    // person added (those have positive ids in the database).
    readonly property var music: [
        { id: -1, key: "rain", title: i18n("Soft rain") },
        { id: -2, key: "pads", title: i18n("Calm pads") },
        { id: -3, key: "musicbox", title: i18n("Music box") },
        { id: -4, key: "waves", title: i18n("Ocean waves") }
    ]

    // Short sounds for the end of a session or a break
    readonly property var alarms: [
        { key: "bell", title: i18n("Soft bell") },
        { key: "chime", title: i18n("Chime") },
        { key: "beeps", title: i18n("Digital beeps") },
        { key: "clock", title: i18n("Alarm clock") }
    ]

    // The loops as entries of the playlist: { id, title, source, online, builtin }
    readonly property var musicEntries: music.map(m => ({
                id: m.id,
                title: m.title,
                source: String(folder) + "music-" + m.key + ".ogg",
                online: false,
                builtin: true
            }))

    // What a setting of an alarm means: "" (no sound), "builtin:<key>" or a file:// address.
    // Returns the address to play, or "" for none (or for anything else).
    function alarmUrl(setting) {
        var s = String(setting === undefined || setting === null ? "" : setting);
        if (s.indexOf("builtin:") === 0) {
            var key = s.slice(8);
            for (var i = 0; i < alarms.length; i++) {
                if (alarms[i].key === key) {
                    return String(folder) + "alarm-" + key + ".ogg";
                }
            }
            return "";
        }
        return s.indexOf("file:///") === 0 && !/[\u0000-\u001f\u007f]/.test(s) && s.length <= 2000 ? s : "";
    }

    // The name of an alarm setting for the person: "None", the name of the built-in sound,
    // or the name of the file
    function alarmTitle(setting) {
        var s = String(setting === undefined || setting === null ? "" : setting);
        if (s === "") {
            return i18n("No sound");
        }
        if (s.indexOf("builtin:") === 0) {
            for (var i = 0; i < alarms.length; i++) {
                if ("builtin:" + alarms[i].key === s) {
                    return alarms[i].title;
                }
            }
            return i18n("No sound");
        }
        var name = decodeURIComponent(s.slice(s.lastIndexOf("/") + 1));
        return name === "" ? i18n("No sound") : name;
    }
}
