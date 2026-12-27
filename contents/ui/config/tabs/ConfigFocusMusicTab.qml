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
import QtQuick.Dialogs
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../controls"

// Focus > Music: what can be played while you focus.
ConfigGrid {
    id: tab

    // The settings page (configFocus) that owns the cfg_ values
    required property var configRoot

    // ── Music ────────────────────────────────────────────────
    SectionHeader {
        title: i18n("Music")
    }

    FormRow {
        label: i18n("Music:")
        enabled: tab.configRoot.cfg_focusEnabled

        LabeledSwitch {
            text: checked ? i18n("On: the Timer page has a play button for your music") : i18n("Off: no music")
            checked: tab.configRoot.cfg_focusSoundsEnabled
            onToggled: tab.configRoot.cfg_focusSoundsEnabled = checked
        }
    }

    FormRow {
        label: i18n("With the timer:")
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusSoundsEnabled

        LabeledSwitch {
            text: i18n("Play while I focus")
            checked: tab.configRoot.cfg_focusSoundsWithTimer
            onToggled: tab.configRoot.cfg_focusSoundsWithTimer = checked
        }
    }

    FormRow {
        label: i18n("Play:")
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusSoundsEnabled

        PlasmaComponents3.ComboBox {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            Layout.fillWidth: true
            model: [i18n("The chosen sound again and again"), i18n("The whole list, one after the other")]
            currentIndex: tab.configRoot.cfg_focusSoundsAll ? 1 : 0
            onActivated: index => tab.configRoot.cfg_focusSoundsAll = index === 1
        }
    }

    FormRow {
        label: i18n("Sounds:")
        labelOnTop: true
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusSoundsEnabled

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                objectName: "noSounds"
                visible: tab.configRoot.libraryEntries.length === 0
                text: i18n("No music yet. The widget comes without any: add your own files below.")
                wrapMode: Text.WordWrap
                opacity: 0.75
                Layout.fillWidth: true
            }

            // The sounds that were added
            Repeater {
                model: tab.configRoot.libraryEntries

                RowLayout {
                    id: entryRow

                    required property var modelData
                    property bool editing: false
                    readonly property bool previewing: tab.configRoot.previewUrl === modelData.source

                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents3.RadioButton {
                        checked: tab.configRoot.effectiveSelected === entryRow.modelData.id
                        onClicked: tab.configRoot.cfg_focusSoundsSelected = entryRow.modelData.id
                        visible: !entryRow.editing
                        Layout.fillWidth: true
                        text: entryRow.modelData.title + (entryRow.modelData.online ? " · " + i18n("internet") : "")
                    }

                    PlasmaComponents3.TextField {
                        id: renameField
                        visible: entryRow.editing
                        Layout.fillWidth: true
                        text: entryRow.modelData.title
                        maximumLength: 120
                        onAccepted: {
                            tab.configRoot.renameSoundEntry(entryRow.modelData.id, text);
                            entryRow.editing = false;
                        }
                        Keys.onEscapePressed: entryRow.editing = false
                    }

                    PlasmaComponents3.ToolButton {
                        icon.name: entryRow.previewing ? "media-playback-stop" : "media-playback-start"
                        enabled: !entryRow.modelData.online || tab.configRoot.cfg_focusSoundsOnline
                        onClicked: tab.configRoot.preview(entryRow.modelData.source)
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.text: entryRow.previewing ? i18n("Stop") : i18n("Hear it")
                    }

                    PlasmaComponents3.ToolButton {
                        icon.name: entryRow.editing ? "dialog-ok" : "edit-rename"
                        onClicked: {
                            if (entryRow.editing) {
                                renameField.accepted();
                            } else {
                                entryRow.editing = true;
                                renameField.forceActiveFocus();
                            }
                        }
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.text: i18n("Rename")
                    }

                    PlasmaComponents3.ToolButton {
                        icon.name: "list-remove"
                        onClicked: tab.configRoot.removeSoundEntry(entryRow.modelData.id)
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.text: i18n("Remove from the list (the file is not touched)")
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true

                PlasmaComponents3.Button {
                    text: i18n("Add files…")
                    icon.name: "list-add"
                    onClicked: soundFilesDialog.open()
                }

                PlasmaComponents3.Button {
                    visible: tab.configRoot.soundCount > 0
                    text: i18n("Empty my list…")
                    icon.name: "edit-delete"
                    onClicked: deleteSoundsMessage.visible = true
                }

                PlasmaComponents3.BusyIndicator {
                    visible: tab.configRoot.checkingFiles
                    running: visible
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                }
            }

            // Files that cannot be added or played
            ProblemMessage {
                objectName: "soundProblem"
                problem: tab.configRoot.soundProblem
            }
        }
    }

    // The switch and the fields that it unlocks, together. The fields are always
    // there, and read-only while addresses are not allowed.
    FormRow {
        label: i18n("Internet addresses:")
        labelOnTop: true
        enabled: tab.configRoot.cfg_focusEnabled && tab.configRoot.cfg_focusSoundsEnabled

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            LabeledSwitch {
                text: checked ? i18n("Allowed: you can add the address of a stream") : i18n("Not allowed: only files on this computer")
                checked: tab.configRoot.cfg_focusSoundsOnline
                onToggled: tab.configRoot.cfg_focusSoundsOnline = checked
            }

            PlasmaComponents3.TextField {
                id: addressField
                objectName: "addressField"
                Layout.fillWidth: true
                readOnly: !tab.configRoot.cfg_focusSoundsOnline
                opacity: readOnly ? 0.6 : 1
                placeholderText: i18n("https://… address of a stream or of an audio file")
            }

            RowLayout {
                Layout.fillWidth: true

                PlasmaComponents3.TextField {
                    id: addressName
                    objectName: "addressName"
                    Layout.fillWidth: true
                    readOnly: !tab.configRoot.cfg_focusSoundsOnline
                    opacity: readOnly ? 0.6 : 1
                    placeholderText: i18n("Name")
                    maximumLength: 120
                }

                PlasmaComponents3.Button {
                    text: i18n("Add address")
                    icon.name: "list-add"
                    enabled: tab.configRoot.cfg_focusSoundsOnline && addressField.text.trim() !== ""
                    onClicked: {
                        if (tab.configRoot.addSoundAddress(addressName.text, addressField.text)) {
                            addressField.text = "";
                            addressName.text = "";
                        }
                    }
                }
            }

            ProblemMessage {
                objectName: "addressProblem"
                problem: tab.configRoot.addressProblem
            }
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("The widget comes without music: add your own audio files. They are played from where they are and never copied. Nothing plays until you press play on the Timer page, or turn on “Play while I focus”, which starts the music with a focus session and pauses it when the session is paused, locked or over, or a break begins. Internet addresses are off by default, because playing one makes this computer connect to that server, which can see your IP address. Your list is not included in the backup. The volume is the one of Plasma: use the audio volume applet of the panel.")
    }

    Kirigami.InlineMessage {
        id: deleteSoundsMessage
        Layout.fillWidth: true
        visible: false
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("Your list of sounds will be emptied. The files on this computer are not touched.")
        actions: [
            Kirigami.Action {
                text: i18n("Empty the list")
                icon.name: "edit-delete"
                onTriggered: {
                    deleteSoundsMessage.visible = false;
                    tab.configRoot.deleteSounds();
                }
            }
        ]
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: tab.configRoot.resultText !== ""
        type: tab.configRoot.resultFailed ? Kirigami.MessageType.Error : Kirigami.MessageType.Positive
        text: tab.configRoot.resultText
    }

    FileDialog {
        id: soundFilesDialog
        title: i18n("Choose sounds")
        fileMode: FileDialog.OpenFiles
        nameFilters: [i18n("Audio files (*.ogg *.oga *.opus *.mp3 *.flac *.wav *.m4a *.aac *.wma *.aif *.aiff *.ape *.mka *.wv *.mpc *.webm)"), i18n("All files (*)")]
        onAccepted: tab.configRoot.pickSoundFiles(selectedFiles)
    }
}
