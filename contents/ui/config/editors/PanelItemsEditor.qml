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
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../controls"
import "../../js/panel.js" as Panel

// The list of what the panel can show (Appearance > Panel > Items): each item is one
// line that can be turned on or off, dragged by its handle to a new place, and has a few
// options of its own (js/panel.js says what they mean), in columns that line up from
// item to item. `value` is the saved list; every change is handed to the owner as
// edited(text) to save.
ColumnLayout {
    id: editor

    property string value: ""

    signal edited(string value)

    // True while a change made here is on its way to `value`: the list is then already
    // right and is not built again (which would also throw away the rows under the
    // pointer)
    property bool _internal: false

    spacing: 0

    // One line of the list and the room between two lines
    readonly property real lineHeight: Kirigami.Units.gridUnit * 2.6
    readonly property real lineGap: Kirigami.Units.smallSpacing
    readonly property real step: lineHeight + lineGap

    function title(key) {
        switch (key) {
        case "screenTime":
            return i18n("Screen time");
        case "goal":
            return i18n("Screen goal");
        case "timers":
            return i18n("Timers");
        case "topApps":
            return i18n("Top applications");
        case "focus":
            return i18n("Focus timer");
        default:
            return i18n("Top categories");
        }
    }

    function icon(key) {
        switch (key) {
        case "screenTime":
            return "preferences-system-time";
        case "goal":
            return "flag";
        case "timers":
            return "chronometer";
        case "topApps":
            return "applications-all";
        case "focus":
            return "appointment-soon";
        default:
            return "view-list-icons";
        }
    }

    // What "show the name" means for each item (the tooltip of the Name box)
    function nameText(key) {
        switch (key) {
        case "screenTime":
            return i18n("Put “Screen time” in front of the time");
        case "goal":
            return i18n("Put “Goal” in front of the goal");
        case "timers":
            return i18n("Show the name of the timer. A timer with neither icon nor name shows it anyway.");
        case "topApps":
            return i18n("Show the name of the application. An application with neither icon nor name shows it anyway.");
        case "focus":
            return i18n("Put “Focus” or “Break” in front of the time. With neither icon nor name it shows it anyway. Shown only while a focus session or break is running.");
        default:
            return i18n("Show the name of the category. A category with neither icon nor name shows it anyway.");
        }
    }

    function load() {
        var list = Panel.parse(value);
        var rows = [];
        for (var i = 0; i < list.length; i++) {
            rows.push({
                key: list[i].id,
                place: i,
                shown: list[i].enabled,
                withIcon: list[i].icon,
                withName: list[i].label,
                howMany: list[i].count,
                format: list[i].mode
            });
        }
        // The same number of lines: change them where they are (no lines are torn down)
        if (items.count === rows.length) {
            for (var j = 0; j < rows.length; j++) {
                items.set(j, rows[j]);
            }
            return;
        }
        items.clear();
        for (var k = 0; k < rows.length; k++) {
            items.append(rows[k]);
        }
    }

    // Put the line of model row `row` at `to`; the lines between move over by one.
    // The rows of the model never move (the lines would be made again, in the middle of
    // a drag): each has a place, and a line lies at place * step.
    function place(row, to) {
        var from = items.get(row).place;
        if (from === to) {
            return;
        }
        for (var i = 0; i < items.count; i++) {
            var at = items.get(i).place;
            if (i === row) {
                items.setProperty(i, "place", to);
            } else if (from < to && at > from && at <= to) {
                items.setProperty(i, "place", at - 1);
            } else if (from > to && at >= to && at < from) {
                items.setProperty(i, "place", at + 1);
            }
        }
    }

    function commit() {
        var rows = [];
        for (var n = 0; n < items.count; n++) {
            rows.push(items.get(n));
        }
        rows.sort(function (a, b) {
            return a.place - b.place;
        });
        var list = [];
        for (var i = 0; i < rows.length; i++) {
            var row = rows[i];
            list.push({
                id: row.key,
                enabled: row.shown,
                icon: row.withIcon,
                label: row.withName,
                count: row.howMany,
                mode: row.format
            });
        }
        _internal = true;
        edited(Panel.serialize(list));
        _internal = false;
    }

    Component.onCompleted: load()
    onValueChanged: if (!_internal) {
        load();
    }

    ListModel {
        id: items
    }

    // The lines lie at fixed places (index * step), so that the one being dragged can
    // follow the pointer while the others make room for it
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(0, items.count * editor.step - editor.lineGap)

        Repeater {
            model: items

            delegate: QQC2.Frame {
                id: card

                required property int index
                required property string key
                required property int place
                required property bool shown
                required property bool withIcon
                required property bool withName
                required property int howMany
                required property string format

                // While dragged the line follows the pointer instead of its place
                property bool dragging: false
                property real dragY: 0
                property real dragStartY: 0

                width: parent.width
                height: editor.lineHeight
                y: dragging ? dragY : place * editor.step
                z: dragging ? 10 : 0
                topPadding: 0
                bottomPadding: 0
                leftPadding: Kirigami.Units.smallSpacing
                rightPadding: Kirigami.Units.largeSpacing

                Behavior on y {
                    enabled: !card.dragging
                    NumberAnimation {
                        duration: Kirigami.Units.shortDuration
                        easing.type: Easing.OutCubic
                    }
                }

                // Lifted a little while it is dragged
                opacity: dragging ? 0.9 : 1

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    // The handle: drag it to move the item
                    Kirigami.Icon {
                        source: "handle-sort"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        Layout.alignment: Qt.AlignVCenter

                        HoverHandler {
                            cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        }

                        DragHandler {
                            target: null
                            xAxis.enabled: false
                            cursorShape: Qt.ClosedHandCursor

                            onActiveChanged: {
                                if (active) {
                                    card.dragStartY = card.place * editor.step;
                                    card.dragY = card.dragStartY;
                                    card.dragging = true;
                                } else {
                                    card.dragging = false;
                                    editor.commit();
                                }
                            }

                            onActiveTranslationChanged: {
                                if (!active) {
                                    return;
                                }
                                var top = 0;
                                var bottom = (items.count - 1) * editor.step;
                                card.dragY = Math.max(top, Math.min(bottom, card.dragStartY + activeTranslation.y));
                                var to = Math.round(card.dragY / editor.step);
                                editor.place(card.index, to);
                            }
                        }
                    }

                    // Turn the item on or off
                    LabeledSwitch {
                        text: editor.title(card.key)
                        checked: card.shown
                        Layout.alignment: Qt.AlignVCenter
                        Layout.minimumWidth: Kirigami.Units.gridUnit * 6
                        onToggled: {
                            items.setProperty(card.index, "shown", checked);
                            editor.commit();
                        }
                    }

                    // The options, each in a column of its own (empty where an item
                    // has none) so they line up from line to line
                    RowLayout {
                        enabled: card.shown
                        spacing: Kirigami.Units.smallSpacing
                        Layout.alignment: Qt.AlignVCenter

                        PlasmaComponents3.CheckBox {
                            text: i18n("Icon")
                            checked: card.withIcon
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                            Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                            onToggled: {
                                items.setProperty(card.index, "withIcon", checked);
                                editor.commit();
                            }
                        }

                        PlasmaComponents3.CheckBox {
                            text: i18n("Name")
                            checked: card.withName
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                            Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                            onToggled: {
                                items.setProperty(card.index, "withName", checked);
                                editor.commit();
                            }
                            PlasmaComponents3.ToolTip.text: editor.nameText(card.key)
                            PlasmaComponents3.ToolTip.visible: hovered
                            PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                        }

                        // How many (timers, applications, categories)
                        RowLayout {
                            spacing: Kirigami.Units.smallSpacing
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 7.4
                            Layout.minimumWidth: Kirigami.Units.gridUnit * 7.4
                            Layout.maximumWidth: Kirigami.Units.gridUnit * 7.4

                            PlasmaComponents3.Label {
                                visible: Panel.hasCount(card.key)
                                text: i18n("Up to:")
                            }

                            PlasmaComponents3.SpinBox {
                                visible: Panel.hasCount(card.key)
                                from: 1
                                to: Panel.MAX_COUNT
                                value: card.howMany
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 4.8
                                onValueModified: {
                                    items.setProperty(card.index, "howMany", value);
                                    editor.commit();
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }

                        // Used / limit, or time left (goal and timers)
                        Item {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 7
                            Layout.minimumWidth: Kirigami.Units.gridUnit * 7
                            Layout.preferredHeight: formatBox.implicitHeight

                            PlasmaComponents3.ComboBox {
                                id: formatBox

                                visible: Panel.hasMode(card.key)
                                anchors.left: parent.left
                                anchors.right: parent.right
                                model: [i18n("Used / limit"), i18n("Time left")]
                                currentIndex: card.format === "left" ? 1 : 0
                                onActivated: index => {
                                    items.setProperty(card.index, "format", index === 1 ? "left" : "used");
                                    editor.commit();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
