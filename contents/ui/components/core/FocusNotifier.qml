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
import org.kde.notification

// The desktop notifications of the Focus timer, with buttons: "Start break" and
// "Skip break" after a focus session, "Start focus" after a break.
//
// It is loaded by FocusEngine through a Loader. The buttons (NotificationAction) need
// a recent KNotification; where this file does not load, the engine sends the same
// notifications as plain ones, without buttons, and everything else works.
//
// It sends and reports a click, nothing else: what a click does is up to the engine.
Item {
    id: notifier
    visible: false

    // Start was clicked (the break or the focus session that is waiting)
    signal startRequested
    // "Skip break" was clicked
    signal skipRequested

    // One Notification per set of buttons: the buttons are fixed when it is made.
    Notification {
        id: breakNote
        componentName: "plasma_workspace"
        eventId: "notification"
        iconName: "chronometer"
        actions: [
            NotificationAction {
                label: i18n("Start break")
                onActivated: notifier.startRequested()
            },
            NotificationAction {
                label: i18n("Skip break")
                onActivated: notifier.skipRequested()
            }
        ]
    }

    Notification {
        id: focusNote
        componentName: "plasma_workspace"
        eventId: "notification"
        iconName: "chronometer"
        actions: [
            NotificationAction {
                label: i18n("Start focus")
                onActivated: notifier.startRequested()
            }
        ]
    }

    Notification {
        id: plainNote
        componentName: "plasma_workspace"
        eventId: "notification"
        iconName: "chronometer"
    }

    // Shows a notification. `buttons`: "break" (Start break, Skip break), "focus"
    // (Start focus) or "" (none).
    function send(title, text, icon, buttons) {
        var note = buttons === "break" ? breakNote : buttons === "focus" ? focusNote : plainNote
        note.title = title
        note.text = text
        note.iconName = icon
        note.sendEvent()
    }
}
