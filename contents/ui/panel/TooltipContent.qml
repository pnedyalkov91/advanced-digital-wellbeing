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

// The tooltip over the widget's icon, as a tooltip item of its own: Plasma's text
// tooltip shows 8 lines at most, and has no icons.
//
// `json` is a list of groups, as main.qml builds it:
//   [ { title, rows: [ { icon, label, value, over } ] } ]
// The groups are told apart by a line. It is handed over as text so that it only
// changes (and the rows are only built again) when what it says changes.
ColumnLayout {
    id: tip

    property string title: ""
    property string titleIcon: "preferences-system-time"
    property string json: "[]"

    readonly property var groups: {
        try {
            return JSON.parse(json);
        } catch (e) {
            return [];
        }
    }

    spacing: Kirigami.Units.smallSpacing

    RowLayout {
        visible: tip.title !== ""
        spacing: Kirigami.Units.smallSpacing
        Layout.fillWidth: true

        Kirigami.Icon {
            source: tip.titleIcon
            fallback: "preferences-system-time"
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
        }

        Kirigami.Heading {
            level: 4
            text: tip.title
            Layout.fillWidth: true
        }
    }

    Repeater {
        model: tip.groups

        delegate: ColumnLayout {
            id: group

            required property var modelData
            required property int index

            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Separator {
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                visible: text !== ""
                text: group.modelData.title || ""
                font.bold: true
                opacity: 0.75
                Layout.fillWidth: true
            }

            Repeater {
                model: group.modelData.rows

                delegate: RowLayout {
                    id: row

                    required property var modelData

                    spacing: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true

                    Kirigami.Icon {
                        source: row.modelData.icon
                        fallback: "application-x-executable"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    }

                    PlasmaComponents3.Label {
                        text: row.modelData.label
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    // Some room between the name and the time
                    Item {
                        Layout.preferredWidth: Kirigami.Units.largeSpacing
                    }

                    PlasmaComponents3.Label {
                        text: row.modelData.value
                        font.bold: true
                        color: row.modelData.over ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }
        }
    }
}
