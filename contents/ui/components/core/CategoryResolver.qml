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
import org.kde.plasma.plasma5support as P5Support
import "../../js/usage.js" as Usage

// Finds the category of each recorded application from its .desktop file and
// hands the result to the store. Lookups are batched into one shell command
// (see Usage.categoryLookupCommand). Apps without a .desktop file stay
// uncategorised ("other") and are asked about again at the next start only.
Item {
    id: resolver
    visible: false

    // Injected
    property var store: null
    // False while the categories are not monitored: nothing is looked up
    property bool active: true

    // Keys already asked about in this session
    property var _asked: ({})
    property var _queue: []

    readonly property int batchSize: 40

    function want(appKey) {
        if (!active || !store || _asked[appKey] === true || appKey in store.categories) {
            return
        }
        _asked[appKey] = true
        _queue.push(appKey)
        batchTimer.restart()
    }

    // Apps recorded by earlier versions or sessions that have no category yet.
    function scan() {
        if (!store) {
            return
        }
        for (var day in store.records) {
            for (var key in store.records[day].apps) {
                want(key)
            }
        }
        for (var month in store.months) {
            for (var mkey in store.months[month].apps) {
                want(mkey)
            }
        }
    }

    // Turned on again: the applications seen meanwhile get their category
    onActiveChanged: {
        if (active) {
            scan()
        }
    }

    Connections {
        target: resolver.store
        function onAppSeen(appKey) {
            resolver.want(appKey)
        }
        // Sibling start-up order is not defined, so scan both when this item
        // is complete and when the store says it has loaded.
        function onLoaded() {
            resolver.scan()
        }
    }

    // Waits briefly so apps seen together share one command.
    Timer {
        id: batchTimer
        interval: 800
        onTriggered: {
            var batch = resolver._queue.splice(0, resolver.batchSize)
            var command = Usage.categoryLookupCommand(batch)
            if (command !== "") {
                source.connectSource(command)
            }
            if (resolver._queue.length > 0) {
                batchTimer.restart()
            }
        }
    }

    P5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            if (resolver.store) {
                resolver.store.setCategories(Usage.parseCategoryOutput(data["stdout"] || ""))
            }
        }
    }

    Component.onCompleted: scan()
}
