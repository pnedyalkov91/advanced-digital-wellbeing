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

// The applications installed on this computer, found from their .desktop files
// in the user's, the system's and the Flatpak and Snap folders (see
// Usage.installedAppsCommand). The list is read once, when it is first needed,
// by one shell command; it is not recorded anywhere.
//
// Used by the application picker of the timer editor, on the popup and on the
// settings page alike, so it has no dependency on the store.
Item {
    id: installed
    visible: false

    // [{ key, name, icon, exec }] sorted by name
    property var apps: []
    property bool loading: false
    property bool loaded: false

    function load() {
        if (loaded || loading) {
            return;
        }
        loading = true;
        scan.connectSource(Usage.installedAppsCommand());
    }

    // For picking up a launcher that was installed while the editor was open
    function reload() {
        loaded = false;
        load();
    }

    P5Support.DataSource {
        id: scan
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            installed.apps = Usage.parseInstalledApps(data["stdout"] || "");
            installed.loading = false;
            installed.loaded = true;
        }
    }
}
