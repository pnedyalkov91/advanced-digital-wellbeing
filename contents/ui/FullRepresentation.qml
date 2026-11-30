import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "js/usage.js" as Usage
import "components"

// Popup content, laid out like the Advanced Weather Widget's FullView:
// header row, three-column hero, pill tab bar, lazily built tab pages.
Item {
    id: full

    // Injected from main.qml
    property var store: null
    property var tracker: null

    // Tabs, in display order. The StackLayout below keeps the same order.
    readonly property var tabModel: [
        {
            id: "dashboard",
            label: i18n("Dashboard")
        },
        {
            id: "calendar",
            label: i18n("Calendar")
        },
        {
            id: "reports",
            label: i18n("Reports")
        }
    ]
    readonly property int tabDashboard: 0
    readonly property int tabCalendar: 1
    readonly property int tabReports: 2
    property int activeTab: tabDashboard
    // A day picked in the Calendar before the Reports page was built; shown once it is
    property string pendingDay: ""
    // The sections of the shown tab can be rearranged while this is on; it ends
    // when another tab is opened
    property bool editMode: false
    onActiveTabChanged: editMode = false

    Layout.minimumWidth: Kirigami.Units.gridUnit * 26
    Layout.minimumHeight: Kirigami.Units.gridUnit * 30
    Layout.preferredWidth: Kirigami.Units.gridUnit * 30
    Layout.preferredHeight: Kirigami.Units.gridUnit * 35
    clip: true

    ColumnLayout {
        anchors {
            fill: parent
            topMargin: 14
            leftMargin: 16
            rightMargin: 16
            bottomMargin: 8
        }
        spacing: 0

        // ── Header: date on the left, pause hint on the right ─────────
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "preferences-system-time"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.alignment: Qt.AlignVCenter
            }

            PlasmaComponents3.Label {
                text: full.store ? Qt.formatDate(Usage.parseDateKey(full.store.todayKey), Locale.LongFormat) : ""
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                visible: full.tracker !== null && full.tracker.locked
                text: i18n("Paused while the screen is locked")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
            }

            // Turns the shown tab into edit mode: move its sections around
            PlasmaComponents3.ToolButton {
                // The Calendar has no sections to move
                visible: full.activeTab !== full.tabCalendar
                icon.name: "edit-entry"
                checkable: true
                checked: full.editMode
                onToggled: full.editMode = checked
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2
                PlasmaComponents3.ToolTip.text: full.editMode ? i18n("Finish rearranging") : full.activeTab === full.tabDashboard ? i18n("Rearrange the Dashboard") : i18n("Rearrange the Reports")
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }

        Item {
            Layout.preferredHeight: 8
        }

        // ── Hero ──────────────────────────────────────────────────────
        HeroSection {
            store: full.store
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 6.7)
        }

        Item {
            Layout.preferredHeight: 12
        }

        // ── Tab bar (only worth showing with more than one tab) ───────
        PillTabBar {
            visible: full.tabModel.length > 1
            model: full.tabModel
            currentIndex: full.activeTab
            onTabSelected: index => full.activeTab = index
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.9)
        }

        Item {
            Layout.preferredHeight: 10
        }

        // ── Tab pages ─────────────────────────────────────────────────
        // Each page is built by a Loader the first time its tab is shown and
        // stays alive afterwards, so the popup opens with only the first page.
        StackLayout {
            id: tabContent
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: full.activeTab

            // Dashboard
            Item {
                id: dashboardTab

                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: dashboardTab.StackLayout.isCurrentItem || item !== null
                    sourceComponent: DashboardView {
                        store: full.store
                        editMode: full.editMode && full.activeTab === full.tabDashboard
                        onEditDone: full.editMode = false
                        onShowReports: {
                            // The full list of today is the first period of Reports
                            if (reportsLoader.item) {
                                reportsLoader.item.showDay(full.store.todayKey);
                            }
                            full.activeTab = full.tabReports;
                        }
                    }
                }
            }

            // Calendar
            Item {
                id: calendarTab

                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: calendarTab.StackLayout.isCurrentItem || item !== null
                    sourceComponent: CalendarView {
                        store: full.store
                        onDayPicked: key => {
                            if (reportsLoader.item) {
                                reportsLoader.item.showDay(key);
                            } else {
                                full.pendingDay = key;
                            }
                            full.activeTab = full.tabReports;
                        }
                    }
                }
            }

            // Reports
            Item {
                id: reportsTab

                Loader {
                    id: reportsLoader
                    anchors.fill: parent
                    asynchronous: true
                    active: reportsTab.StackLayout.isCurrentItem || item !== null
                    sourceComponent: ReportsView {
                        store: full.store
                        editMode: full.editMode && full.activeTab === full.tabReports
                        onEditDone: full.editMode = false
                        onShowCalendar: full.activeTab = full.tabCalendar
                    }
                    onLoaded: {
                        if (full.pendingDay !== "") {
                            item.showDay(full.pendingDay);
                            full.pendingDay = "";
                        }
                    }
                }
            }
        }
    }
}
