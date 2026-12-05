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
import QtQuick.Dialogs
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// A color setting: a swatch and the color as text (both open a color dialog) and a
// button that goes back to the default. `value` is "#rrggbb", or empty for the default,
// which is drawn as `fallback`. Nothing is written here: the owner answers picked()
// and cleared().
RowLayout {
    id: field

    property string value: ""
    property color fallback: Kirigami.Theme.textColor
    property string title: ""

    signal picked(string color)
    signal cleared

    function choose() {
        dialog.selectedColor = swatch.color;
        dialog.open();
    }

    spacing: Kirigami.Units.smallSpacing

    ColorDialog {
        id: dialog
        title: field.title
        onAccepted: field.picked(selectedColor.toString())
    }

    Rectangle {
        id: swatch

        implicitWidth: Kirigami.Units.gridUnit * 1.5
        implicitHeight: Kirigami.Units.gridUnit * 1.5
        radius: 4
        color: field.value !== "" ? field.value : field.fallback
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.3)

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: field.choose()
        }
    }

    PlasmaComponents3.TextField {
        readOnly: true
        text: field.value !== "" ? field.value : i18n("Default")
        Layout.preferredWidth: Kirigami.Units.gridUnit * 7

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: field.choose()
        }
    }

    PlasmaComponents3.Button {
        text: i18n("Reset")
        icon.name: "edit-undo"
        visible: field.value !== ""
        onClicked: field.cleared()
    }
}
