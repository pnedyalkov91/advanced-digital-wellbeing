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
import QtMultimedia

// Finds out which files can be played here, by opening them one after the other without
// playing them. What can be played depends on the codecs of the computer, so the file
// name says nothing for certain. Loaded through a Loader (QtMultimedia may be missing).
Item {
    id: probe

    visible: false

    readonly property bool busy: _done !== null

    property var _queue: []
    property var _good: []
    property var _bad: []
    property var _done: null
    property string _url: ""

    // Looks at `urls` and then calls done(good, bad), two lists of addresses. One run
    // at a time: false when it is busy.
    function check(urls, done) {
        if (busy) {
            return false;
        }
        _queue = urls.slice();
        _good = [];
        _bad = [];
        _done = done;
        _next();
        return true;
    }

    function _next() {
        if (_queue.length === 0) {
            var done = _done;
            _done = null;
            _url = "";
            media.source = "";
            done(_good, _bad);
            return;
        }
        _url = _queue.shift();
        limit.restart();
        media.source = _url;
    }

    function _answer(playable) {
        if (_url === "") {
            return;
        }
        limit.stop();
        (playable ? _good : _bad).push(_url);
        _url = "";
        // Later, not from inside a signal of the player
        Qt.callLater(function () {
            media.source = "";
            probe._next();
        });
    }

    function _look() {
        if (_url === "") {
            return;
        }
        if (media.error !== MediaPlayer.NoError || media.mediaStatus === MediaPlayer.InvalidMedia) {
            _answer(false);
        } else if (media.mediaStatus === MediaPlayer.LoadedMedia || media.mediaStatus === MediaPlayer.BufferedMedia) {
            // A picture opens too, but it has no sound
            _answer(media.hasAudio);
        }
    }

    MediaPlayer {
        id: media
        onMediaStatusChanged: Qt.callLater(probe._look)
        onErrorOccurred: Qt.callLater(probe._look)
    }

    // A file that is slow to open (a network folder) is given the benefit of the doubt:
    // if it cannot be played after all, playing it says so
    Timer {
        id: limit
        interval: 5000
        onTriggered: probe._answer(true)
    }

    Component.onDestruction: media.source = ""
}
