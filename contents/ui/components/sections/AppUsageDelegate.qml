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
import "../widgets"

// One application of a list: icon, name, time and a bar for its share. A thin line
// separates it from the row above it.
PlasmaComponents3.ItemDelegate {
    id: delegate

    // Roles from the ListModel in FullRepresentation
    required property int index
    required property string appKey
    required property string appName
    required property real secs
    required property real fraction
    // The AppIconCatalog that knows the icons of the applications (null: use the id)
    property var icons: null

    width: ListView.view ? ListView.view.width : implicitWidth
    hoverEnabled: false
    topPadding: Kirigami.Units.largeSpacing
    bottomPadding: Kirigami.Units.largeSpacing

    // The line between this row and the one above it
    Rectangle {
        visible: delegate.index > 0
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            leftMargin: delegate.leftPadding
            rightMargin: delegate.rightPadding
        }
        height: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Icon {
            // The icon of the application's launcher; the normalized desktop-file id
            // doubles as the icon name only for some apps (and for some themes).
            source: delegate.icons ? delegate.icons.iconFor(delegate.appKey) : delegate.appKey
            fallback: "application-x-executable"
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
        }

        ColumnLayout {
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true

            RowLayout {
                Layout.fillWidth: true

                PlasmaComponents3.Label {
                    text: delegate.appName
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                DurationLabel {
                    seconds: delegate.secs
                    font.bold: true
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                }
            }

            PlasmaComponents3.ProgressBar {
                from: 0
                to: 1
                value: delegate.fraction
                Layout.fillWidth: true
            }
        }
    }
}
