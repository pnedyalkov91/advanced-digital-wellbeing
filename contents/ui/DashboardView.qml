import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "js/usage.js" as Usage
import "js/layout.js" as Sections
import "components"

// "Dashboard" tab: today's screen time with its donut chart, the goal and timers,
// today's top categories, a few top apps and a calendar. Full history is in Reports.
//
// The sections can be rearranged (see ReorderableSections).
// Emits showReports() when the user asks for the full list, and showDay(key) for a
// day picked in the calendar.
Item {
    id: view

    // Injected from FullRepresentation
    property var store: null
    // True while the sections are being rearranged (the pencil in the header)
    property bool editMode: false

    signal showReports
    signal showDay(string key)
    signal editDone

    // Scrolls to the calendar, on this month
    function revealCalendar() {
        sections.scrollTo("calendar");
    }

    // Usage.report() for today, and its top apps
    property real todaySecs: 0
    property real yesterdaySecs: 0
    property var todayApps: []
    property var groups: []
    property var screen: ({
            on: 0,
            locked: 0,
            off: 0,
            tracked: 0
        })
    property var hourBars: []
    property var topApps: []
    // How many applications the "Top applications" section lists (a setting)
    readonly property int topAppsCount: store && store.config && store.config.topAppsCount > 0 ? store.config.topAppsCount : 3

    function refresh() {
        if (!store) {
            return;
        }
        var today = Usage.report(store.records, store.months, store.todayKey, "today", store.categories);
        todaySecs = today.total;
        yesterdaySecs = Usage.totalFor(store.records, Usage.shiftDateKey(store.todayKey, -1));
        todayApps = today.apps;
        groups = today.groups;
        screen = today.screen;
        hourBars = today.bars;
        topApps = today.apps.slice(0, view.topAppsCount);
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

    DurationFormat {
        id: fmtDuration
    }

    // ── The sections ─────────────────────────────────────────────
    Component {
        id: heroSection

        HeroSection {
            apps: view.todayApps
            totalSecs: view.todaySecs
            title: i18n("Screen time today")
            compareText: view.yesterdaySecs >= 1 ? i18n("Yesterday: %1", fmtDuration.text(view.yesterdaySecs)) : ""
        }
    }

    Component {
        id: screenSection

        ScreenStats {
            screen: view.screen
            title: i18n("Screen today")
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
        id: categoriesSection

        CategoryCards {
            groups: view.groups
        }
    }

    Component {
        id: hoursSection

        ColumnLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: i18n("Today by hour")
                font.bold: true
            }

            UsageBarChart {
                bars: view.hourBars
                unit: "hour"
                highlightIndex: new Date().getHours()
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 6
            }
        }
    }

    Component {
        id: topSection

        ColumnLayout {
            spacing: 0

            RowLayout {
                visible: view.topApps.length > 0
                Layout.fillWidth: true

                PlasmaComponents3.Label {
                    text: i18n("Top applications")
                    font.bold: true
                    Layout.fillWidth: true
                }

                PlasmaComponents3.ToolButton {
                    text: i18n("See all")
                    onClicked: view.showReports()
                }
            }

            Repeater {
                model: view.topApps

                delegate: AppUsageDelegate {
                    required property var modelData

                    Layout.fillWidth: true
                    appKey: modelData.key
                    appName: modelData.name
                    secs: modelData.secs
                    fraction: modelData.fraction
                }
            }

            PlasmaComponents3.Label {
                visible: view.topApps.length === 0
                text: i18n("No usage recorded yet")
                opacity: 0.75
                Layout.alignment: Qt.AlignHCenter
            }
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
                id: "hero",
                title: i18n("Total and donut chart"),
                shown: !view.store || !view.store.config || view.store.config.showHero,
                content: heroSection
            },
            {
                id: "screen",
                title: i18n("Screen today"),
                shown: !!(view.screen && view.screen.tracked >= 1),
                content: screenSection
            },
            {
                id: "goal",
                title: i18n("Screen goal"),
                shown: true,
                content: goalSection
            },
            {
                id: "timers",
                title: i18n("Timers"),
                shown: true,
                content: timersSection
            },
            {
                id: "categories",
                title: i18n("Today by category"),
                shown: view.groups.length > 0,
                content: categoriesSection
            },
            {
                id: "hours",
                title: i18n("Today by hour"),
                shown: view.groups.length > 0,
                content: hoursSection
            },
            {
                id: "top",
                title: i18n("Top applications"),
                shown: true,
                content: topSection
            },
            {
                id: "calendar",
                title: i18n("Calendar"),
                shown: true,
                content: calendarSection
            }
        ]
    }
}
