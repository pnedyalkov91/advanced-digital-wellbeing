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
import "../../js/akonadi.js" as Akonadi
import "../../js/usage.js" as Usage

// Reads the to-dos of KDE PIM (Akonadi), one command after the other (see akonadi.js).
// Call read(); finished() then brings { ok, error, lists, texts, unread }. Used by the widget and
// by the settings page. It only reads.
Item {
    id: reader

    visible: false

    readonly property bool busy: _step !== ""

    signal finished(var pim)

    property string _step: ""
    property var _cfg: null
    property var _rows: []
    property var _commands: []
    property var _payloads: ({})

    function read() {
        if (busy) {
            return;
        }
        _rows = [];
        _payloads = ({});
        _commands = [];
        _run("config", Akonadi.configCommand());
    }

    function _run(step, command) {
        _step = step;
        watchdog.restart();
        source.connectSource(command);
    }

    function _end(error) {
        var found = error === "" ? Akonadi.collect(_rows, _payloads) : { texts: [], lists: 0, unread: 0 };
        watchdog.stop();
        _step = "";
        _rows = [];
        _payloads = ({});
        finished({ ok: error === "", error: error, lists: found.lists, texts: found.texts, unread: found.unread });
    }

    function _next(stdout) {
        if (_step === "config") {
            _cfg = Akonadi.parseConfig(stdout);
            if (_cfg === null) {
                _end("unreadable");
            } else {
                _run("query", Akonadi.queryCommand(_cfg, Usage.shellQuote));
            }
            return;
        }
        if (_step === "query") {
            var answer = Akonadi.parseRows(stdout);
            if (!answer.ok) {
                _end(answer.error);
                return;
            }
            _rows = answer.rows;
            _commands = Akonadi.payloadCommands(_rows, _cfg, Usage.shellQuote);
        } else {
            Akonadi.parsePayloads(stdout, _payloads);
        }
        if (_commands.length > 0) {
            _run("payload", _commands.shift());
        } else {
            _end("");
        }
    }

    P5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (reader.busy) {
                reader._next(String(data["stdout"] || ""));
            }
        }
    }

    // A command that never answers must not leave the reader busy for good
    Timer {
        id: watchdog
        interval: 60000
        onTriggered: {
            source.connectedSources = [];
            reader._end("unreadable");
        }
    }
}
