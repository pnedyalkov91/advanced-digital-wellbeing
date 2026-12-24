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
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../sections"

// The Sounds sub-tab of the Focus tab: your own music while you focus. Files from this
// computer, and internet addresses if they are allowed in the Focus settings. Nothing is
// played or fetched until you press play.
// `engine` is the FocusEngine, `sounds` the FocusSounds that plays.
ColumnLayout {
    id: page

    property var engine: null
    property var sounds: null
    property var config: null

    // What the last try to add something said
    property string notice: ""
    property int noticeType: Kirigami.MessageType.Information

    readonly property bool available: engine !== null && engine.soundsAvailable
    readonly property bool canAddAddress: engine !== null && engine.soundsOnline

    function addAddress() {
        var answer = engine.addSound(nameField.text, addressField.text, true);
        if (answer === "ok") {
            nameField.text = "";
            addressField.text = "";
            notice = "";
        } else {
            noticeType = Kirigami.MessageType.Warning;
            notice = answer === "invalid" ? i18n("That is not an internet address. It has to start with http:// or https://") : answer === "limit" ? i18n("There are already %1 sounds, the most that can be kept.", engine.maxSounds) : i18n("The address could not be added.");
        }
    }

    Connections {
        target: page.sounds
        enabled: page.sounds !== null

        function onFilesAdded(added, refused) {
            if (refused === "") {
                page.notice = "";
            } else {
                page.noticeType = Kirigami.MessageType.Warning;
                page.notice = refused === "limit" ? i18n("The list is full (%1 sounds); not every file was added.", page.engine.maxSounds) : i18n("Some of the files could not be added.");
            }
        }
    }

    spacing: Kirigami.Units.largeSpacing

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: page.engine !== null && !page.engine.soundsAvailable
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("The list of sounds is kept in the focus database, and it is not available, so sounds cannot be used now.")
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: page.sounds !== null && !page.sounds.playerAvailable
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("Sound needs the Qt Multimedia module, which is not installed on this computer (on many distributions the package is called qt6-multimedia). The list can be edited, but nothing can be played.")
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("Your own music while you focus. Add audio files from this computer; the widget comes with no music and plays nothing until you press play. Internet streams are available only if you turn them on in the Focus settings.")
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: page.sounds !== null && page.sounds.error !== ""
        type: Kirigami.MessageType.Error
        showCloseButton: true
        text: page.sounds ? i18n("Could not play: %1", page.sounds.error) : ""
        onVisibleChanged: {
            // Closing the message clears the error, so the next one shows again
            if (!visible && page.sounds) {
                page.sounds.error = "";
            }
        }
    }

    // ── Now playing ──────────────────────────────────────────────
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: page.available && page.sounds !== null && page.sounds.playerAvailable

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.bold: true
            text: page.sounds && page.sounds.current !== null ? page.sounds.current.title : i18n("Nothing is playing")
            opacity: page.sounds && page.sounds.current !== null ? 1 : 0.65
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.ToolButton {
                icon.name: "media-skip-backward"
                enabled: page.sounds !== null && page.sounds.playlist.length > 1
                onClicked: page.sounds.skip(-1)
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.text: i18n("Previous")
            }

            PlasmaComponents3.Button {
                icon.name: page.sounds && page.sounds.playing ? "media-playback-pause" : "media-playback-start"
                text: page.sounds && page.sounds.playing ? i18n("Pause") : i18n("Play")
                enabled: page.sounds !== null && page.sounds.playlist.length > 0
                onClicked: page.sounds.toggle()
            }

            PlasmaComponents3.ToolButton {
                icon.name: "media-skip-forward"
                enabled: page.sounds !== null && page.sounds.playlist.length > 1
                onClicked: page.sounds.skip(1)
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.text: i18n("Next")
            }

            PlasmaComponents3.ToolButton {
                icon.name: "media-playback-stop"
                enabled: page.sounds !== null && (page.sounds.playing || page.sounds.paused)
                onClicked: page.sounds.stop()
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.text: i18n("Stop")
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: page.sounds && page.sounds.volume === 0 ? "audio-volume-muted" : "audio-volume-high"
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaComponents3.Slider {
                id: volumeSlider
                Layout.fillWidth: true
                from: 0
                to: 100
                stepSize: 1
                value: page.sounds ? page.sounds.volume : 60
                onMoved: page.sounds.setVolume(value)
            }

            PlasmaComponents3.Label {
                text: i18n("%1%", Math.round(volumeSlider.value))
                horizontalAlignment: Text.AlignRight
                Layout.minimumWidth: Kirigami.Units.gridUnit * 2
            }
        }

        PlasmaComponents3.CheckBox {
            Layout.alignment: Qt.AlignHCenter
            text: i18n("Play while I focus")
            checked: page.sounds !== null && page.sounds.withTimer
            onToggled: {
                if (page.config) {
                    page.config.focusSoundsWithTimer = checked;
                }
            }
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.text: i18n("Starts with a focus session and pauses when it is paused, locked or over, or a break begins. Music you started by hand is left alone.")
        }
    }

    // ── Add ──────────────────────────────────────────────────────
    GroupHeader {
        title: page.engine ? i18n("Playlist (%1)", page.engine.sounds.length) : ""
        visible: page.available
        Layout.fillWidth: true
    }

    RowLayout {
        Layout.fillWidth: true
        visible: page.available
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Button {
            text: i18n("Add files…")
            icon.name: "list-add"
            onClicked: page.sounds.openPicker()
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: page.available && page.canAddAddress
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.TextField {
            id: addressField
            Layout.fillWidth: true
            placeholderText: i18n("Internet address, for example https://…")
            maximumLength: 2000
            onAccepted: page.addAddress()
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.TextField {
                id: nameField
                Layout.fillWidth: true
                placeholderText: i18n("Name (optional)")
                maximumLength: page.engine ? page.engine.maxTitle : 120
                onAccepted: page.addAddress()
            }

            PlasmaComponents3.Button {
                text: i18n("Add address")
                icon.name: "list-add"
                enabled: addressField.text.trim() !== ""
                onClicked: page.addAddress()
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: true
            type: Kirigami.MessageType.Information
            showCloseButton: true
            text: i18n("When an internet address plays, this computer connects to that server, which can see your IP address. Only the addresses you add here are used.")
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: page.notice !== ""
        type: page.noticeType
        showCloseButton: true
        text: page.notice
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: page.engine ? page.engine.sounds : []

            FocusSoundRow {
                required property var modelData
                sound: modelData
                sounds: page.sounds
                engine: page.engine
            }
        }
    }

    PlasmaComponents3.Label {
        visible: page.available && page.engine.sounds.length === 0
        text: i18n("The list is empty. Add some audio files to listen to while you focus.")
        opacity: 0.65
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth: true
    }
}
