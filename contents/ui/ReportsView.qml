import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "js/usage.js" as Usage
import "js/layout.js" as Sections
import "components"

// "Reports" tab: pick a period (day, week, month, year), then see its total with the
// donut chart, the screen state, the most used categories, a bar chart and the
// applications used. Everything below the period picker scrolls together, and its
// sections can be rearranged (see ReorderableSections).
//
// A period is a whole calendar unit around one day (the anchor): a day shows its 24
// hours, a week its 7 days (Monday to Sunday), a month its weeks, a year its 12 months
// or its weeks. The arrows step to the previous or next one. Double-clicking a bar
// opens it as the next smaller period: year -> month -> week -> day -> hours. The
// tabs go the other way: the same day, in a larger period.
//
// The first period is one day: today, or another day picked in the Calendar (see
// showDay) or stepped to with the arrows. Emits showCalendar() for the calendar
// button next to the date.
Item {
    id: view

    property var store: null
    // True while the sections are being rearranged (the pencil in the header)
    property bool editMode: false
    // The day the periods are around, as a day key; empty means today (it then
    // follows the clock past midnight)
    property string anchor: ""
    // What the bars of a year are: "month" or "week"
    property string yearBy: "month"

    signal editDone
    signal showCalendar

    readonly property var periods: [
        {
            id: "today",
            label: anchor === "" ? i18n("Today") : Qt.formatDate(Usage.parseDateKey(anchor), "d MMM")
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
    property real previousDaySecs: 0
    // The oldest day with a record: periods before it have nothing to show
    property string oldestDay: ""
    readonly property bool canGoPrevious: oldestDay !== "" && report.range.start !== "" && report.range.start > oldestDay
    readonly property bool canGoNext: store !== null && report.range.end !== "" && report.range.end < store.todayKey
    // The period holds today
    readonly property bool isCurrent: store !== null && report.range.start !== "" && store.todayKey >= report.range.start && store.todayKey <= report.range.end

    // A day with time but no hours (older than the hourly split) has no chart to draw
    readonly property bool showChart: !(isDay && !report.detail)

    // The period in words, between the arrows
    readonly property string rangeTitle: {
        if (report.range.start === "") {
            return "";
        }
        var first = Usage.parseDateKey(report.range.start);
        if (period === "week") {
            return i18n("Week %1 · %2 – %3", Usage.isoWeek(report.range.start).week, Qt.formatDate(first, "d MMM"), Qt.formatDate(Usage.parseDateKey(report.range.end), "d MMM yyyy"));
        }
        if (period === "month") {
            return Qt.locale().toString(first, "MMMM yyyy");
        }
        if (period === "year") {
            return Qt.locale().toString(first, "yyyy");
        }
        return Qt.formatDate(first, Locale.LongFormat);
    }

    // The hero's caption
    readonly property string heroTitle: {
        if (report.range.start === "") {
            return "";
        }
        var first = Usage.parseDateKey(report.range.start);
        if (period === "week") {
            return isCurrent ? i18n("Screen time this week") : i18n("Screen time, week %1", Usage.isoWeek(report.range.start).week);
        }
        if (period === "month") {
            return isCurrent ? i18n("Screen time this month") : i18n("Screen time in %1", Qt.locale().toString(first, "MMMM yyyy"));
        }
        if (period === "year") {
            return isCurrent ? i18n("Screen time this year") : i18n("Screen time in %1", Qt.locale().toString(first, "yyyy"));
        }
        return anchor === "" ? i18n("Screen time today") : i18n("Screen time on %1", Qt.formatDate(first, "d MMM"));
    }

    // The line under it: the day before, or the average of the period
    readonly property string heroCompare: {
        if (isDay) {
            return previousDaySecs >= 1 ? (anchor === "" ? i18n("Yesterday: %1", fmtDuration.text(previousDaySecs)) : i18n("Previous day: %1", fmtDuration.text(previousDaySecs))) : "";
        }
        if (report.average < 1) {
            return "";
        }
        return report.averageUnit === "month" ? i18n("Monthly average: %1", fmtDuration.text(report.average)) : i18n("Daily average: %1", fmtDuration.text(report.average));
    }

    DurationFormat {
        id: fmtDuration
    }

    // Set while several things are changed at once, so the report is made once
    property bool _batch: false

    function refresh() {
        if (!store || _batch) {
            return;
        }
        // From `anchor` itself, not from refKey: this also runs from onAnchorChanged,
        // which can be called before refKey has been updated
        var day = anchor !== "" ? anchor : store.todayKey;
        report = Usage.report(store.records, store.months, store.todayKey, period, store.categories, day, yearBy);
        previousDaySecs = Usage.totalFor(store.records, Usage.shiftDateKey(day, -1));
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
            target = 1;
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
    onVisibleChanged: {
        if (visible) {
            refresh();
        }
    }
    Component.onCompleted: refresh()

    // ── The sections ─────────────────────────────────────────────
    Component {
        id: heroSection

        HeroSection {
            apps: view.report.apps
            totalSecs: view.report.total
            title: view.heroTitle
            compareText: view.heroCompare
        }
    }

    Component {
        id: screenSection

        ScreenStats {
            screen: view.report.screen
        }
    }

    Component {
        id: categoriesSection

        CategoryCards {
            groups: view.report.groups
        }
    }

    Component {
        id: chartSection

        ColumnLayout {
            spacing: Kirigami.Units.largeSpacing

            // A year can be read by month or by week
            PillTabBar {
                visible: view.period === "year"
                model: [
                    {
                        label: i18n("By month")
                    },
                    {
                        label: i18n("By week")
                    }
                ]
                currentIndex: view.yearBy === "week" ? 1 : 0
                onTabSelected: index => view.yearBy = index === 1 ? "week" : "month"
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.5)
                Layout.alignment: Qt.AlignHCenter
            }

            UsageBarChart {
                visible: view.showChart
                bars: view.report.bars
                unit: view.report.unit
                highlightIndex: view.report.todayIndex
                drillable: !view.isDay
                onBarActivated: key => view.drillInto(key)
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 7
            }

            PlasmaComponents3.Label {
                visible: !view.report.detail
                text: view.isDay ? i18n("The hourly split was not kept for this day.") : i18n("Part of this period is only known as a monthly total, so some bars are incomplete.")
                wrapMode: Text.WordWrap
                opacity: 0.75
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                Layout.fillWidth: true
            }
        }
    }

    Component {
        id: appsSection

        ColumnLayout {
            spacing: 0

            PlasmaComponents3.Label {
                text: i18n("Most used applications")
                font.bold: true
                bottomPadding: Kirigami.Units.smallSpacing
            }

            AppUsageRows {
                apps: view.report.apps
                Layout.fillWidth: true
            }

            PlasmaExtras.PlaceholderMessage {
                visible: view.report.apps.length === 0
                iconName: "preferences-system-time"
                text: i18n("No usage recorded yet")
                explanation: i18n("Time spent in applications will appear here.")
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.gridUnit * 2
                Layout.bottomMargin: Kirigami.Units.gridUnit * 2
            }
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
                    id: "hero",
                    title: i18n("Total and donut chart"),
                    shown: !view.store || !view.store.config || view.store.config.showHero,
                    content: heroSection
                },
                {
                    id: "screen",
                    title: i18n("Screen"),
                    shown: !!(view.report.screen && view.report.screen.tracked >= 1),
                    content: screenSection
                },
                {
                    id: "categories",
                    title: i18n("Most used categories"),
                    shown: view.report.groups.length > 0,
                    content: categoriesSection
                },
                {
                    id: "chart",
                    title: i18n("Usage chart"),
                    shown: true,
                    content: chartSection
                },
                {
                    id: "apps",
                    title: i18n("Most used applications"),
                    shown: true,
                    content: appsSection
                }
            ]
        }
    }
}
