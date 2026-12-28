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

// A drop-down that looks like a small rounded chip: an icon, a short text and an
// arrow. The list that opens is the usual one of the Plasma theme.
PlasmaComponents3.ComboBox {
    id: chip

    // The entry in use; the box is kept on it
    property int chosen: 0
    // What the chip says (the entries of the list may be longer)
    property string chipText: displayText
    property string iconName: ""
    // Draws the icon in the text color (for an icon that is a plain silhouette)
    property bool iconMask: false
    property string tip: ""
    // The list is at least this wide
    property int listWidth: Kirigami.Units.gridUnit * 14

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.8)
    leftPadding: Math.round(Kirigami.Units.gridUnit * 0.6)
    rightPadding: Math.round(Kirigami.Units.gridUnit * 0.45)
    topPadding: 0
    bottomPadding: 0
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45

    Accessible.name: tip !== "" ? tip : chipText

    PlasmaComponents3.ToolTip.visible: hovered && tip !== "" && !popup.visible
    PlasmaComponents3.ToolTip.text: tip

    background: Rectangle {
        radius: height / 2
        color: Qt.alpha(Kirigami.Theme.textColor, chip.down || chip.popup.visible ? 0.18 : chip.hovered ? 0.13 : 0.07)
        border.width: chip.visualFocus ? 1 : 0
        border.color: Kirigami.Theme.focusColor
    }

    indicator: null

    contentItem: RowLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            visible: chip.iconName !== ""
            source: chip.iconName
            isMask: chip.iconMask
            color: chip.iconMask ? Kirigami.Theme.textColor : "transparent"
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
        }

        PlasmaComponents3.Label {
            text: chip.chipText
            elide: Text.ElideRight
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 9
        }

        Glyph {
            kind: "down"
            color: Kirigami.Theme.textColor
            opacity: 0.6
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
        }
    }

    // The list is as wide as its entries need, not as narrow as the chip
    popup.width: Math.max(chip.width, chip.listWidth)
    popup.x: Math.round((chip.width - popup.width) / 2)
    popup.margins: Kirigami.Units.smallSpacing

    // A ComboBox goes back to its first entry whenever its list is replaced, and a choice
    // made in it ends a binding, so the entry is put back after every change
    function show() {
        Qt.callLater(function () {
            chip.currentIndex = chip.chosen;
        });
    }
    Component.onCompleted: show()
    onModelChanged: show()
    onCountChanged: show()
    onChosenChanged: show()
    onCurrentIndexChanged: {
        if (currentIndex !== chosen) {
            show();
        }
    }
}
