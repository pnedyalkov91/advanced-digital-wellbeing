import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "js/usage.js" as Usage
import "components"

// "Week" tab: totals, a bar per day, and the apps of the last 7 days.
// Everything scrolls together (the summary and chart are the list's header).
Item {
    id: view

    property var store: null

    property var weekDays: []
    property real weekTotal: 0
    property real weekAverage: 0

    function refresh() {
        if (!store) {
            return;
        }
        var days = Usage.dailyTotals(store.records, store.todayKey, 7);
        var total = 0;
        var activeDays = 0;
        for (var i = 0; i < days.length; i++) {
            total += days[i].secs;
            if (days[i].secs >= 1) {
                activeDays++;
            }
        }
        weekDays = days;
        weekTotal = total;
        weekAverage = activeDays > 0 ? total / activeDays : 0;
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

    AppUsageList {
        id: weekList
        anchors.fill: parent
        store: view.store
        rangeDays: 7

        listHeader: Component {
            ColumnLayout {
                width: weekList.width
                spacing: Kirigami.Units.largeSpacing

                RowLayout {
                    Layout.fillWidth: true

                    StatBlock {
                        title: i18n("Last 7 days")
                        seconds: view.weekTotal
                        Layout.fillWidth: true
                    }

                    StatBlock {
                        title: i18n("Daily average")
                        seconds: view.weekAverage
                        Layout.fillWidth: true
                    }
                }

                WeekChart {
                    days: view.weekDays
                    todayKey: view.store ? view.store.todayKey : ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 7
                }

                PlasmaComponents3.Label {
                    text: i18n("Most used applications")
                    font.bold: true
                    bottomPadding: Kirigami.Units.smallSpacing
                }
            }
        }
    }
}
