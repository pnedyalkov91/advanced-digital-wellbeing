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
import "../controls"
import "../../js/usage.js" as Usage

// General > General: the notifications switch and how time is counted.
ConfigGrid {
    id: tab

    // The General page, which owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Notifications")
    }

    FormRow {
        label: i18n("Notifications:")

        LabeledSwitch {
            objectName: "masterSwitch"
            text: checked ? i18n("On") : i18n("Off: no notification and no notification sound")
            checked: tab.configRoot.cfg_notificationsEnabled
            onToggled: tab.configRoot.cfg_notificationsEnabled = checked
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: Kirigami.MessageType.Information
        showCloseButton: true
        text: i18n("Which events notify you, their sounds and their messages are set on the Notifications page.")
    }

    SectionHeader {
        title: i18n("Counting")
    }

    FormRow {
        label: i18n("Count time for:")
        labelOnTop: true

        PlasmaComponents3.ComboBox {
            id: countBox
            readonly property var modes: [
                {
                    key: "focused",
                    text: i18n("The application in front")
                },
                {
                    key: "visible",
                    text: i18n("Every application with a visible window")
                },
                {
                    key: "audio",
                    text: i18n("The application in front, and any playing sound")
                },
                {
                    key: "all",
                    text: i18n("Every open application, even minimized")
                }
            ]
            model: modes
            textRole: "text"
            Layout.fillWidth: true
            currentIndex: Math.max(0, modes.findIndex(m => m.key === Usage.normalizeCountMode(tab.configRoot.cfg_countMode)))
            onActivated: index => tab.configRoot.cfg_countMode = modes[index].key
        }

        PlasmaComponents3.Label {
            visible: tab.configRoot.cfg_countMode !== "focused"
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Each of these applications is credited with the whole time, so the times of the applications can add up to more than the day's total. The total counts the time in which at least one of them was in use.")
            color: Kirigami.Theme.neutralTextColor
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }
    }

    FormRow {
        label: i18n("Check screen lock every (seconds):")

        PlasmaComponents3.SpinBox {
            objectName: "lockCheck"
            from: 2
            to: 60
            value: tab.configRoot.cfg_lockCheckSeconds
            onValueModified: tab.configRoot.cfg_lockCheckSeconds = value
        }
    }

    // The box forgets its binding once an entry is picked, so a value that changes
    // otherwise (an import) is set here
    Connections {
        target: tab.configRoot

        function onCfg_countModeChanged() {
            countBox.currentIndex = Math.max(0, countBox.modes.findIndex(m => m.key === Usage.normalizeCountMode(tab.configRoot.cfg_countMode)));
        }
    }
}
