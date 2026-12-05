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

// The rows of an application list (icon, name, time, bar), one under the other.
// It does not scroll by itself: it is a section of a page that scrolls as a whole.
//   apps: [{ key, name, secs, fraction }] as returned by Usage.appsForPeriod()
ColumnLayout {
    id: rows

    property var apps: []
    // The AppIconCatalog that knows the icons of the applications (null: use the ids)
    property var icons: null

    spacing: 0

    ListModel {
        id: appModel
    }

    // Updates the ListModel in place when the app order is unchanged, so the rows
    // are not rebuilt on every refresh; rebuilds it when apps appear, disappear or
    // change order.
    function syncModel() {
        var list = apps || []
        var same = list.length === appModel.count
        if (same) {
            for (var i = 0; i < list.length; i++) {
                if (appModel.get(i).appKey !== list[i].key) {
                    same = false
                    break
                }
            }
        }
        if (same) {
            for (var j = 0; j < list.length; j++) {
                appModel.setProperty(j, "secs", list[j].secs)
                appModel.setProperty(j, "fraction", list[j].fraction)
            }
            return
        }
        appModel.clear()
        for (var n = 0; n < list.length; n++) {
            appModel.append({
                appKey: list[n].key,
                appName: list[n].name,
                secs: list[n].secs,
                fraction: list[n].fraction
            })
        }
    }

    onAppsChanged: syncModel()
    Component.onCompleted: syncModel()

    Repeater {
        model: appModel

        delegate: AppUsageDelegate {
            icons: rows.icons
            Layout.fillWidth: true
        }
    }
}
