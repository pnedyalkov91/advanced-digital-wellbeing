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
import org.kde.kirigami as Kirigami
import "../../look"
import "../charts/pie"
import "../format"
import "../widgets"
import "../../js/usage.js" as Usage

// A calendar section of the Dashboard: one month at a time, with a donut on each
// day like the one in the donut charts (the day's applications, same colors). Clicking a
// day emits dayPicked(key) to show its report.
//
// Full daily records are only kept for a while (see Usage.DAILY_KEEP); older days
// have no donut and only add to the month's total.
//
// It does not scroll: it is a section of a page that scrolls as a whole, and it is
// as wide as that page makes it.
ColumnLayout {
    id: view
    DurationFormat {
        id: fmtDuration
    }

    property var store: null

    signal dayPicked(string key)

    spacing: Kirigami.Units.largeSpacing

    // The month shown, "YYYY-MM"; empty until the store's date is known (then this month)
    property string month: ""
    property string earliestMonth: ""

    // The shown month
    property real monthSecs: 0          // everything in it, folded days included
    property real recordedSecs: 0       // only the days that are held one by one
    property int activeDays: 0
    property bool hasFoldedDays: false

    readonly property string thisMonth: store ? Usage.monthKey(store.todayKey) : ""
    readonly property bool canGoPrevious: earliestMonth !== "" && month > earliestMonth
    readonly property bool canGoNext: thisMonth !== "" && month < thisMonth

    // Size of a day cell, from this section's width
    readonly property real cellGap: 2
    readonly property real cellW: Math.max(0, Math.floor((width - cellGap * 6) / 7))
    readonly property real cellH: Math.min(cellW, Math.round(Kirigami.Units.gridUnit * 3.1))

    ListModel {
        id: cells
    }

    function durationText(secs) {
        return fmtDuration.text(secs);
    }

    function pad2(n) {
        return n < 10 ? "0" + n : "" + n;
    }

    // What the tooltip of a day says: the date, its screen time and its five most
    // used applications
    function tipFor(key, secs) {
        if (key === "") {
            return "";
        }
        var lines = [Look.formatDate(Usage.parseDateKey(key), "long")];
        if (secs < 1) {
            lines.push(i18n("No usage recorded"));
            return lines.join("\n");
        }
        lines.push(i18n("Screen time: %1", durationText(secs)));
        var apps = Usage.appsForRange(store.records, key, 1).slice(0, 5);
        if (apps.length > 0) {
            lines.push(i18n("Top applications:"));
        }
        for (var i = 0; i < apps.length; i++) {
            lines.push((apps[i].name || apps[i].key) + ": " + durationText(apps[i].secs));
        }
        return lines.join("\n");
    }

    // A day's donut as DayRing takes it
    function ringSpec(key) {
        var apps = Usage.appsForRange(store.records, key, 1);
        var slices = Usage.donutSlices(apps, "other", Look.piePalette, Look.appOverrides);
        return JSON.stringify(slices.map(s => [s.fraction, s.color]));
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
                today: false,
                ring: "[]"
            });
        }
        var sum = 0;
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
                today: key === store.todayKey,
                ring: secs >= 1 ? ringSpec(key) : "[]"
            });
            sum += secs;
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
                today: false,
                ring: "[]"
            });
        }

        recordedSecs = sum;
        activeDays = active;
        hasFoldedDays = Usage.has(store.months, month);
        monthSecs = sum + Usage.totalFor(store.months, month);
        return list;
    }

    // Updates the model in place when the days are the same, so the donuts are not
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
            if (list[j].key !== "") {
                cells.set(j, list[j]);
            }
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

    // ── Title ────────────────────────────────────────────────────
    GroupHeader {
        title: i18n("Calendar")
        Layout.fillWidth: true
    }

    // ── Month ────────────────────────────────────────────────────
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
            text: view.month !== "" ? Look.formatDate(Usage.parseMonthKey(view.month), "month") : ""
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

    // ── Weekdays and days ────────────────────────────────────────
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
                required property string ring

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

                    // Today: the hole of the donut is tinted
                    Rectangle {
                        anchors.centerIn: parent
                        width: dayRing.width * 0.6
                        height: width
                        radius: width / 2
                        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.25)
                        visible: cell.today
                    }

                    DayRing {
                        id: dayRing
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) - 2
                        height: width
                        spec: cell.ring
                        trackColor: Qt.alpha(Kirigami.Theme.textColor, cell.future ? 0.04 : 0.08)
                        otherColor: Qt.alpha(Kirigami.Theme.textColor, 0.35)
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
                        // Every day shows its tooltip, but only days with something
                        // recorded can be opened
                        hoverEnabled: true
                        cursorShape: cell.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (cell.clickable) {
                                view.dayPicked(cell.key);
                            }
                        }

                        // The text is made when the pointer enters (not by a binding on
                        // containsMouse): a tooltip that opens before its text is set
                        // shows an empty box. It is kept after the pointer leaves, so
                        // the tooltip does not turn empty while it fades out.
                        property string tipText: ""
                        onEntered: tipText = view.tipFor(cell.key, cell.secs)

                        Connections {
                            target: cell
                            function onSecsChanged() {
                                // Today keeps growing while the pointer rests on it
                                if (area.containsMouse) {
                                    area.tipText = view.tipFor(cell.key, cell.secs);
                                }
                            }
                        }

                        PlasmaComponents3.ToolTip.visible: containsMouse && tipText !== "" && cell.key !== "" && !cell.future
                        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                        PlasmaComponents3.ToolTip.text: tipText
                    }
                }
            }
        }
    }

    // ── Notes ────────────────────────────────────────────────────
    PlasmaComponents3.Label {
        visible: view.activeDays === 0
        text: i18n("No usage recorded in this month.")
        horizontalAlignment: Text.AlignHCenter
        opacity: 0.75
        Layout.fillWidth: true
    }

    PlasmaComponents3.Label {
        text: i18n("Each circle shows how the day was split between applications, like the one above.")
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
