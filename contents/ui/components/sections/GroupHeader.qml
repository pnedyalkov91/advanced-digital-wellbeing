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

// The heading of a group of the Dashboard or Reports: its name and a thin line that
// runs to the right edge, like "Applications ──────────". Anything put inside it (a
// button such as "See all") sits at the right end, after the line.
RowLayout {
    id: header

    property string title: ""
    default property alias trailing: trailingRow.data

    // The gaps are margins, so that nothing is left over when there is no button.
    // (The row of buttons must not hide itself while it has no visible button: a
    // child of a hidden item is hidden too, so a button that shows up later, such as
    // "Add timer" after the editor was closed, would never be seen again.)
    spacing: 0

    PlasmaComponents3.Label {
        text: header.title
        font.bold: true
        Layout.rightMargin: Kirigami.Units.largeSpacing
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        Layout.alignment: Qt.AlignVCenter
        Layout.rightMargin: trailingRow.implicitWidth > 0 ? Kirigami.Units.largeSpacing : 0
        color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
    }

    RowLayout {
        id: trailingRow
        // Only as wide as its buttons: without this an empty row takes half of the width
        // and the line above stops halfway
        Layout.fillWidth: false
        spacing: Kirigami.Units.smallSpacing
    }
}
