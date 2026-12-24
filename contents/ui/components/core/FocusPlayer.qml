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

// The one place that needs the Qt module QtMultimedia: it plays one address at a time.
// FocusSounds.qml loads this through a Loader, so a computer without the module only
// loses the sound, not the widget.
Item {
    id: player

    // Repeat the one address when it ends (a playlist of one)
    property bool loop: false

    readonly property bool playing: media.playbackState === MediaPlayer.PlayingState
    readonly property bool paused: media.playbackState === MediaPlayer.PausedState

    // The address reached its end
    signal ended
    // It could not be played: `message` says why
    signal failed(string message)

    // Plays `url` from its start
    function start(url) {
        media.source = url;
        media.play();
    }

    function pause() {
        media.pause();
    }

    // Goes on with what was paused
    function resume() {
        media.play();
    }

    // Stops and lets go of the address (an internet stream is disconnected)
    function halt() {
        media.stop();
        media.source = "";
    }

    MediaPlayer {
        id: media
        loops: player.loop ? MediaPlayer.Infinite : 1
        audioOutput: AudioOutput {
            // Full volume of this stream: how loud it is, is up to the volume of the system
            // (in Plasma's audio applet this widget has its own slider under Applications)
            volume: 1.0
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia) {
                player.ended();
            }
        }
        onErrorOccurred: (error, errorString) => player.failed(errorString !== "" ? errorString : String(error))
    }

    Component.onDestruction: {
        media.stop();
        media.source = "";
    }
}
