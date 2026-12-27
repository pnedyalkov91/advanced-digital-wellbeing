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
import "../../look"
import "../../js/usage.js" as Usage

// Choosing the due date of a task, shown under the task: quick choices and one month at
// a time. `due` and `today` are "YYYY-MM-DD" (`due` may be ""); picked(due) says what was
// chosen, "" to remove the date.
ColumnLayout {
    id: picker

    property string due: ""
    property string today: ""
    signal picked(string due)

    // The month shown, "YYYY-MM"
    property string month: Usage.monthKey(due !== "" ? due : today !== "" ? today : Usage.dateKey(Date.now()))

    // The days of the month, with 0 for the blanks before the first and after the last
    readonly property var days: {
        var parts = month.split("-");
        var year = parseInt(parts[0], 10);
        var mon = parseInt(parts[1], 10);
        var count = new Date(year, mon, 0).getDate();
        var offset = (new Date(year, mon - 1, 1).getDay() - Qt.locale().firstDayOfWeek + 7) % 7;
        var list = [];
        for (var i = 0; i < offset; i++) {
            list.push(0);
        }
        for (var d = 1; d <= count; d++) {
            list.push(d);
        }
        while (list.length % 7 !== 0) {
            list.push(0);
        }
        return list;
    }

    function keyOf(day) {
        return month + "-" + (day < 10 ? "0" + day : day);
    }

    spacing: Kirigami.Units.smallSpacing

    Flow {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Button {
            objectName: "dueToday"
            text: i18n("Today")
            onClicked: picker.picked(picker.today)
        }

        PlasmaComponents3.Button {
            objectName: "dueTomorrow"
            text: i18n("Tomorrow")
            onClicked: picker.picked(Usage.shiftDateKey(picker.today, 1))
        }

        PlasmaComponents3.Button {
            objectName: "dueWeek"
            text: i18n("In a week")
            onClicked: picker.picked(Usage.shiftDateKey(picker.today, 7))
        }

        PlasmaComponents3.Button {
            objectName: "dueNone"
            visible: picker.due !== ""
            text: i18n("No due date")
            icon.name: "edit-clear"
            onClicked: picker.picked("")
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.ToolButton {
            objectName: "duePreviousMonth"
            icon.name: "go-previous"
            Accessible.name: i18n("Previous month")
            onClicked: picker.month = Usage.shiftMonthKey(picker.month, -1)
        }

        PlasmaComponents3.Label {
            text: Look.formatDate(Usage.parseMonthKey(picker.month), "month")
            horizontalAlignment: Text.AlignHCenter
            Layout.preferredWidth: Kirigami.Units.gridUnit * 9
        }

        PlasmaComponents3.ToolButton {
            objectName: "dueNextMonth"
            icon.name: "go-next"
            Accessible.name: i18n("Next month")
            onClicked: picker.month = Usage.shiftMonthKey(picker.month, 1)
        }
    }

    GridLayout {
        Layout.alignment: Qt.AlignHCenter
        columns: 7
        columnSpacing: 0
        rowSpacing: 0

        Repeater {
            model: 7

            PlasmaComponents3.Label {
                required property int index
                text: Qt.locale().dayName((Qt.locale().firstDayOfWeek + index) % 7, Locale.ShortFormat)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.65
                Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 2.2)
            }
        }

        Repeater {
            model: picker.days

            PlasmaComponents3.ToolButton {
                id: cell

                required property int modelData
                readonly property string key: modelData > 0 ? picker.keyOf(modelData) : ""

                objectName: modelData > 0 ? "due" + key : ""
                text: modelData > 0 ? modelData : ""
                enabled: modelData > 0
                opacity: modelData > 0 ? 1 : 0
                checkable: true
                checked: key !== "" && key === picker.due
                font.bold: key !== "" && key === picker.today
                Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 2.2)
                Accessible.name: modelData > 0 ? Look.formatDate(Usage.parseDateKey(key), "long") : ""
                // (a click would end the binding of `checked`)
                onClicked: {
                    var chosen = key;
                    checked = Qt.binding(() => cell.key !== "" && cell.key === picker.due);
                    picker.picked(chosen);
                }
            }
        }
    }
}
