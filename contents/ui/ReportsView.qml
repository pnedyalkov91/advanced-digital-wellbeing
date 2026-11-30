import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "js/usage.js" as Usage
import "js/layout.js" as Sections
import "components"

// "Reports" tab: pick a period (day, week, month, year), then see its total and
// average, the screen state, the most used categories, a stacked bar chart and the
// applications used. Everything below the period picker scrolls together, and its
// sections can be rearranged (see ReorderableSections).
//
// The first period is one day: today, or another day picked in the Calendar (see
// showDay) or stepped to with the arrows. Emits showCalendar() for the calendar
// button next to the date.
Item {
    id: view

    property var store: null
    // True while the sections are being rearranged (the pencil in the header)
    property bool editMode: false
    // The day shown by the "day" period, as a day key; empty means today (it then
    // follows the clock past midnight)
    property string dayKey: ""

    signal editDone
    signal showCalendar

    readonly property var periods: [
        {
            id: "today",
            label: dayKey === "" ? i18n("Today") : Qt.formatDate(Usage.parseDateKey(dayKey), "d MMM")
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
            unit: "day",
            total: 0,
            average: 0,
            apps: [],
            groups: [],
            screen: {
                on: 0,
                locked: 0,
                off: 0,
                tracked: 0
            }
        })

    readonly property bool isDay: period === "today"
    // The day the "day" period shows
    readonly property string refKey: store ? (isDay && dayKey !== "" ? dayKey : store.todayKey) : ""
    property real previousDaySecs: 0
    // The oldest day with a record: days before it have nothing to show
    property string oldestDay: ""
    readonly property bool canGoPrevious: oldestDay !== "" && refKey > oldestDay
    readonly property bool canGoNext: dayKey !== ""

    // Hours are only kept for the last few days; an older day has no hourly chart
    readonly property bool hasHours: report.bars.some(b => b.secs >= 1)
    readonly property bool showChart: !(isDay && dayKey !== "" && !hasHours)

    readonly property string totalTitle: isDay ? (dayKey === "" ? i18n("Today") : Qt.formatDate(Usage.parseDateKey(dayKey), "d MMM")) : period === "week" ? i18n("Last 7 days") : period === "month" ? i18n("Last 30 days") : i18n("Last 12 months")
    readonly property string averageTitle: isDay ? (dayKey === "" ? i18n("Yesterday") : i18n("Previous day")) : report.unit === "month" ? i18n("Monthly average") : i18n("Daily average")

    function refresh() {
        if (!store) {
            return;
        }
        report = Usage.report(store.records, store.months, refKey, period, store.categories);
        previousDaySecs = Usage.totalFor(store.records, Usage.shiftDateKey(refKey, -1));
        var oldest = store.todayKey;
        for (var k in store.records) {
            if (Usage.has(store.records, k) && k < oldest) {
                oldest = k;
            }
        }
        oldestDay = oldest;
    }

    // Shows one day in the "day" period (a day key)
    function showDay(key) {
        dayKey = store && key === store.todayKey ? "" : key;
        periodIndex = 0;
        refresh();
    }

    function stepDay(delta) {
        showDay(Usage.shiftDateKey(refKey, delta));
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
    onDayKeyChanged: refresh()
    onVisibleChanged: {
        if (visible) {
            refresh();
        }
    }
    Component.onCompleted: refresh()

    // ── The sections ─────────────────────────────────────────────
    Component {
        id: summarySection

        RowLayout {
            StatBlock {
                title: view.totalTitle
                seconds: view.report.total
                Layout.fillWidth: true
            }

            StatBlock {
                title: view.averageTitle
                seconds: view.isDay ? view.previousDaySecs : view.report.average
                Layout.fillWidth: true
            }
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

            UsageBarChart {
                visible: view.showChart
                bars: view.report.bars
                highlightIndex: view.isDay ? (view.dayKey === "" ? new Date().getHours() : -1) : view.report.bars.length - 1
                unit: view.report.unit
                period: view.period
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 7
            }

            PlasmaComponents3.Label {
                visible: !view.showChart
                text: i18n("The hourly split is only kept for the last %1 days.", Usage.HOURLY_KEEP)
                wrapMode: Text.WordWrap
                opacity: 0.75
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                Layout.fillWidth: true
            }

            CategoryLegend {
                groups: view.report.groups
                Layout.fillWidth: true
            }
        }
    }

    Component {
        id: appsSection

        ColumnLayout {
            spacing: 0

            PlasmaComponents3.Label {
                text: i18n("Applications")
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

        // Which day the "day" period shows: step through the days, or pick one in the Calendar
        RowLayout {
            visible: view.isDay
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true

            PlasmaComponents3.ToolButton {
                icon.name: "go-previous"
                display: QQC2.AbstractButton.IconOnly
                text: i18n("Previous day")
                enabled: view.canGoPrevious
                onClicked: view.stepDay(-1)
            }

            PlasmaComponents3.Label {
                text: view.refKey !== "" ? Qt.formatDate(Usage.parseDateKey(view.refKey), Locale.LongFormat) : ""
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PlasmaComponents3.ToolButton {
                icon.name: "go-next"
                display: QQC2.AbstractButton.IconOnly
                text: i18n("Next day")
                enabled: view.canGoNext
                onClicked: view.stepDay(1)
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
                    id: "summary",
                    title: i18n("Total and average"),
                    shown: true,
                    content: summarySection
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
                    title: i18n("Applications"),
                    shown: true,
                    content: appsSection
                }
            ]
        }
    }
}
