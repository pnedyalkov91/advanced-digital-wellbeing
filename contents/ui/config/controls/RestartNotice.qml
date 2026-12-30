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
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Plasma reads the list of a widget's settings when it loads the widget, and keeps it when
// the widget is updated. The settings window, though, shows the pages of the new version:
// a setting that is new there would be dropped without a word, and be gone after a
// restart. This says so, and offers the restart that finishes the update.
ColumnLayout {
    id: notice

    // The settings page (for its cfg_ properties) and what the running widget knows
    required property var settingsPage
    required property var configuration

    // Whether a setting of this page is missing in the running widget. Looked up once: a
    // binding would depend on every property of the page that the loop passes by.
    property bool needed: false

    Component.onCompleted: {
        for (var name in settingsPage) {
            if (name.indexOf("cfg_") === 0 && !name.endsWith("Default") && !name.endsWith("Changed") && configuration[name.slice(4)] === undefined) {
                needed = true;
                return;
            }
        }
    }

    visible: needed

    Kirigami.InlineMessage {
        objectName: "restartNotice"
        Layout.fillWidth: true
        visible: notice.needed
        type: Kirigami.MessageType.Warning
        text: i18n("The widget was updated, but Plasma is still running the version from before. Settings that are new in this version cannot be saved until Plasma is restarted.")
        actions: [
            Kirigami.Action {
                objectName: "restartPlasma"
                text: i18n("Restart Plasma")
                icon.name: "system-reboot"
                onTriggered: shell.connectSource("if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then systemctl --user restart --no-block plasma-plasmashell.service; else setsid -f plasmashell --replace >/dev/null 2>&1; fi")
            }
        ]
    }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: sourceName => disconnectSource(sourceName)
    }
}
