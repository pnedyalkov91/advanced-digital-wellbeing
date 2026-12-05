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

.pragma library

// Is this containment the one of the system tray? The applets of the tray live in
// the tray's own, embedded containment: of the type "custom embedded"
// (Plasma::Types::CustomEmbeddedContainment, 129), where a panel or the desktop has
// another type. Its plugin is org.kde.plasma.systemtray; that is checked as well,
// in case the type is reported differently. Anything missing counts as "not the tray".
//
// The widget (main.qml) and its settings dialog both use this, so they agree.
var CUSTOM_EMBEDDED_CONTAINMENT = 129
var SYSTEM_TRAY_PLUGIN = "org.kde.plasma.systemtray"

function isSystemTray(containment) {
    if (!containment) {
        return false
    }
    return containment.containmentType === CUSTOM_EMBEDDED_CONTAINMENT
            || containment.pluginName === SYSTEM_TRAY_PLUGIN
}

// Where the widget is placed: "tray" (the system tray), "panel" (a horizontal or
// vertical panel) or "desktop" (anything else: a desktop or another free-standing
// containment). `formFactor` is Plasmoid.formFactor: Planar 0, MediaCenter 1,
// Horizontal 2, Vertical 3.
var FORM_FACTOR_HORIZONTAL = 2
var FORM_FACTOR_VERTICAL = 3

function placement(containment, formFactor) {
    if (isSystemTray(containment)) {
        return "tray"
    }
    if (formFactor === FORM_FACTOR_HORIZONTAL || formFactor === FORM_FACTOR_VERTICAL) {
        return "panel"
    }
    return "desktop"
}
