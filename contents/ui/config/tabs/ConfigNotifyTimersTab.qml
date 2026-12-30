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

// Notifications > Timers: the limits of applications and categories.
ConfigGrid {
    id: tab

    // The Notifications page, which owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Events")
    }

    EventTable {
        configRoot: tab.configRoot
        events: [
        {
            id: "timerWarn",
            title: i18n("Almost out of time"),
            popup: "cfg_notifyTimerWarn",
            soundOn: "cfg_notifyTimerWarnSoundOn",
            sound: "cfg_notifyTimerWarnSound",
            message: "timerWarn",
            sample: tab.configRoot.timerSample,
            icon: "preferences-system-time"
        },
        {
            id: "timerOver",
            title: i18n("Limit reached"),
            popup: "cfg_notifyTimerOver",
            soundOn: "cfg_notifyTimerOverSoundOn",
            sound: "cfg_notifyTimerOverSound",
            message: "timerOver",
            sample: tab.configRoot.timerSample,
            icon: "preferences-system-time"
        }
        ]
    }

    FormRow {
        label: i18n("Warn before the end (minutes):")
        labelOnTop: true

        PlasmaComponents3.SpinBox {
            objectName: "timerWarnMinutes"
            from: 0
            to: 60
            value: tab.configRoot.cfg_timerWarnMinutes
            onValueModified: tab.configRoot.cfg_timerWarnMinutes = value
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("0 means no warning. The screen goal uses the same value.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    SectionHeader {
        title: i18n("Messages")
    }

    EventMessages {
        configRoot: tab.configRoot
        messages: [
            {
                key: "timerWarn",
                title: i18n("Almost out of time, daily limit:"),
                soundOn: "cfg_notifyTimerWarnSoundOn",
                sound: "cfg_notifyTimerWarnSound",
                sample: tab.configRoot.timerSample
            },
            {
                key: "timerWarnScheduled",
                title: i18n("Almost out of time, schedule:"),
                soundOn: "cfg_notifyTimerWarnSoundOn",
                sound: "cfg_notifyTimerWarnSound",
                sample: tab.configRoot.timerSample
            },
            {
                key: "timerOver",
                title: i18n("Limit reached, daily limit:"),
                soundOn: "cfg_notifyTimerOverSoundOn",
                sound: "cfg_notifyTimerOverSound",
                sample: tab.configRoot.timerSample
            },
            {
                key: "timerOverScheduled",
                title: i18n("Limit reached, schedule:"),
                soundOn: "cfg_notifyTimerOverSoundOn",
                sound: "cfg_notifyTimerOverSound",
                sample: tab.configRoot.timerSample
            }
        ]
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("In a message you can use {name} (the application, category or \"Screen time\"), {used} (time used today), {limit} (the limit or goal), {left} (time left) and {end} (the end time of a schedule). Leave a field empty to use the default.")
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.75
    }

    SectionHeader {
        title: i18n("Reset")
    }

    FormRow {
        label: i18n("Timers:")

        PlasmaComponents3.Button {
            text: i18n("Reset all to default")
            icon.name: "edit-undo"
            onClicked: tab.configRoot.resetTimers()
        }
    }
}
