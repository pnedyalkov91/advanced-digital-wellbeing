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

// The alarm: a short sound when a focus session or a break ends by itself (not when it is
// stopped or skipped). The person chooses the sounds in the Focus settings: one of those
// that come with the widget, a file of their own, or none. Only the widget that ends the
// phase plays it, so two widgets do not ring twice. The sound is cut off after 15 seconds.
Item {
    id: alarm

    visible: false

    property var engine: null
    property var config: null

    readonly property bool wanted: engine !== null && engine.moduleEnabled && config !== null && config.focusAlarmEnabled !== false
    readonly property bool available: loader.status === Loader.Ready
    readonly property bool playing: loader.item ? loader.item.playing : false

    // Why the last sound did not play ("" when it did)
    property string error: ""

    FocusSoundCatalog {
        id: catalog
    }

    // Plays what `setting` stands for ("builtin:bell", a file:// address, "" for none)
    function play(setting) {
        var url = catalog.alarmUrl(setting);
        if (url === "" || !available) {
            return false;
        }
        error = "";
        loader.item.loop = false;
        loader.item.start(url);
        cut.restart();
        return true;
    }

    function stop() {
        cut.stop();
        if (loader.item) {
            loader.item.halt();
        }
    }

    Connections {
        target: alarm.engine
        enabled: alarm.engine !== null

        // kind: "focus" (a session ended) or "break"
        function onPhaseEnded(kind) {
            if (alarm.wanted && alarm.config) {
                alarm.play(kind === "focus" ? alarm.config.focusAlarmFocusSound : alarm.config.focusAlarmBreakSound);
            }
        }
    }

    Timer {
        id: cut
        interval: 15000
        onTriggered: alarm.stop()
    }

    Loader {
        id: loader
        source: "FocusPlayer.qml"
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("DigitalWellbeing: no alarm sound, the Qt module QtMultimedia is not available");
            }
        }
    }

    Connections {
        target: loader.item
        enabled: loader.item !== null

        function onFailed(message) {
            alarm.error = message;
        }
    }

    Component.onDestruction: stop()
}
