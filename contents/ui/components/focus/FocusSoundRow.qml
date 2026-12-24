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
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// One sound of the playlist: play it, its name (the pencil or a double-click changes it),
// where it comes from, and delete. `sound` is { id, title, source, online };
// `sounds` the FocusSounds and `engine` the FocusEngine.
Rectangle {
    id: row

    required property var sound
    property var sounds: null
    property var engine: null

    property bool editing: false
    readonly property bool chosen: sounds !== null && sounds.currentId === sound.id
    readonly property bool playingNow: chosen && sounds.playing
    // An internet address while internet addresses are not allowed
    readonly property bool blocked: sounds !== null && !sounds.canPlay(sound)

    Layout.fillWidth: true
    implicitHeight: content.implicitHeight + Kirigami.Units.smallSpacing * 2
    radius: Kirigami.Units.smallSpacing
    color: chosen ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14) : "transparent"
    border.width: chosen ? 1 : 0
    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.6)

    function startEditing() {
        editing = true;
        editor.text = sound.title;
        editor.forceActiveFocus();
        editor.selectAll();
    }

    function finishEditing(save) {
        if (!editing) {
            return;
        }
        editing = false;
        if (save && editor.text.trim() !== "" && editor.text.trim() !== sound.title) {
            engine.renameSound(sound.id, editor.text);
        }
    }

    RowLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: Kirigami.Units.smallSpacing
            rightMargin: Kirigami.Units.smallSpacing
        }
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.ToolButton {
            enabled: !row.blocked && row.sounds !== null && row.sounds.playerAvailable
            icon.name: row.playingNow ? "media-playback-pause" : "media-playback-start"
            onClicked: row.chosen ? row.sounds.toggle() : row.sounds.play(row.sound.id)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PlasmaComponents3.Label {
                visible: !row.editing
                Layout.fillWidth: true
                text: row.sound.title
                elide: Text.ElideRight
                opacity: row.blocked ? 0.55 : 1

                MouseArea {
                    anchors.fill: parent
                    onDoubleClicked: row.startEditing()
                }
            }

            PlasmaComponents3.TextField {
                id: editor
                visible: row.editing
                Layout.fillWidth: true
                maximumLength: row.engine ? row.engine.maxTitle : 120
                onAccepted: row.finishEditing(true)
                Keys.onEscapePressed: row.finishEditing(false)
                onActiveFocusChanged: {
                    if (!activeFocus) {
                        row.finishEditing(true);
                    }
                }
            }

            PlasmaComponents3.Label {
                visible: !row.editing
                Layout.fillWidth: true
                text: row.blocked ? i18n("Internet address: turned off in the Focus settings") : row.sound.online ? i18n("Internet stream") : i18n("File on this computer")
                elide: Text.ElideRight
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.65
            }
        }

        PlasmaComponents3.ToolButton {
            visible: !row.editing
            icon.name: "document-edit"
            onClicked: row.startEditing()
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.text: i18n("Change the name")
        }

        PlasmaComponents3.ToolButton {
            icon.name: "edit-delete"
            onClicked: row.engine.deleteSound(row.sound.id)
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.text: i18n("Remove from the list (the file is not deleted)")
        }
    }
}
