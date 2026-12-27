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
import "../components/sections"
import "../js/layout.js" as Sections
import "../js/usage.js" as Usage

// "Dashboard" tab: the screen state of today, the goal and timers, groups
// for today's categories and top applications (each with a donut chart, a list and a
// graph by hour) and a calendar. Full history is in Reports.
//
// The sections can be rearranged, removed and added again, and a graph can be drawn
// as lines or as bars (see ReorderableSections).
// Emits showReports() when the user asks for the full list, and showDay(key) for a
// day picked in the calendar.
Item {
    id: view

    // Injected from FullRepresentation
    property var store: null
    // The Focus timer (a FocusEngine); its section is on the page while it is on
    property var focusEngine: null
    // True while the sections are being edited (the pencil in the header)
    property bool editMode: false

    // What is monitored (General settings): a section of something that is not
    // monitored is not on the page. The categories need the applications.
    readonly property var cfg: store ? store.config : null
    readonly property bool screenMonitored: !cfg || cfg.monitorScreenTime !== false
    readonly property bool appsMonitored: !cfg || cfg.monitorApps !== false
    readonly property bool categoriesMonitored: appsMonitored && (!cfg || cfg.monitorCategories !== false)
    readonly property bool focusOn: focusEngine !== null && focusEngine.moduleEnabled

    signal showReports
    signal showFocus
    signal showDay(string key)
    signal editDone

    // Scrolls to the calendar, on this month
    function revealCalendar() {
        sections.scrollTo("calendar");
    }

    // Usage.report() for today, and its top apps
    property var todayApps: []
    property var groups: []
    property var screen: ({
            on: 0,
            locked: 0,
            off: 0,
            tracked: 0
        })
    // The whole report, for the graphs
    property var todayReport: null
    property var topApps: []
    // How many applications the "Top applications" section lists (a setting)
    readonly property int topAppsCount: store && store.config && store.config.topAppsCount > 0 ? store.config.topAppsCount : 5

    function refresh() {
        if (!store) {
            return;
        }
        var today = Usage.report(store.records, store.months, store.todayKey, "today", store.categories);
        todayApps = today.apps;
        groups = today.groups;
        screen = today.screen;
        todayReport = today;
        topApps = today.apps;
    }

    Connections {
        target: view.store
        function onRevisionChanged() {
            if (view.visible) {
                view.refresh();
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            refresh();
        }
    }
    Component.onCompleted: refresh()

    // The hour under the pointer in any of the graphs, so that those on the page show
    // the same one
    property int graphHover: -1

    // ── The sections ─────────────────────────────────────────────
    // Screen, Categories and Applications are groups: a heading with a line, a donut
    // chart, the list and a graph by hour (the screen state is not kept per hour, so
    // Screen has no graph)
    Component {
        id: screenSection

        ScreenGroup {
            title: i18n("Screen today")
            screen: view.screen
        }
    }

    Component {
        id: goalSection

        ScreenGoalSection {
            store: view.store
        }
    }

    Component {
        id: timersSection

        TimersSection {
            store: view.store
        }
    }

    Component {
        id: focusSection

        FocusSection {
            engine: view.focusEngine
            report: view.todayReport
            hoverIndex: view.graphHover
            onPointerMoved: index => view.graphHover = index
            onOpenRequested: view.showFocus()
        }
    }

    Component {
        id: categoriesSection

        CategoriesGroup {
            title: i18n("Categories")
            report: view.todayReport
            hoverIndex: view.graphHover
            onPointerMoved: index => view.graphHover = index
        }
    }

    Component {
        id: appsSection

        AppsGroup {
            title: i18n("Top applications")
            report: view.todayReport
            rows: view.topApps
            pageSize: view.topAppsCount
            icons: view.store ? view.store.appIcons : null
            showSeeAll: true
            hoverIndex: view.graphHover
            onPointerMoved: index => view.graphHover = index
            onSeeAll: view.showReports()
        }
    }

    Component {
        id: calendarSection

        CalendarSection {
            store: view.store
            onDayPicked: key => view.showDay(key)
        }
    }

    ReorderableSections {
        id: sections
        anchors.fill: parent
        store: view.store
        editMode: view.editMode
        configKey: "dashboardLayout"
        defaultOrder: Sections.DASHBOARD_ORDER
        onEditDone: view.editDone()

        // A section with nothing to show is hidden (listed only in edit mode)
        sectionDefs: [
            {
                id: "screen",
                title: i18n("Screen today"),
                enabled: view.screenMonitored,
                shown: !!(view.screen && view.screen.tracked >= 1),
                content: screenSection
            },
            {
                id: "goal",
                title: i18n("Screen goal"),
                enabled: view.screenMonitored,
                shown: true,
                content: goalSection
            },
            {
                id: "timers",
                title: i18n("Timers"),
                enabled: view.appsMonitored,
                shown: true,
                content: timersSection
            },
            {
                id: "focus",
                title: i18n("Focus"),
                enabled: view.focusOn,
                shown: true,
                graph: true,
                content: focusSection
            },
            {
                id: "categories",
                title: i18n("Categories"),
                enabled: view.categoriesMonitored,
                shown: view.groups.length > 0,
                graph: true,
                content: categoriesSection
            },
            {
                id: "apps",
                title: i18n("Top applications"),
                enabled: view.appsMonitored,
                shown: true,
                graph: true,
                content: appsSection
            },
            {
                id: "calendar",
                title: i18n("Calendar"),
                enabled: view.screenMonitored,
                shown: true,
                content: calendarSection
            }
        ]
    }
}
