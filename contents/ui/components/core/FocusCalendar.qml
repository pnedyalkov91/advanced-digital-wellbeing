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
// title, the due date and the state of each to-do are kept (see ical.js).
//
// It also brings in the tasks of KDE PIM (Akonadi: Kontact, KOrganizer, Zanshin, and the
// accounts they sync), see AkonadiReader.qml, which only reads.
//
// It does nothing until the person turns one of the two on in the Focus settings. Both
// are read when the widget starts, when the Tasks page comes on screen, and every so many
// minutes; "Scan now" in the settings reads them at once. The time of the last scan of
// KDE PIM is kept, so that the schedule goes on after a restart.
//
// A task of KDE PIM that a complete scan no longer finds is marked as deleted there, so
// that the person can delete it here too. Nothing is deleted on its own.
Item {
    id: calendar

    visible: false

    property var engine: null
    property var config: null

    readonly property bool ready: engine !== null && engine.importEnabled
    readonly property bool akonadi: engine !== null && engine.akonadiEnabled === true
    // The files to read: none unless reading files is on
    readonly property var sources: engine !== null && engine.calendarEnabled ? ICal.cleanSources(config ? config.focusCalendarSources : "[]") : []
    readonly property int everyMinutes: config ? Math.max(0, Math.min(1440, Number(config.focusCalendarMinutes) || 0)) : 0
    // Minutes between two scans of KDE PIM, 0: no timed scans
    readonly property int akonadiMinutes: config ? Math.max(0, Math.min(1440, Number(config.focusAkonadiMinutes) || 0)) : 0

    // When KDE PIM was last scanned (ms, 0: never) and why that failed ("": it did not)
    property real lastScan: 0
    property string lastError: ""
    // When the next timed scan is due (ms), 0: none
    readonly property real nextScan: akonadi && akonadiMinutes > 0 && lastScan > 0 ? lastScan + akonadiMinutes * 60000 : 0
    // "Scan now" of the settings page puts the time here
    readonly property real scanRequest: config ? Number(config.focusAkonadiScanRequest) || 0 : 0

    property bool busy: false
    // How the last import ended (outcome): "" (none yet), "ok", "nosources", "failed"
    property string outcome: ""
    // ({ added, completed, renamed, redated, skipped, full }) of the last import
    property var result: ({ added: 0, completed: 0, renamed: 0, redated: 0, skipped: 0, full: false })
    // What was read: { files, todos (in the files), missing: [paths], unreadable,
    // askedFiles, akonadi: { ok, error, lists, todos, open } or null when KDE PIM was
    // not asked }
    property var read: ({ files: 0, todos: 0, missing: [], unreadable: 0, askedFiles: false, akonadi: null })
    property bool _askedFiles: false
    property bool _askedAkonadi: false
    property real _akonadiStartedAt: 0
    property real _filesStartedAt: 0
    // What has come back so far of the run that is on
    property var _fileOutput: null
    property var _pim: null

    // Reads the files and KDE PIM and puts the to-dos among the tasks; the outcome is in
    // `outcome`. With `what` "akonadi" only KDE PIM is read (its schedule); the calendar
    // files keep their own.
    function importNow(what) {
        if (busy || !ready) {
            return;
        }
        var files = what !== "akonadi" && sources.length > 0;
        var pim = akonadi;
        if (!files && !pim) {
            if (sources.length === 0 && !akonadi) {
                outcome = "nosources";
            }
            return;
        }
        busy = true;
        _askedFiles = files;
        _askedAkonadi = pim;
        _fileOutput = null;
        _pim = null;
        if (files) {
            _filesStartedAt = Date.now();
            source.connectSource(ICal.readCommand(sources, Usage.shellQuote));
        }
        if (pim) {
            _akonadiStartedAt = Date.now();
            reader.read();
        }
    }

    // Reads again what was not read within the last minute
    function refresh() {
        var now = Date.now();
        if (sources.length > 0 && now - _filesStartedAt > 60000) {
            importNow();
        } else if (akonadi && now - _akonadiStartedAt > 60000) {
            importNow("akonadi");
        }
    }

    // A timed scan is due, or the settings page asked for one
    function _checkSchedule() {
        if (!ready || !akonadi || busy) {
            return;
        }
        var now = Date.now();
        if (scanRequest > lastScan && scanRequest <= now) {
            importNow();
        } else if (akonadiMinutes > 0 && (now >= nextScan || lastScan > now)) {
            importNow("akonadi");
        }
    }

    function _done() {
        if ((_askedFiles && _fileOutput === null) || (_askedAkonadi && _pim === null)) {
            return;
        }
        var out = ICal.readOutput(_fileOutput || "", Transfer.decodeFromShell);
        if (_askedAkonadi) {
            ICal.addAkonadi(out, _pim);
        }
        read = { files: out.files, todos: out.fileTodos, missing: out.missing, unreadable: out.unreadable, askedFiles: _askedFiles, akonadi: out.akonadi };
        // Only a scan that saw every to-do can tell which ones are gone. Tasks imported
        // before their source was noted count as KDE PIM's while no file is read.
        var there = _askedAkonadi && out.akonadi.ok && out.akonadi.unread === 0 ? { uids: out.akonadi.uids, unknownToo: !engine.calendarEnabled } : null;
        var r = engine !== null ? engine.importTasks(out.items, there) : null;
        if (r === null) {
            outcome = "failed";
        } else {
            result = r;
            outcome = "ok";
        }
        if (_askedAkonadi) {
            lastScan = Date.now();
            lastError = out.akonadi.error;
            if (config) {
                config.focusAkonadiLastScan = String(lastScan);
                config.focusAkonadiLastError = lastError;
            }
        }
        busy = false;
    }

    function _restore() {
        if (config && lastScan === 0) {
            lastScan = Number(config.focusAkonadiLastScan) || 0;
            lastError = String(config.focusAkonadiLastError || "");
        }
    }

    onConfigChanged: _restore()
    Component.onCompleted: _restore()
    onScanRequestChanged: _checkSchedule()

    P5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (!calendar.busy) {
                return;
            }
            calendar._fileOutput = String(data["stdout"] || "");
            calendar._done();
        }
    }

    AkonadiReader {
        id: reader
        onFinished: pim => {
            if (!calendar.busy) {
                return;
            }
            calendar._pim = pim;
            calendar._done();
        }
    }

    // The calendar files, every so many minutes
    Timer {
        interval: Math.max(1, calendar.everyMinutes) * 60000
        running: calendar.ready && calendar.everyMinutes > 0 && calendar.sources.length > 0
        repeat: true
        onTriggered: calendar.importNow()
    }

    // The schedule of KDE PIM. It looks at the clock often, so that a scan that fell due
    // while the computer slept is made soon after.
    Timer {
        interval: 20000
        running: calendar.ready && calendar.akonadi
        repeat: true
        onTriggered: calendar._checkSchedule()
    }

    // After the widget starts (or KDE PIM is turned on), once: so a to-do that was added
    // meanwhile is there
    Timer {
        interval: 15000
        running: calendar.ready && (calendar.akonadi || (calendar.everyMinutes > 0 && calendar.sources.length > 0))
        repeat: false
        onTriggered: calendar.importNow()
    }

    onReadyChanged: {
        if (!ready) {
            outcome = "";
        }
    }
}
