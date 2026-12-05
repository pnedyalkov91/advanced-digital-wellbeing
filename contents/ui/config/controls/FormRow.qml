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
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

// One row of the settings: the label on the left (above the controls in a narrow
// window) and whatever is put inside on the right, aligned to the left. Put it
// directly inside a ConfigGrid, which gives all labels the width of the longest.
GridLayout {
    id: row

    property string label: ""
    // The label stays at the top when the controls are tall (a list, a few fields)
    property bool labelOnTop: false

    default property alias content: slot.data

    // How wide the label is on one line (the ConfigGrid takes the longest)
    readonly property real labelTextWidth: metrics.advanceWidth

    readonly property bool narrow: parent && parent.narrow !== undefined ? parent.narrow : false
    readonly property real labelWidth: parent && parent.labelWidth !== undefined ? parent.labelWidth : Kirigami.Units.gridUnit * 10

    Layout.fillWidth: true
    columns: narrow ? 1 : 2
    columnSpacing: Kirigami.Units.largeSpacing
    rowSpacing: Kirigami.Units.smallSpacing

    TextMetrics {
        id: metrics
        font: rowLabel.font
        text: row.label
    }

    QQC2.Label {
        id: rowLabel
        // In a wide window an empty label still holds the column
        visible: !row.narrow || row.label !== ""
        text: row.label
        wrapMode: Text.Wrap
        Layout.preferredWidth: row.narrow ? -1 : row.labelWidth
        Layout.maximumWidth: row.narrow ? -1 : row.labelWidth
        Layout.fillWidth: row.narrow
        Layout.alignment: row.labelOnTop ? Qt.AlignLeft | Qt.AlignTop : Qt.AlignLeft | Qt.AlignVCenter
        Layout.topMargin: row.labelOnTop ? Kirigami.Units.smallSpacing : 0
    }

    ColumnLayout {
        id: slot
        spacing: Kirigami.Units.smallSpacing
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignLeft | Qt.AlignTop
    }
}
