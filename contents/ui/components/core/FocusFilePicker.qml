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

// The file chooser of the Sounds. It is loaded only when it is first needed, so that a
// computer without the Qt module for dialogs loses only the "Add files…" button.
FileDialog {
    id: picker

    // The popup stays open while the chooser has the focus
    signal pinned(bool on)
    // The addresses (file://) of the files that were chosen
    signal chosen(var urls)

    title: i18n("Add sounds")
    fileMode: FileDialog.OpenFiles
    nameFilters: [i18n("Audio files (*.mp3 *.ogg *.oga *.opus *.flac *.wav *.m4a *.aac)"), i18n("All files (*)")]
    onVisibleChanged: picker.pinned(visible)
    onAccepted: {
        var urls = [];
        for (var i = 0; i < selectedFiles.length; i++) {
            urls.push(String(selectedFiles[i]));
        }
        picker.chosen(urls);
    }
}
