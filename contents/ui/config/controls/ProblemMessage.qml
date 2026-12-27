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

// An error of the settings (a file that cannot be played, for example): shown while
// there is one, and it can be closed. It comes back with the next error.
Kirigami.InlineMessage {
    property string problem: ""

    Layout.fillWidth: true
    type: Kirigami.MessageType.Error
    showCloseButton: true
    text: problem
    // Not a binding: the close button sets "visible" itself
    visible: false
    onProblemChanged: visible = problem !== ""
    Component.onCompleted: visible = problem !== ""
}
