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

pragma Singleton

import QtQuick
import "../js/looks.js" as Looks
import "../js/usage.js" as Usage

// How the widget writes dates, times and durations, and the colors of its graphs,
// as the user set them (Appearance > Misc and Appearance > Widget). One shared
// instance: main.qml gives it the configuration, and everything that draws a color
// or writes a date asks it, so a change in the settings shows everywhere at once.
//
// Where the configuration is not there yet (or a key is missing) every answer is
// what the widget did before these settings existed.
QtObject {
    id: look

    // Plasmoid.configuration, set by main.qml
    property var config: null

    // ── Dates, times, durations ────────────────────────────────
    readonly property string timeStyle: Looks.normalizeTimeStyle(config ? config.timeFormat : "system")
    readonly property string dateStyle: Looks.normalizeDateStyle(config ? config.dateFormat : "system")
    readonly property string durationStyle: Looks.normalizeDurationStyle(config ? config.durationFormat : "words")

    readonly property bool use12Hours: timeStyle === "12h" || (timeStyle === "system" && Looks.localeUses12Hours(Qt.locale().timeFormat(Locale.ShortFormat)))

    // A whole hour of the day as a time: 09:00, or 9:00 AM
    function hourText(hour) {
        return Looks.hourText(hour, use12Hours, Qt.locale().amText, Qt.locale().pmText);
    }

    // The time of day of a date: 09:05, or 9:05 AM (the system's own style by default)
    function formatTime(date) {
        if (timeStyle === "system") {
            return date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
        }
        return Qt.formatTime(date, use12Hours ? "h:mm AP" : "HH:mm");
    }

    // A date, of the kind: "long" (a title: Friday, 4 December 2026), "short" (4 Dec),
    // "shortYear" (4 Dec 2026) or "month" (December 2026)
    function formatDate(date, kind) {
        var format = Looks.dateFormat(dateStyle, kind);
        return format === null ? Qt.formatDate(date, Locale.LongFormat) : Qt.formatDate(date, format);
    }

    // ── Colors ────────────────────────────────────────────────
    // The colors of the Pomodoro timer: red to focus, green for a short break, blue for a
    // long one. White text is readable on all three.
    readonly property color pomodoroColor: "#e5484d"
    readonly property color shortBreakColor: "#23915a"
    readonly property color longBreakColor: "#2f7fd6"
    // The break a Flowmodoro session earned, apart from a short break in the charts
    readonly property color flowBreakColor: "#7fc99a"
    readonly property color flowColor: "#8e5bd6"

    // `phase`: "focus", "flow" (a Flowmodoro session), "short" or "long"
    function phaseColor(phase) {
        return phase === "short" ? shortBreakColor : phase === "long" ? longBreakColor : phase === "flow" ? flowColor : pomodoroColor;
    }

    // The colors of the screen state: the chosen ones, else fixed defaults (the
    // settings show the same ones, see Looks.SCREEN_COLORS)
    readonly property color screenOn: Looks.pickColor(config ? config.colorScreenOn : "", Looks.SCREEN_COLORS.on)
    readonly property color screenLocked: Looks.pickColor(config ? config.colorScreenLocked : "", Looks.SCREEN_COLORS.locked)
    readonly property color screenOff: Looks.pickColor(config ? config.colorScreenOff : "", Looks.SCREEN_COLORS.off)

    // The colors that applications get in the order of use, when they have none of
    // their own
    readonly property var appPalette: Looks.appPalette(config ? config.colorApps : "")
    // The colors chosen for single applications: { appKey: "#rrggbb" }
    readonly property var appOverrides: Looks.appColorMap(config ? config.colorAppMap : "")

    // The color of each of the applications `keys`, the most used first
    function appColors(keys) {
        return Looks.assignAppColors(keys, appPalette, appOverrides);
    }

    // The colors of the slices of the pie chart (it has defaults of its own)
    readonly property var piePalette: Looks.piePalette(config ? config.colorApps : "", Usage.PIE_SLICE_COLORS)

    readonly property var categoryOverrides: Looks.categoryOverrides(config ? config.colorCategories : "")

    function categoryColor(id) {
        if (Object.prototype.hasOwnProperty.call(categoryOverrides, id)) {
            return categoryOverrides[id];
        }
        return Usage.CATEGORY_COLORS[id] !== undefined ? Usage.CATEGORY_COLORS[id] : Usage.CATEGORY_COLORS.other;
    }
}
