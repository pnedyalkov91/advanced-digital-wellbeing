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
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3

// The choice of a sound for an event: a sound of the system (/usr/share/sounds), or a
// file of the person's own.
// `value` is the setting ("system:<name>" or a file:// address).
RowLayout {
    id: box

    property string value: ""
    // The FocusSoundCatalog (the system sounds that can be chosen)
    property var catalog: null

    signal picked(string value)

    // The entries of the box: { text, value }
    readonly property var choices: {
        var list = [];
        if (catalog) {
            for (var s = 0; s < catalog.system.length; s++) {
                list.push({ text: catalog.system[s] + ".oga", value: "system:" + catalog.system[s] });
            }
        }
        if (value.indexOf("file:///") === 0) {
            list.push({ text: i18n("Own file: %1", catalog ? catalog.alarmTitle(value) : value), value: value });
        }
        list.push({ text: i18n("Choose a file…"), value: "__choose__" });
        return list;
    }
    readonly property int valueIndex: {
        var wanted = catalog ? catalog.normalize(value) : value;
        for (var i = 0; i < choices.length; i++) {
            if (choices[i].value === wanted) {
                return i;
            }
        }
        return 0;
    }

    PlasmaComponents3.ComboBox {
        id: combo
        Layout.preferredWidth: 260
        Layout.minimumWidth: 80
        Layout.fillWidth: true
        model: box.choices
        textRole: "text"

        // A ComboBox goes back to its first entry when its model is replaced, so the entry of
        // the setting is put back after every change
        function show() {
            Qt.callLater(function () {
                combo.currentIndex = box.valueIndex;
            });
        }
        Component.onCompleted: show()
        onModelChanged: show()
        onCountChanged: show()
        onActivated: index => {
            var v = box.choices[index].value;
            if (v === "__choose__") {
                dialog.open();
                show();
            } else {
                box.picked(v);
            }
        }

        Connections {
            target: box
            function onValueIndexChanged() {
                combo.show();
            }
        }
    }

    FileDialog {
        id: dialog
        title: i18n("Choose a sound")
        fileMode: FileDialog.OpenFile
        currentFolder: "file:///usr/share/sounds"
        nameFilters: [i18n("Audio files (*.ogg *.oga *.opus *.mp3 *.flac *.wav *.m4a *.aac *.wma *.aif *.aiff *.ape *.mka *.wv *.mpc *.webm)"), i18n("All files (*)")]
        onAccepted: box.picked(String(selectedFile))
    }
}
