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

// "Do Not Disturb while I focus": holds back Plasma's notifications while a focus session
// runs. It follows the timer the same way as the music does.
//
// - It only ever sets Do Not Disturb that it set itself, and only when the person is not
//   in Do Not Disturb already (by hand, by a schedule, or by an application).
// - Do Not Disturb is set *until the planned end* of the session (a moment before it), so
//   it ends by itself even if the widget is gone, and the "session finished" notification
//   is not held back.
// - When the session is paused, stopped, locked or ends early, it is switched off at once,
//   unless the person changed it in the meantime: then it is left alone.
Item {
    id: quiet
    visible: false

    property var engine: null
    property var config: null

    // The feature is on in the settings, and the Focus module with it
    readonly property bool wanted: engine !== null && engine.moduleEnabled && config !== null && config.focusDoNotDisturb === true
    // The Plasma module is there
    readonly property bool available: loader.status === Loader.Ready && loader.item !== null
    // Do Not Disturb is on, set by this widget
    readonly property bool engaged: _mine > 0

    // How long before the planned end it stops, so the end message gets through (ms)
    readonly property int margin: 3000

    // The time (ms) this widget set, 0 when it set nothing
    property real _mine: 0
    // For how long Do Not Disturb is set in a session without an end (ms)
    readonly property int openEnded: 3600000

    // Moves the end on while such a session runs. It still ends by itself when the
    // widget is gone; when the person changed it, it is left alone.
    function extend() {
        if (_mine <= 0 || !available || _mine - Date.now() > openEnded / 2) {
            return;
        }
        if (loader.item.untilMs() !== _mine || !loader.item.busy()) {
            _mine = 0;
            return;
        }
        var until = Date.now() + openEnded;
        loader.item.setUntil(until);
        _mine = until;
    }

    Timer {
        interval: 60000
        repeat: true
        running: quiet.engaged && quiet.engine !== null && quiet.engine.flowSession
        onTriggered: quiet.extend()
    }

    Loader {
        id: loader
        source: "FocusDnd.qml"
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("DigitalWellbeing: no Do Not Disturb, the module org.kde.notificationmanager is not available");
            }
        }
    }

    // Asks for Do Not Disturb until the end of the running session
    function engage() {
        if (!wanted || !available) {
            return;
        }
        var item = loader.item;
        // A Flowmodoro session has no end: an hour at a time (see the Timer below)
        var until = engine.flowSession ? Date.now() + openEnded : engine.phaseState.endsAt - margin;
        if (_mine > 0) {
            // resumed: the end moved
            if (item.untilMs() === _mine || !item.busy()) {
                if (until > Date.now() + 2000) {
                    item.setUntil(until);
                    _mine = until;
                } else {
                    release();
                }
            } else {
                // the person changed it: it is theirs again
                _mine = 0;
            }
            return;
        }
        if (item.busy() || until <= Date.now() + 2000) {
            return;
        }
        item.setUntil(until);
        _mine = until;
    }

    // Takes back what this widget set, when it is still the same
    function release() {
        if (_mine <= 0) {
            return;
        }
        var mine = _mine;
        _mine = 0;
        if (available && loader.item.untilMs() === mine) {
            loader.item.clear();
        }
    }

    Connections {
        target: quiet.engine

        function onTimerChanged(phase, running) {
            if (phase === "focus" && running) {
                quiet.engage();
            } else {
                quiet.release();
            }
        }
    }

    onWantedChanged: {
        if (!wanted) {
            release();
        } else if (engine.phase === "focus" && engine.running) {
            engage();
        }
    }

    Component.onDestruction: release()
}
