import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "js/usage.js" as Usage
import "js/formatters.js" as Fmt
import "components"

// "Calendar" tab: one month at a time, a ring for each day with an arc for its
// screen time. The arc is the share of the daily screen goal that was used (the
// full circle is the goal); without a goal (or with a scheduled one, which has no
// amount of time) it is the share of the month's busiest day. Clicking a day
// emits dayPicked(key) to show its report.
//
// Full daily records are only kept for a while (see Usage.DAILY_KEEP); older days
// are left empty and only add to the month's total.
Item {
    id: view

    property var store: null

    signal dayPicked(string key)

    // The month shown, "YYYY-MM"; empty until the store is known (then this month)
    property string month: ""
    property string earliestMonth: ""

    // The shown month
    property real monthSecs: 0          // everything in it, folded days included
    property real recordedSecs: 0       // only the days that are held one by one
    property int activeDays: 0
    property real busiestSecs: 0
    property bool hasFoldedDays: false

    readonly property real goalSecs: store && store.goalSecs > 0 && !store.goalSchedule ? store.goalSecs : 0
    readonly property string thisMonth: store ? Usage.monthKey(store.todayKey) : ""
    readonly property bool canGoPrevious: earliestMonth !== "" && month > earliestMonth
    readonly property bool canGoNext: thisMonth !== "" && month < thisMonth

    // Size of a day cell. Taken from the page's explicit width, not from a layout
    // that is still being sized.
    readonly property real cellGap: 2
    readonly property real cellW: Math.max(0, Math.floor((column.width - cellGap * 6) / 7))
    readonly property real cellH: Math.min(cellW, Math.round(Kirigami.Units.gridUnit * 3.1))

    ListModel {
        id: cells
    }

    function durationText(secs) {
        return Fmt.formatDuration(secs, i18nc("Abbreviation for hours, e.g. 2h 5m", "h"), i18nc("Abbreviation for minutes, e.g. 2h 5m", "m"), i18nc("Abbreviation for seconds, e.g. 45s", "s"));
    }

    function pad2(n) {
        return n < 10 ? "0" + n : "" + n;
    }

    // The days of the month as cells, with empty ones before the first day (so it
    // falls on the right weekday) and after the last (to end the week)
    function buildCells() {
        var records = store.records;
        var parts = month.split("-");
        var year = parseInt(parts[0], 10);
        var mon = parseInt(parts[1], 10);
        var count = new Date(year, mon, 0).getDate();
        var offset = (new Date(year, mon - 1, 1).getDay() - Qt.locale().firstDayOfWeek + 7) % 7;
        var list = [];
        var i;
        for (i = 0; i < offset; i++) {
            list.push({
                key: "",
                dayNum: 0,
                secs: 0,
                has: false,
                future: false,
                today: false
            });
        }
        var sum = 0;
        var busiest = 0;
        var active = 0;
        for (var d = 1; d <= count; d++) {
            var key = month + "-" + pad2(d);
            var secs = Usage.totalFor(records, key);
            list.push({
                key: key,
                dayNum: d,
                secs: secs,
                has: Usage.has(records, key),
                future: key > store.todayKey,
                today: key === store.todayKey
            });
            sum += secs;
            busiest = Math.max(busiest, secs);
            if (secs >= 1) {
                active++;
            }
        }
        while (list.length % 7 !== 0) {
            list.push({
                key: "",
                dayNum: 0,
                secs: 0,
                has: false,
                future: false,
                today: false
            });
        }

        recordedSecs = sum;
        busiestSecs = busiest;
        activeDays = active;
        hasFoldedDays = Usage.has(store.months, month);
        monthSecs = sum + Usage.totalFor(store.months, month);

        var scale = goalSecs > 0 ? goalSecs : busiest;
        for (i = 0; i < list.length; i++) {
            var c = list[i];
            var fraction = scale > 0 ? Math.min(1, c.secs / scale) : 0;
            // Any usage shows as an arc, however small
            c.fraction = c.secs >= 1 ? Math.max(fraction, 0.04) : 0;
            c.over = goalSecs > 0 && c.secs >= goalSecs;
        }
        return list;
    }

    // Updates the model in place when the days are the same, so the rings are not
    // rebuilt on every refresh
    function syncModel(list) {
        var same = list.length === cells.count;
        for (var i = 0; same && i < list.length; i++) {
            same = cells.get(i).key === list[i].key;
        }
        if (!same) {
            cells.clear();
            for (var n = 0; n < list.length; n++) {
                cells.append(list[n]);
            }
            return;
        }
        for (var j = 0; j < list.length; j++) {
            var c = list[j];
            if (c.key === "") {
                continue;
            }
            cells.set(j, c);
        }
    }

    function findEarliestMonth() {
        var first = thisMonth;
        for (var k in store.records) {
            if (Usage.has(store.records, k) && Usage.monthKey(k) < first) {
                first = Usage.monthKey(k);
            }
        }
        for (var m in store.months) {
            if (Usage.has(store.months, m) && m < first) {
                first = m;
            }
        }
        return first;
    }

    function refresh() {
        if (!store || thisMonth === "") {
            return;
        }
        if (month === "") {
            month = thisMonth;
            // The change of month refreshes
            return;
        }
        try {
            earliestMonth = findEarliestMonth();
            syncModel(buildCells());
        } catch (e) {
            console.warn("DigitalWellbeing: could not build the calendar:", e);
        }
    }

    function shiftMonth(delta) {
        month = Usage.shiftMonthKey(month, delta);
    }

    Connections {
        target: view.store
        function onRevisionChanged() {
            if (view.visible) {
                view.refresh();
            }
        }
    }

    onMonthChanged: refresh()
    onStoreChanged: refresh()
    onThisMonthChanged: refresh()
    onVisibleChanged: {
        if (visible) {
            refresh();
        }
    }
    Component.onCompleted: refresh()

    Flickable {
        id: scroll
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: column.implicitHeight

        QQC2.ScrollBar.vertical: QQC2.ScrollBar {
            policy: QQC2.ScrollBar.AsNeeded
        }

        ScrollGap {
            id: scrollGap
            flickable: scroll
        }

        ColumnLayout {
            id: column
            width: scroll.width - scrollGap.current
            spacing: Kirigami.Units.largeSpacing

            // ── Month ────────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.ToolButton {
                    icon.name: "go-previous"
                    display: QQC2.AbstractButton.IconOnly
                    text: i18n("Previous month")
                    enabled: view.canGoPrevious
                    onClicked: view.shiftMonth(-1)
                }

                PlasmaComponents3.Label {
                    text: view.month !== "" ? Qt.formatDate(Usage.parseMonthKey(view.month), "MMMM yyyy") : ""
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "go-next"
                    display: QQC2.AbstractButton.IconOnly
                    text: i18n("Next month")
                    enabled: view.canGoNext
                    onClicked: view.shiftMonth(1)
                }
            }

            RowLayout {
                visible: view.monthSecs >= 1
                Layout.fillWidth: true

                StatBlock {
                    title: i18n("This month")
                    seconds: view.monthSecs
                    Layout.fillWidth: true
                }

                StatBlock {
                    title: i18n("Daily average")
                    seconds: view.activeDays > 0 ? view.recordedSecs / view.activeDays : 0
                    Layout.fillWidth: true
                }
            }

            // ── Weekdays and days ────────────────────────────────────
            ColumnLayout {
                id: calendar

                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true

                Row {
                    spacing: view.cellGap
                    Layout.alignment: Qt.AlignHCenter

                    Repeater {
                        model: 7

                        delegate: PlasmaComponents3.Label {
                            required property int index

                            width: view.cellW
                            text: Qt.locale().dayName((Qt.locale().firstDayOfWeek + index) % 7, Locale.ShortFormat)
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.75
                        }
                    }
                }

                Grid {
                    columns: 7
                    columnSpacing: view.cellGap
                    rowSpacing: view.cellGap
                    Layout.alignment: Qt.AlignHCenter

                    Repeater {
                        model: cells

                        delegate: Item {
                            id: cell

                            required property string key
                            required property int dayNum
                            required property real secs
                            required property bool has
                            required property bool future
                            required property bool today
                            required property real fraction
                            required property bool over

                            // Days with nothing recorded (before the first record, or
                            // folded into their month) have nothing to open
                            readonly property bool clickable: key !== "" && !future && (has || today)

                            width: view.cellW
                            height: view.cellH

                            // Empty cells stay (invisible items would not take their place)
                            Item {
                                anchors.fill: parent
                                visible: cell.key !== ""

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Kirigami.Units.smallSpacing
                                    color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                                    visible: area.containsMouse && cell.clickable
                                }

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: ring.width * 0.7
                                    height: width
                                    radius: width / 2
                                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.2)
                                    visible: cell.today
                                }

                                DayRing {
                                    id: ring
                                    anchors.centerIn: parent
                                    width: Math.min(parent.width, parent.height) - 2
                                    height: width
                                    fraction: cell.fraction
                                    trackColor: Qt.alpha(Kirigami.Theme.textColor, cell.future ? 0.05 : 0.12)
                                    arcColor: cell.over ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor
                                }

                                PlasmaComponents3.Label {
                                    anchors.centerIn: parent
                                    text: cell.dayNum
                                    font.bold: cell.today
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    opacity: cell.future || (!cell.has && !cell.today) ? 0.4 : 1
                                }

                                MouseArea {
                                    id: area
                                    anchors.fill: parent
                                    enabled: cell.clickable
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: view.dayPicked(cell.key)

                                    PlasmaComponents3.ToolTip.visible: containsMouse && cell.key !== "" && !cell.future
                                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                                    PlasmaComponents3.ToolTip.text: cell.key !== "" ? Qt.formatDate(Usage.parseDateKey(cell.key), Locale.LongFormat) + "\n" + (cell.secs >= 1 ? view.durationText(cell.secs) : i18n("No usage recorded")) : ""
                                }
                            }
                        }
                    }
                }
            }

            PlasmaComponents3.Label {
                visible: view.activeDays === 0
                text: i18n("No usage recorded in this month.")
                horizontalAlignment: Text.AlignHCenter
                opacity: 0.75
                Layout.fillWidth: true
            }

            // ── What the arcs mean ───────────────────────────────────
            PlasmaComponents3.Label {
                text: view.goalSecs > 0 ? i18n("A full circle is your daily goal of %1.", view.durationText(view.goalSecs)) : i18n("A full circle is the busiest day of the month.")
                wrapMode: Text.WordWrap
                opacity: 0.75
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                visible: view.hasFoldedDays
                text: i18n("Older days of this month are only kept as part of the monthly total.")
                wrapMode: Text.WordWrap
                opacity: 0.75
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                Layout.fillWidth: true
            }
        }
    }
}
