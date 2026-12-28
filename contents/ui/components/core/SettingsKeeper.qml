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
import "../../js/transfer.js" as Transfer

// Keeps the settings across a removal of the widget: every change is copied to a
// database (SettingsBackend.qml), and a widget that is new (all settings at their
// defaults, never seen before) takes them from there.
//
// `restore()` runs once. Whatever reads settings once at startup (the usage store, the
// focus timer) calls it first, so the order in which they start does not matter.
Item {
    id: keeper
    visible: false

    property var config: null

    property bool _done: false
    property bool _ready: false
    property var _backend: null
    property string _written: ""
    // The text to keep; empty until restore() ran
    readonly property string snapshot: _ready && config ? JSON.stringify(Transfer.keptFromConfig(_read)) : ""

    Loader {
        id: loader
        asynchronous: false
    }

    Timer {
        id: saveTimer
        interval: 500
        onTriggered: keeper.save()
    }

    onSnapshotChanged: saveTimer.restart()

    function _read(key) {
        return config[key]
    }

    function restore() {
        if (_done || !config) {
            return
        }
        _done = true
        loader.source = "SettingsBackend.qml"
        _backend = loader.status === Loader.Ready ? loader.item : null
        var text = _backend !== null ? _backend.read() : null
        if (text === null) {
            return
        }
        if (config.settingsKept !== true) {
            var values = text !== "" && Transfer.untouched(_read) ? Transfer.restorable(text) : null
            if (values !== null) {
                for (var key in values) {
                    config[key] = values[key]
                }
            }
            config.settingsKept = true
        } else {
            // What another widget saved later stays until something is changed here
            _written = JSON.stringify(Transfer.keptFromConfig(_read))
            if (text === "") {
                _written = ""
            }
        }
        _ready = true
        save()
    }

    function save() {
        saveTimer.stop()
        if (snapshot !== "" && snapshot !== _written && _backend !== null && _backend.write(snapshot)) {
            _written = snapshot
        }
    }

    Component.onCompleted: restore()
    Component.onDestruction: save()
}
