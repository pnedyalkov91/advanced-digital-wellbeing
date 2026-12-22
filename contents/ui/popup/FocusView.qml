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
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../components/focus"
import "../components/widgets"

// "Focus" tab: the Pomodoro timer. The tab has sub-tabs, so that what comes later
// (tasks, sounds) has a place; with only one, the row of sub-tabs is not shown.
// `engine` is the FocusEngine.
Item {
    id: view

    property var engine: null

    // [{ label }], in display order; the StackLayout below keeps the same order
    readonly property var subtabs: [
        {
            label: i18n("Timer")
        }
    ]
    property int subIndex: 0

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        PillTabBar {
            visible: view.subtabs.length > 1
            model: view.subtabs
            currentIndex: view.subIndex
            onTabSelected: index => view.subIndex = index
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.7)
        }

        StackLayout {
            currentIndex: view.subIndex
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Timer
            // A Flickable with the native ScrollBar, as the Dashboard has (see
            // ReorderableSections)
            Flickable {
                id: scroll
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: page.implicitHeight

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                }

                ScrollGap {
                    id: scrollGap
                    flickable: scroll
                }

                FocusTimerPage {
                    id: page
                    width: scroll.width - scrollGap.current
                    engine: view.engine
                }
            }
        }
    }
}
