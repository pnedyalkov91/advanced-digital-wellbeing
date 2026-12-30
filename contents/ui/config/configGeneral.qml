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
import org.kde.kcmutils as KCM
import "controls"
import org.kde.plasma.plasmoid
import "tabs"
import "../js/looks.js" as Looks

// "General" settings page, in three tabs:
//   General             the notifications switch, how time is counted
//   Monitoring          what is recorded, excluded applications
//   History and Backup  how long the history is kept, export and import
//
// The page owns every cfg_ value (the settings dialog reads and writes them by name on
// this item); the tabs get this item as `configRoot`.

KCM.SimpleKCM {
    id: page

    property bool cfg_notificationsEnabled: true
    property string cfg_countMode: "focused"
    // Months of history to keep; 0 = for ever
    property int cfg_retentionMonths: 120
    property int cfg_lockCheckSeconds: 10
    // What is recorded, and the applications that are left out
    property bool cfg_monitorScreenTime: true
    property bool cfg_monitorApps: true
    property bool cfg_monitorCategories: true
    property string cfg_excludedApps: ""

    property bool cfg_notificationsEnabledDefault: true
    property string cfg_countModeDefault: "focused"
    property int cfg_retentionMonthsDefault: 120
    property int cfg_lockCheckSecondsDefault: 10
    property bool cfg_monitorScreenTimeDefault: true
    property bool cfg_monitorAppsDefault: true
    property bool cfg_monitorCategoriesDefault: true
    property string cfg_excludedAppsDefault: ""

    // The applications left out: [{ key, name }]
    readonly property var excluded: Looks.parseExcluded(cfg_excludedApps)
    // Applications seen so far (the widget writes them for this dialog), for the picker
    readonly property var knownApps: {
        try {
            var list = JSON.parse(Plasmoid.configuration.knownApps);
            return Array.isArray(list) ? list : [];
        } catch (e) {
            return [];
        }
    }
    readonly property bool anythingOff: !cfg_monitorScreenTime || !cfg_monitorApps || !cfg_monitorCategories

    // The periods to choose from, in months (0 = for ever, listed last). A value that
    // is none of them (an older version allowed any number of months) stays in the list.
    readonly property var retentionPresets: [12, 24, 36, 60, 120, 240]
    property int customRetention: -1
    onCfg_retentionMonthsChanged: {
        if (cfg_retentionMonths > 0 && retentionPresets.indexOf(cfg_retentionMonths) < 0) {
            customRetention = cfg_retentionMonths;
        }
    }

    function retentionText(months) {
        if (months === 0) {
            return i18n("Forever");
        }
        return months % 12 === 0 ? i18np("%1 year", "%1 years", months / 12) : i18np("%1 month", "%1 months", months);
    }

    readonly property var retentionChoices: {
        var list = retentionPresets.slice();
        if (customRetention > 0 && list.indexOf(customRetention) < 0) {
            list.push(customRetention);
            list.sort(function (a, b) {
                return a - b;
            });
        }
        list.push(0);
        return list.map(function (months) {
            return {
                months: months,
                text: retentionText(months)
            };
        });
    }

    // Less than five years cuts off the yearly overview, so it gets a warning
    readonly property bool shortRetention: cfg_retentionMonths > 0 && cfg_retentionMonths < 60

    // Every value of this page again from the stored settings (after an import)
    function readConfiguration() {
        var cfg = Plasmoid.configuration;
        cfg_notificationsEnabled = cfg.notificationsEnabled;
        cfg_countMode = cfg.countMode;
        cfg_retentionMonths = cfg.retentionMonths;
        cfg_lockCheckSeconds = cfg.lockCheckSeconds;
        cfg_monitorScreenTime = cfg.monitorScreenTime;
        cfg_monitorApps = cfg.monitorApps;
        cfg_monitorCategories = cfg.monitorCategories;
        cfg_excludedApps = cfg.excludedApps;
    }

    header: PlasmaComponents3.TabBar {
        id: tabBar
        objectName: "generalTabs"

        PlasmaComponents3.TabButton {
            icon.name: "configure"
            text: i18n("General")
        }
        PlasmaComponents3.TabButton {
            icon.name: "utilities-system-monitor"
            text: i18n("Monitoring")
        }
        PlasmaComponents3.TabButton {
            icon.name: "view-history"
            text: i18n("History and Backup")
        }
    }

    ColumnLayout {
        width: page.availableWidth
        spacing: Kirigami.Units.largeSpacing

        RestartNotice {
            Layout.fillWidth: true
            settingsPage: page
            configuration: Plasmoid.configuration
        }

        ConfigGeneralTab {
            visible: tabBar.currentIndex === 0
            configRoot: page
        }

        ConfigMonitoringTab {
            visible: tabBar.currentIndex === 1
            configRoot: page
        }

        ConfigHistoryTab {
            visible: tabBar.currentIndex === 2
            configRoot: page
        }
    }
}
