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

// "Focus" tab: the Pomodoro timer and the tasks. The tab has sub-tabs; with only one (the
// Tasks are turned off in the Focus settings) the row of sub-tabs is not shown. The sounds
// are set in the Focus settings; the Timer page has the button that plays the music.
// `engine` is the FocusEngine.
Item {
    id: view

    property var engine: null

    // The music player (FocusSounds, which lives in main.qml so that the music goes on when
    // the popup is closed)
    property var music: null
    // The import of to-dos from calendar files (FocusCalendar, in main.qml)
    property var calendar: null

    readonly property bool tasksOn: engine !== null && engine.tasksEnabled
    // The sub-tabs that are shown: [{ key, label }]. The StackLayout below has one page for
    // each possible key, in the order of `pageKeys`.
    readonly property var pageKeys: ["timer", "tasks"]
    readonly property var subtabs: {
        var tabs = [
            {
                key: "timer",
                label: i18n("Timer")
            }
        ];
        if (tasksOn) {
            tabs.push({
                key: "tasks",
                label: i18n("Tasks")
            });
        }
        return tabs;
    }
    property string subKey: "timer"
    readonly property int subIndex: {
        for (var i = 0; i < subtabs.length; i++) {
            if (subtabs[i].key === subKey) {
                return i;
            }
        }
        return 0;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        PillTabBar {
            visible: view.subtabs.length > 1
            model: view.subtabs
            currentIndex: view.subIndex
            onTabSelected: index => view.subKey = view.subtabs[index].key
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.7)
        }

        StackLayout {
            currentIndex: Math.max(0, view.pageKeys.indexOf(view.subtabs[view.subIndex].key))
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

                // The wheel over the ring sets the minutes (the ring has a handler for it
                // too; this one is the second path, and does not scroll the page then)
                WheelHandler {
                    enabled: page.canSetLength && page.ringHovered
                    onWheel: event => page.handleWheel(event)
                }

                FocusTimerPage {
                    id: page
                    width: scroll.width - scrollGap.current
                    engine: view.engine
                    music: view.music
                }
            }

            // Tasks
            Flickable {
                id: tasksScroll
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: tasksPage.implicitHeight

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                }

                ScrollGap {
                    id: tasksGap
                    flickable: tasksScroll
                }

                FocusTasksPage {
                    id: tasksPage
                    width: tasksScroll.width - tasksGap.current
                    engine: view.engine
                    calendar: view.calendar
                }
            }
        }
    }
}
