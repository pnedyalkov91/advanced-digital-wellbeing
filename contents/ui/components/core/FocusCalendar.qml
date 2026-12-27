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
import org.kde.plasma.plasma5support as P5Support
import "../../js/ical.js" as ICal
import "../../js/transfer.js" as Transfer
import "../../js/usage.js" as Usage

// Brings the to-dos of calendar files (.ics: KOrganizer, Akonadi's iCal resources,
// Thunderbird, Nextcloud exports, ...) into the tasks of the Focus tab. It only reads:
// nothing is written to the files, and nothing is sent anywhere. The files are read
// through the shell (QML cannot read files, see FileTransfer.qml) and only the UID, the
// title and the state of each to-do are kept (see ical.js).
//
// It does nothing until the person turns it on in the Focus settings and adds a file or a
// folder, and then only when asked (the button of the Tasks page) or, if the person set a
// number of minutes, from time to time.
Item {
    id: calendar

    visible: false

    property var engine: null
    property var config: null

    readonly property bool ready: engine !== null && engine.calendarEnabled
    readonly property var sources: ICal.cleanSources(config ? config.focusCalendarSources : "[]")
    readonly property int everyMinutes: config ? Math.max(0, Math.min(1440, Number(config.focusCalendarMinutes) || 0)) : 0

    property bool busy: false
    // How the last import ended (outcome): "" (none yet), "ok", "nosources", "failed"
    property string outcome: ""
    // { added, completed, renamed, redated, skipped, full } of the last import
    property var result: ({ added: 0, completed: 0, renamed: 0, redated: 0, skipped: 0, full: false })
    // What was read: { files, todos, missing: [paths], unreadable }
    property var read: ({ files: 0, todos: 0, missing: [], unreadable: 0 })
    // When it ended (ms)
    property real finishedAt: 0

    // Reads the files and puts the to-dos among the tasks; the outcome is in `outcome`
    function importNow() {
        if (busy || !ready) {
            return;
        }
        if (sources.length === 0) {
            outcome = "nosources";
            finishedAt = Date.now();
            return;
        }
        busy = true;
        source.connectSource(ICal.readCommand(sources, Usage.shellQuote));
    }

    function _done(stdout) {
        var out = ICal.readOutput(stdout, Transfer.decodeFromShell);
        read = { files: out.files, todos: out.items.length, missing: out.missing, unreadable: out.unreadable };
        var r = engine !== null ? engine.importTasks(out.items) : null;
        if (r === null) {
            outcome = "failed";
        } else {
            result = r;
            outcome = "ok";
        }
        finishedAt = Date.now();
        busy = false;
    }

    P5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (!calendar.busy) {
                return;
            }
            calendar._done(String(data["stdout"] || ""));
        }
    }

    Timer {
        interval: Math.max(1, calendar.everyMinutes) * 60000
        running: calendar.ready && calendar.everyMinutes > 0 && calendar.sources.length > 0
        repeat: true
        triggeredOnStart: false
        onTriggered: calendar.importNow()
    }

    // After the widget starts, once: so a to-do that was added meanwhile is there
    Timer {
        interval: 15000
        running: calendar.ready && calendar.everyMinutes > 0 && calendar.sources.length > 0
        repeat: false
        onTriggered: calendar.importNow()
    }

    onReadyChanged: {
        if (!ready) {
            outcome = "";
        }
    }
}
