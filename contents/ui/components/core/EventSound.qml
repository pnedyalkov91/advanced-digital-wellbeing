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

// Plays one short sound, for a notification or a test of it. A sound of the system that
// is not installed is replaced by the next candidate (see FocusSoundCatalog). The sound
// is cut off after 15 seconds. The Qt module QtMultimedia is loaded apart, so that without
// it there is only no sound.
Item {
    id: sound

    visible: false

    readonly property bool available: loader.status === Loader.Ready
    readonly property bool playing: loader.item ? loader.item.playing : false

    // Why the last sound did not play ("" when it did)
    property string error: ""

    // What is tried next when the address that was started cannot be played
    property var _next: []

    FocusSoundCatalog {
        id: catalog
    }

    // Plays what `setting` stands for ("system:bell", a file:// address,
    // "" for none). False when there is nothing to play it with or nothing to play.
    function play(setting) {
        var list = catalog.alarmCandidates(setting);
        if (list.length === 0 || !available) {
            return false;
        }
        error = "";
        _start(list);
        return true;
    }

    function _start(list) {
        _next = list.slice(1);
        loader.item.halt();
        loader.item.loop = false;
        loader.item.start(list[0]);
        cut.restart();
    }

    function _failed(message) {
        if (_next.length > 0) {
            _start(_next);
        } else {
            error = message;
        }
    }

    function stop() {
        cut.stop();
        _next = [];
        if (loader.item) {
            loader.item.halt();
        }
    }

    Timer {
        id: cut
        interval: 15000
        onTriggered: sound.stop()
    }

    Loader {
        id: loader
        source: "FocusPlayer.qml"
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("DigitalWellbeing: no notification sounds, the Qt module QtMultimedia is not available");
            }
        }
    }

    Connections {
        target: loader.item
        enabled: loader.item !== null

        function onFailed(message) {
            // Later, not from inside the player's own error signal
            Qt.callLater(sound._failed, message);
        }
    }

    Component.onDestruction: stop()
}
