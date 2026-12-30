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
import org.kde.notificationmanager as NotificationManager

// The one place that needs the Plasma module org.kde.notificationmanager: it reads and
// sets Plasma's "Do Not Disturb" until a time. FocusQuiet.qml loads this through a
// Loader, so a Plasma without the module only loses this feature, not the widget.
Item {
    id: dnd

    NotificationManager.Settings {
        id: settings
    }

    // When Do Not Disturb ends (milliseconds), 0 when it is not set by time
    function untilMs() {
        var d = settings.notificationsInhibitedUntil;
        var t = d ? d.getTime() : 0;
        return isNaN(t) ? 0 : t;
    }

    // Whether notifications are held back right now, by the person or by an application
    function busy() {
        return settings.notificationsInhibitedByApplication || untilMs() > Date.now();
    }

    // Do Not Disturb until `ms`
    function setUntil(ms) {
        settings.notificationsInhibitedUntil = new Date(ms);
        settings.save();
    }

    // Do Not Disturb off (a time in the past)
    function clear() {
        settings.notificationsInhibitedUntil = new Date(0);
        settings.save();
    }
}
