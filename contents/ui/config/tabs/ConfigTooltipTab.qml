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

// Appearance > Tooltip: what the tooltip over the panel icon says.
ConfigGrid {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Tooltip")
    }

    FormRow {
        label: i18n("Tooltip:")

        LabeledSwitch {
            id: enabledSwitch
            text: checked ? i18n("Shown over the icon") : i18n("Disabled")
            checked: tab.configRoot.cfg_tooltipEnabled
            onToggled: tab.configRoot.cfg_tooltipEnabled = checked
        }
    }

    SectionHeader {
        title: i18n("Content")
        visible: enabledSwitch.checked
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Screen on, locked, off:")

        LabeledSwitch {
            text: checked ? i18n("Show how long the screen was on, locked and off today") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowScreen
            onToggled: tab.configRoot.cfg_tooltipShowScreen = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Screen goal:")

        LabeledSwitch {
            text: checked ? i18n("Show how far the goal is") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowGoal
            onToggled: tab.configRoot.cfg_tooltipShowGoal = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Timers:")

        LabeledSwitch {
            text: checked ? i18n("Show how far each timer is") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowTimers
            onToggled: tab.configRoot.cfg_tooltipShowTimers = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Focus timer:")

        LabeledSwitch {
            text: checked ? i18n("Show the phase and the time left while it runs") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowFocus
            onToggled: tab.configRoot.cfg_tooltipShowFocus = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Most used applications:")

        LabeledSwitch {
            id: topAppsSwitch
            text: checked ? i18n("Shown") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowTopApp
            onToggled: tab.configRoot.cfg_tooltipShowTopApp = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked && topAppsSwitch.checked
        label: i18n("How many (up to 5):")

        PlasmaComponents3.SpinBox {
            from: 1
            to: 5
            value: tab.configRoot.cfg_tooltipTopAppsCount
            onValueModified: tab.configRoot.cfg_tooltipTopAppsCount = value
        }
    }
}
