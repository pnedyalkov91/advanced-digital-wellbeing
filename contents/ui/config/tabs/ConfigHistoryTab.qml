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
import org.kde.plasma.plasmoid
import "../backup"
import "../controls"

// General > History and Backup: how long the history is kept, export and import.
ConfigGrid {
    id: tab

    // The General page, which owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("History")
    }

    FormRow {
        label: i18n("Keep history for:")

        PlasmaComponents3.ComboBox {
            id: retentionBox
            model: tab.configRoot.retentionChoices
            textRole: "text"
            Layout.fillWidth: true
            currentIndex: Math.max(0, tab.configRoot.retentionChoices.findIndex(c => c.months === tab.configRoot.cfg_retentionMonths))
            onActivated: index => tab.configRoot.cfg_retentionMonths = tab.configRoot.retentionChoices[index].months
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: true
        type: tab.configRoot.shortRetention ? Kirigami.MessageType.Warning : Kirigami.MessageType.Information
        text: {
            if (tab.configRoot.shortRetention) {
                return i18n("Usage older than %1 is deleted for good, and the yearly reports can no longer go back further. Choose 5 years or more to keep a long history, or use Export below to keep a copy first.", tab.configRoot.retentionText(tab.configRoot.cfg_retentionMonths));
            }
            if (tab.configRoot.cfg_retentionMonths === 0) {
                return i18n("History is kept for ever: day by day for the last year, and as monthly totals before that. Monthly totals take very little space, so even a very long history stays small.");
            }
            return i18n("History is kept for %1: day by day for the last year, and as monthly totals before that. Monthly totals take very little space, so a long history stays small. Anything older than %1 is deleted for good; use Export below to keep a copy.", tab.configRoot.retentionText(tab.configRoot.cfg_retentionMonths));
        }
    }

    // Without the Qt module the history stays in the settings file, as it did before
    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: Plasmoid.configuration.storageMode === "config"
        type: Kirigami.MessageType.Warning
        text: i18n("The history is kept in the settings file of the widget, because the Qt module QtQuick.LocalStorage is not installed. Install it to keep the history in a database instead (see the README).")
    }

    SectionHeader {
        title: i18n("Backup")
    }

    BackupSection {
        // The settings of this page were replaced by the import: show the new values
        onSettingsImported: tab.configRoot.readConfiguration()
    }

    Connections {
        target: tab.configRoot

        function onCfg_retentionMonthsChanged() {
            // After the page has added a period of its own to the list
            Qt.callLater(function () {
                retentionBox.currentIndex = Math.max(0, tab.configRoot.retentionChoices.findIndex(c => c.months === tab.configRoot.cfg_retentionMonths));
            });
        }
    }
}
