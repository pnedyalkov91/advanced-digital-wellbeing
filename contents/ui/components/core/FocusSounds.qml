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

// The music of the Focus tab: the sounds that come with the widget and those the person
// added in the Focus settings (kept by the FocusEngine), and what is playing. The
// settings say which one is played, or that the whole list is. There is one of these in
// main.qml, so the sound goes on when the popup is closed.
//
// Nothing is played, and nothing is fetched, until the person presses play (or turns on
// "Play while I focus"). Internet addresses are played only when they are allowed in the
// Focus settings, which is off by default.
Item {
    id: sounds

    // The FocusEngine (the sounds that were added, the timer) and Plasmoid.configuration
    property var engine: null
    property var config: null

    FocusSoundCatalog {
        id: catalog
    }

    // Every sound that can be chosen: the ones that come with the widget, then the person's
    readonly property var library: catalog.musicEntries.concat(engine ? engine.sounds : [])

    // The playlist is played from the one chosen or the first
    property int currentId: 0
    // Why the last try to play did not work ("" when it did)
    property string error: ""

    // Qt Multimedia is there (otherwise there is no sound at all)
    readonly property bool playerAvailable: playerLoader.status === Loader.Ready
    readonly property bool playing: playerLoader.item ? playerLoader.item.playing : false
    readonly property bool paused: playerLoader.item ? playerLoader.item.paused : false
    readonly property bool withTimer: config ? config.focusSoundsWithTimer === true : false

    // What can be played now: the sounds without the internet addresses that are not allowed
    readonly property var playable: library.filter(s => sounds.canPlay(s))
    // The whole list is played, one after the other, instead of one sound again and again
    readonly property bool playAll: config ? config.focusSoundsAll === true : false
    // The sound that the settings chose (the first one when none or a gone one is chosen)
    readonly property var selected: {
        var id = config ? Number(config.focusSoundsSelected) || 0 : 0;
        for (var i = 0; i < playable.length; i++) {
            if (playable[i].id === id) {
                return playable[i];
            }
        }
        return playable.length > 0 ? playable[0] : null;
    }
    // What is played, in this order: the chosen sound, or the whole list
    readonly property var playlist: playAll ? playable : (selected !== null ? [selected] : [])
    // The sound that is playing or paused, or null
    readonly property var current: _lookup(currentId)

    function canPlay(sound) {
        return engine !== null && engine.soundsEnabled && (!sound.online || engine.soundsOnline);
    }

    // Plays a sound of the list from its start
    function play(id) {
        var sound = _lookup(id);
        if (sound !== null && canPlay(sound) && playerLoader.item) {
            _byTimer = false;
            error = "";
            currentId = id;
            playerLoader.item.loop = playlist.length === 1;
            playerLoader.item.start(sound.source);
            _requested = true;
            return true;
        }
        return false;
    }

    // Play or pause, by hand
    function toggle() {
        _byTimer = false;
        if (_requested) {
            playerLoader.item.pause();
            _requested = false;
        } else if (paused) {
            playerLoader.item.resume();
            _requested = true;
        } else if (current !== null && canPlay(current)) {
            play(current.id);
        } else if (playlist.length > 0) {
            play(playlist[0].id);
        }
    }

    function pause() {
        if (_requested) {
            playerLoader.item.pause();
            _requested = false;
        }
    }

    function stop() {
        _byTimer = false;
        _requested = false;
        if (playerLoader.item) {
            playerLoader.item.halt();
        }
        currentId = 0;
    }

    // The next (1) or the previous (-1) sound of the playlist, round and round
    function skip(step) {
        _byTimer = false;
        var n = playlist.length;
        if (n === 0) {
            return;
        }
        var at = -1;
        for (var i = 0; i < n; i++) {
            if (playlist[i].id === currentId) {
                at = i;
            }
        }
        var to = at < 0 ? (step > 0 ? 0 : n - 1) : (at + step + n) % n;
        play(playlist[to].id);
    }

    // The sound with this id, or null; read from the list as it is now
    function _lookup(id) {
        // (not the `library` binding: it may not have caught up with a change of the list yet)
        var list = catalog.musicEntries.concat(engine ? engine.sounds : []);
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === id) {
                return list[i];
            }
        }
        return null;
    }

    // The sound that is chosen is gone or may not be played any more. (It looks the sound
    // up again: `current` may not have been updated yet when this runs.)
    function _check() {
        var chosen = _lookup(currentId);
        if (currentId !== 0 && (chosen === null || !canPlay(chosen))) {
            stop();
        }
        if (playerLoader.item) {
            playerLoader.item.loop = playlist.length === 1;
        }
    }

    // Another sound was chosen (in the settings or on the Timer page). If one is playing,
    // the chosen one takes over, for the same reason as the old one. If one is only
    // paused, it is let go, so that "play" (by hand or by the timer) starts the chosen one
    // instead of carrying on with the old one. The whole list goes on as it is.
    function _follow() {
        if (playAll || currentId === 0 || selected === null || selected.id === currentId) {
            return;
        }
        if (_requested) {
            var byTimer = _byTimer;
            play(selected.id);
            _byTimer = byTimer;
        } else {
            stop();
        }
    }

    // Chooses what is played: the sound with this id, or with 0 the whole list. Kept in
    // the settings, so it is the same choice as the one there.
    function choose(id) {
        if (!config) {
            return;
        }
        if (id === 0) {
            config.focusSoundsAll = true;
        } else {
            // (in this order: with the whole list still on, the first line changes nothing)
            config.focusSoundsSelected = id;
            config.focusSoundsAll = false;
        }
    }

    onSelectedChanged: _follow()

    onPlayAllChanged: {
        _follow();
        if (playerLoader.item) {
            playerLoader.item.loop = playlist.length === 1;
        }
    }

    // The music was started by the focus timer (not by hand)
    property bool _byTimer: false
    // Play was asked for and not undone by pause or stop. The player reports `playing` a
    // moment later, so decisions are made on this.
    property bool _requested: false
    // The timer was in a running focus session the last time it changed
    property bool _timerFocusing: false

    Connections {
        target: sounds.engine
        enabled: sounds.engine !== null

        function onSoundsChanged() {
            sounds._check();
        }

        function onSoundsOnlineChanged() {
            sounds._check();
        }

        function onSoundsEnabledChanged() {
            sounds._check();
        }

        // "Play while I focus": the music starts with a focus session and pauses when it
        // is paused, locked, ended, or a break begins. Music that was started by hand
        // is left alone.
        function onTimerChanged(phase, running) {
            var focusing = phase === "focus" && running;
            if (focusing === sounds._timerFocusing) {
                return;
            }
            sounds._timerFocusing = focusing;
            if (focusing) {
                if (sounds.withTimer && sounds.engine.soundsEnabled && sounds.playerAvailable && !sounds._requested) {
                    if (sounds.paused) {
                        playerLoader.item.resume();
                        sounds._requested = true;
                        sounds._byTimer = true;
                    } else if (sounds.playlist.length > 0) {
                        var again = sounds.current !== null && sounds.canPlay(sounds.current) && sounds.playlist.some(p => p.id === sounds.current.id) ? sounds.current.id : sounds.playlist[0].id;
                        sounds.play(again);
                        sounds._byTimer = true;
                    }
                }
            } else if (sounds._byTimer && sounds._requested) {
                playerLoader.item.pause();
                sounds._requested = false;
            }
        }
    }

    Loader {
        id: playerLoader
        source: "FocusPlayer.qml"
        asynchronous: false
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("DigitalWellbeing: no sound, the Qt module QtMultimedia is not available");
            }
        }
    }

    Connections {
        target: playerLoader.item
        enabled: playerLoader.item !== null

        function onEnded() {
            // The next one goes on for the same reason as this one
            var byTimer = sounds._byTimer;
            sounds.skip(1);
            sounds._byTimer = byTimer;
        }

        function onFailed(message) {
            sounds._requested = false;
            sounds.error = message;
        }
    }

    Component.onDestruction: {
        if (playerLoader.item) {
            playerLoader.item.halt();
        }
    }
}
