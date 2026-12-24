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

// The choice of an alarm sound: none, one of those that come with the widget, or a file of
// the person's own, and a button to hear it. `value` is the setting ("", "builtin:<key>" or
// a file:// address).
RowLayout {
    id: box

    property string value: ""
    // The FocusSoundCatalog (names of the sounds that come with the widget)
    property var catalog: null
    // Whether this sound is playing now (set by the page, which owns the one player)
    property bool previewing: false

    signal picked(string value)
    signal preview(string value)

    // The entries of the box: { text, value }
    readonly property var choices: {
        var list = [{ text: i18n("No sound"), value: "" }];
        if (catalog) {
            for (var i = 0; i < catalog.alarms.length; i++) {
                list.push({ text: catalog.alarms[i].title, value: "builtin:" + catalog.alarms[i].key });
            }
        }
        if (value.indexOf("file:///") === 0) {
            list.push({ text: i18n("Own file: %1", catalog ? catalog.alarmTitle(value) : value), value: value });
        }
        list.push({ text: i18n("Choose a file…"), value: "__choose__" });
        return list;
    }
    readonly property int valueIndex: {
        for (var i = 0; i < choices.length; i++) {
            if (choices[i].value === value) {
                return i;
            }
        }
        return 0;
    }

    spacing: 4

    PlasmaComponents3.ComboBox {
        id: combo
        Layout.preferredWidth: 260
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

    PlasmaComponents3.ToolButton {
        icon.name: box.previewing ? "media-playback-stop" : "media-playback-start"
        enabled: box.value !== ""
        onClicked: box.preview(box.value)
        PlasmaComponents3.ToolTip.visible: hovered
        PlasmaComponents3.ToolTip.text: box.previewing ? i18n("Stop") : i18n("Hear it")
    }

    FileDialog {
        id: dialog
        title: i18n("Choose a sound")
        fileMode: FileDialog.OpenFile
        nameFilters: [i18n("Audio files (*.ogg *.oga *.opus *.mp3 *.flac *.wav *.m4a *.aac)"), i18n("All files (*)")]
        onAccepted: box.picked(String(selectedFile))
    }
}
