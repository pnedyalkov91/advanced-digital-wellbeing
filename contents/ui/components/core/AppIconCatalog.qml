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

// The icon of an application, as its launcher (.desktop file) names it.
//
// Usage is recorded under a normalized id ("org.kde.dolphin" -> "dolphin"), which is
// only sometimes the name of an icon, and a theme that has no icon of that name shows
// nothing. The launcher's Icon= line is what the application menu uses, so the icon
// is taken from there; the installed applications are read once (see InstalledApps),
// the first time load() is called. Until then, and for an application without a
// launcher, iconFor() gives the id itself, as before.
Item {
    id: catalog
    visible: false

    // key -> icon (a theme name or a file:// URL)
    readonly property var map: {
        var out = {};
        var list = installed.apps;
        for (var i = 0; i < list.length; i++) {
            out[list[i].key] = list[i].icon;
        }
        return out;
    }

    function load() {
        installed.load();
    }

    function iconFor(key) {
        return Object.prototype.hasOwnProperty.call(map, key) ? map[key] : key;
    }

    InstalledApps {
        id: installed
    }
}
