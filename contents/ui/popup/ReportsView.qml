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
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "../components/sections"
import "../components/widgets"
import "../look"
import "../js/layout.js" as Sections
import "../js/usage.js" as Usage

// "Reports" tab: pick a period (day, week, month, year), then see the screen state, the
// most used categories and the applications used, each as a group with its own donut
// chart and graph. Everything below the period picker scrolls
// together, and its sections can be rearranged, removed and added again, and a graph
// can be drawn as lines or as bars (see ReorderableSections).
//
// A period is a whole calendar unit around one day (the anchor): a day shows its 24
// hours, a week its 7 days (Monday to Sunday), a month its days or its weeks, a year its 12 months
// or its weeks. The arrows step to the previous or next one. Clicking a bar
// opens it as the next smaller period: year -> month -> week -> day -> hours. The
// tabs go the other way: the same day, in a larger period.
//
// The first period is one day: today, or another day picked in the Calendar (see
// showDay) or stepped to with the arrows. Emits showCalendar() for the calendar
// button next to the date.
Item {
    id: view

    property var store: null
    // The Focus timer (a FocusEngine); its section is on the page while it is on
    property var focusEngine: null
    // What is monitored (General settings): a section of something that is not
    // monitored is not on the page. The categories need the applications.
    readonly property var cfg: store ? store.config : null
    readonly property bool screenMonitored: !cfg || cfg.monitorScreenTime !== false
    readonly property bool appsMonitored: !cfg || cfg.monitorApps !== false
    readonly property bool categoriesMonitored: appsMonitored && (!cfg || cfg.monitorCategories !== false)
    readonly property bool focusOn: focusEngine !== null && focusEngine.moduleEnabled
    // The focus sessions of the shown period: { count, completed, secs }. The section is
    // only on the page when there were any; it follows the sessions (historyRevision).
    readonly property var focusStats: focusOn && focusEngine.historyRevision >= 0 && report.range.start !== "" ? focusEngine.statsFor(report.range.start, report.range.end) : ({
            count: 0,
            completed: 0,
            secs: 0
        })
    // True while the sections are being edited (the pencil in the header)
    property bool editMode: false
    // The day the periods are around, as a day key; empty means today (it then
    // follows the clock past midnight)
    property string anchor: ""
    // What the bars of a year are: "month" or "week"
    property string yearBy: "month"
    // What the bars of a month are: "day" or "week"
    property string monthBy: "day"

    signal editDone
    signal showCalendar

    readonly property var periods: [
        {
            id: "today",
            label: anchor === "" ? i18n("Today") : Look.formatDate(Usage.parseDateKey(anchor), "short")
        },
        {
            id: "week",
            label: i18n("Week")
        },
        {
            id: "month",
            label: i18n("Month")
        },
        {
            id: "year",
            label: i18n("Year")
        }
    ]
    property int periodIndex: 0
    readonly property string period: periods[periodIndex].id

    // Usage.report() of the selected period
    property var report: ({
            bars: [],
            unit: "hour",
            range: {
                start: "",
                end: ""
            },
            total: 0,
            average: 0,
            averageUnit: "none",
            apps: [],
            groups: [],
            screen: {
                on: 0,
                locked: 0,
                off: 0,
                tracked: 0
            },
            todayIndex: -1,
            detail: true
        })

    readonly property bool isDay: period === "today"
    // The day the periods are around
    readonly property string refKey: store ? (anchor !== "" ? anchor : store.todayKey) : ""
    // The oldest day with a record: periods before it have nothing to show
    property string oldestDay: ""
    readonly property bool canGoPrevious: oldestDay !== "" && report.range.start !== "" && report.range.start > oldestDay
    readonly property bool canGoNext: store !== null && report.range.end !== "" && report.range.end < store.todayKey
    // A day with time but no hours (older than the hourly split) has no chart to draw
    readonly property bool showChart: !(isDay && !report.detail)

    // The period in words, between the arrows
    readonly property string rangeTitle: {
        if (report.range.start === "") {
            return "";
        }
        var first = Usage.parseDateKey(report.range.start);
        if (period === "week") {
            return i18n("Week %1 · %2 – %3", Usage.isoWeek(report.range.start).week, Look.formatDate(first, "short"), Look.formatDate(Usage.parseDateKey(report.range.end), "shortYear"));
        }
        if (period === "month") {
            return Look.formatDate(first, "month");
        }
        if (period === "year") {
            return Qt.locale().toString(first, "yyyy");
        }
        return Look.formatDate(first, "long");
    }

    // The slot under the pointer in any of the graphs, so that those on the page show
    // the same one
    property int graphHover: -1

    // Set while several things are changed at once, so the report is made once
    property bool _batch: false

    function refresh() {
        if (!store || _batch) {
            return;
        }
        // From `anchor` itself, not from refKey: this also runs from onAnchorChanged,
        // which can be called before refKey has been updated
        var day = anchor !== "" ? anchor : store.todayKey;
        report = Usage.report(store.records, store.months, store.todayKey, period, store.categories, day, yearBy, monthBy);
        var oldest = store.todayKey;
        for (var k in store.records) {
            if (Usage.has(store.records, k) && k < oldest) {
                oldest = k;
            }
        }
        for (var m in store.months) {
            if (Usage.has(store.months, m) && m + "-01" < oldest) {
                oldest = m + "-01";
            }
        }
        oldestDay = oldest;
    }

    // Makes `key` the day the periods are around
    function setAnchor(key) {
        anchor = store && key === store.todayKey ? "" : key;
    }

    // Shows one day in the "day" period (a day key)
    function showDay(key) {
        _batch = true;
        setAnchor(key);
        periodIndex = 0;
        _batch = false;
        refresh();
    }

    // The previous (-1) or next (+1) day, week, month or year
    function step(delta) {
        setAnchor(Usage.shiftPeriod(period, refKey, delta));
    }

    // Opens the bar with this key as the next smaller period
    function drillInto(key) {
        var target = -1;
        var day = key;
        if (period === "year") {
            // A month of the year, or one of its weeks
            target = report.unit === "month" ? 2 : 1;
            day = report.unit === "month" ? key + "-01" : key;
        } else if (period === "month") {
            // A day of the month, or one of its weeks
            target = report.unit === "day" ? 0 : 1;
        } else if (period === "week") {
            target = 0;
        }
        if (target < 0) {
            return;
        }
        _batch = true;
        setAnchor(day);
        periodIndex = target;
        _batch = false;
        refresh();
    }

    Connections {
        target: view.store
        function onRevisionChanged() {
            if (view.visible) {
                view.refresh();
            }
        }
    }

    onPeriodChanged: refresh()
    onAnchorChanged: refresh()
    onYearByChanged: refresh()
    onMonthByChanged: refresh()
    onVisibleChanged: {
        if (visible) {
            refresh();
        }
    }
    Component.onCompleted: refresh()

    // ── The sections ─────────────────────────────────────────────
    // Screen, Categories and Applications are groups: a heading with a line, a donut
    // chart, the list and a graph over the period. The graphs share the slots and the
    // pointer. A click opens a slot.
    Component {
        id: screenSection

        ScreenGroup {
            screen: view.report.screen
            report: view.report
            showGraph: view.showChart
            drillable: !view.isDay
            hoverIndex: view.graphHover
            onPointerMoved: index => view.graphHover = index
            onBarActivated: key => view.drillInto(key)
        }
    }

    Component {
        id: focusSection

        FocusReportSection {
            engine: view.focusEngine
            report: view.report
            drillable: !view.isDay
            hoverIndex: view.graphHover
            onPointerMoved: index => view.graphHover = index
            onBarActivated: key => view.drillInto(key)
            stats: view.focusStats
            showApps: view.appsMonitored
            icons: view.store ? view.store.appIcons : null
        }
    }

    Component {
        id: categoriesSection

        CategoriesGroup {
            title: i18n("Most used categories")
            report: view.report
            showGraph: view.showChart
            drillable: !view.isDay
            hoverIndex: view.graphHover
            onPointerMoved: index => view.graphHover = index
            onBarActivated: key => view.drillInto(key)
        }
    }

    Component {
        id: appsSection

        AppsGroup {
            title: i18n("Most used applications")
            report: view.report
            rows: view.report.apps
            icons: view.store ? view.store.appIcons : null
            showGraph: view.showChart
            drillable: !view.isDay
            hoverIndex: view.graphHover
            onPointerMoved: index => view.graphHover = index
            onBarActivated: key => view.drillInto(key)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        PillTabBar {
            model: view.periods
            currentIndex: view.periodIndex
            onTabSelected: index => view.periodIndex = index
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.7)
        }

        // Which day, week, month or year is shown: step through them, or pick a day
        // in the Calendar
        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true

            PlasmaComponents3.ToolButton {
                icon.name: "go-previous"
                display: QQC2.AbstractButton.IconOnly
                text: view.isDay ? i18n("Previous day") : view.period === "week" ? i18n("Previous week") : view.period === "month" ? i18n("Previous month") : i18n("Previous year")
                enabled: view.canGoPrevious
                onClicked: view.step(-1)
            }

            PlasmaComponents3.Label {
                text: view.rangeTitle
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PlasmaComponents3.ToolButton {
                icon.name: "go-next"
                display: QQC2.AbstractButton.IconOnly
                text: view.isDay ? i18n("Next day") : view.period === "week" ? i18n("Next week") : view.period === "month" ? i18n("Next month") : i18n("Next year")
                enabled: view.canGoNext
                onClicked: view.step(1)
            }

            PlasmaComponents3.ToolButton {
                icon.name: "view-calendar"
                display: QQC2.AbstractButton.IconOnly
                text: i18n("Show calendar")
                onClicked: view.showCalendar()
            }
        }

        // A month can be read by day or by week, a year by month or by week
        PillTabBar {
            visible: (view.period === "year" || view.period === "month") && view.showChart
            model: view.period === "month" ? [
                {
                    label: i18n("By day")
                },
                {
                    label: i18n("By week")
                }
            ] : [
                {
                    label: i18n("By month")
                },
                {
                    label: i18n("By week")
                }
            ]
            currentIndex: view.period === "month" ? (view.monthBy === "week" ? 1 : 0) : (view.yearBy === "week" ? 1 : 0)
            onTabSelected: index => {
                if (view.period === "month") {
                    view.monthBy = index === 1 ? "week" : "day";
                } else {
                    view.yearBy = index === 1 ? "week" : "month";
                }
            }
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.5)
            Layout.alignment: Qt.AlignHCenter
        }

        PlasmaComponents3.Label {
            visible: !view.report.detail
            text: view.isDay ? i18n("The hourly split was not kept for this day.") : i18n("Part of this period is only known as a monthly total, so some bars are incomplete.")
            wrapMode: Text.WordWrap
            opacity: 0.75
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            Layout.fillWidth: true
        }

        ReorderableSections {
            store: view.store
            editMode: view.editMode
            configKey: "reportsLayout"
            defaultOrder: Sections.REPORTS_ORDER
            onEditDone: view.editDone()
            Layout.fillWidth: true
            Layout.fillHeight: true

            // A section with nothing to show is hidden (listed only in edit mode)
            sectionDefs: [
                {
                    id: "screen",
                    title: i18n("Screen"),
                    enabled: view.screenMonitored,
                    shown: !!(view.report.screen && view.report.screen.tracked >= 1),
                    graph: true,
                    content: screenSection
                },
                {
                    id: "focus",
                    title: i18n("Focus"),
                    enabled: view.focusOn,
                    shown: view.focusStats.count > 0,
                    graph: true,
                    content: focusSection
                },
                {
                    id: "categories",
                    title: i18n("Most used categories"),
                    enabled: view.categoriesMonitored,
                    shown: view.report.groups.length > 0,
                    graph: true,
                    content: categoriesSection
                },
                {
                    id: "apps",
                    title: i18n("Most used applications"),
                    enabled: view.appsMonitored,
                    shown: true,
                    graph: true,
                    content: appsSection
                }
            ]
        }
    }
}
