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

// The table of the Notifications page: for each event a popup switch, a sound switch,
// the sound, and a button that tries the two out.
//
// An event: { id, title, popup, soundOn, sound, message, sample, icon }, where popup,
// soundOn and sound are the names of cfg_ values of the page.
ColumnLayout {
    id: table

    // The Notifications page, which owns the cfg_ values and does the testing
    required property var configRoot
    property var events: []
    // Off when a switch of the tab turns all its sounds off
    property bool soundsAllowed: true

    readonly property bool popupsAllowed: configRoot.notificationsOn
    readonly property bool narrow: width < Kirigami.Units.gridUnit * 36

    // Column widths, shared by the header and the rows
    readonly property real eventWidth: Kirigami.Units.gridUnit * (narrow ? 6 : 8)
    // The heading stays on one line
    readonly property real popupWidth: Math.ceil(popupHeading.implicitWidth)
    readonly property real soundWidth: Kirigami.Units.gridUnit * (narrow ? 3 : 4)
    readonly property real buttonWidth: Kirigami.Units.gridUnit * 2

    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing

        Item {
            Layout.preferredWidth: table.eventWidth
        }
        PlasmaComponents3.Label {
            id: popupHeading
            objectName: "popupHeading"
            Layout.preferredWidth: table.popupWidth
            Layout.minimumWidth: table.popupWidth
            text: i18n("Notification popup")
            font.bold: true
        }
        PlasmaComponents3.Label {
            Layout.preferredWidth: table.soundWidth
            text: i18n("Sound")
            font.bold: true
        }
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: i18n("Notification sound")
            elide: Text.ElideRight
            font.bold: true
        }
        Item {
            Layout.preferredWidth: table.buttonWidth
        }
    }

    Repeater {
        model: table.events

        RowLayout {
            id: row

            required property var modelData
            readonly property string sound: table.configRoot[modelData.sound]
            // "" is "no sound" from before there was a switch for it
            readonly property bool soundOn: table.configRoot[modelData.soundOn] && sound !== ""
            readonly property string fallback: table.configRoot[modelData.sound + "Default"]
            // What a test would do now
            readonly property bool showsPopup: table.popupsAllowed && table.configRoot[modelData.popup]
            readonly property bool rings: table.configRoot.notificationsOn && table.soundsAllowed && soundOn
            readonly property bool testing: table.configRoot.testTag === modelData.id && table.configRoot.testPlaying

            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            PlasmaComponents3.Label {
                Layout.preferredWidth: table.eventWidth
                Layout.maximumWidth: table.eventWidth
                text: row.modelData.title
                wrapMode: Text.WordWrap
            }

            Item {
                Layout.preferredWidth: table.popupWidth
                implicitHeight: popupSwitch.implicitHeight

                PlasmaComponents3.Switch {
                    id: popupSwitch
                    objectName: row.modelData.id + "Popup"
                    enabled: table.popupsAllowed
                    checked: table.configRoot[row.modelData.popup]
                    onToggled: table.configRoot[row.modelData.popup] = checked
                    Accessible.name: i18n("Notification popup: %1", row.modelData.title)
                }
            }

            Item {
                Layout.preferredWidth: table.soundWidth
                implicitHeight: soundSwitch.implicitHeight

                PlasmaComponents3.Switch {
                    id: soundSwitch
                    objectName: row.modelData.id + "Sound"
                    enabled: table.configRoot.notificationsOn && table.soundsAllowed
                    checked: row.soundOn
                    onToggled: {
                        table.configRoot[row.modelData.soundOn] = checked;
                        if (checked && row.sound === "") {
                            table.configRoot[row.modelData.sound] = row.fallback;
                        }
                    }
                    Accessible.name: i18n("Sound: %1", row.modelData.title)
                }
            }

            AlarmSoundBox {
                Layout.fillWidth: true
                enabled: row.rings
                catalog: table.configRoot.catalog
                value: row.sound !== "" ? row.sound : row.fallback
                onPicked: v => table.configRoot.pickSound(row.modelData.sound, v)
            }

            PlasmaComponents3.ToolButton {
                objectName: row.modelData.id + "Test"
                Layout.preferredWidth: table.buttonWidth
                icon.name: row.testing ? "media-playback-stop" : "media-playback-start"
                enabled: row.showsPopup || row.rings
                onClicked: table.configRoot.test(row.modelData)
                Accessible.name: i18n("Test: %1", row.modelData.title)
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.text: row.testing ? i18n("Stop the sound") : row.showsPopup && row.rings ? i18n("Test: show the notification and play the sound") : row.showsPopup ? i18n("Test: show the notification without sound") : i18n("Test: play the sound without a notification")
            }
        }
    }

    ProblemMessage {
        problem: table.configRoot.soundProblem
    }
}
