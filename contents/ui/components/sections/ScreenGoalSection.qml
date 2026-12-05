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
import "../format"
import "../widgets"
import "../../js/usage.js" as Usage

// The daily screen time goal: how much of it today's screen time has used, with
// an inline editor (a dialog would fight with the popup), laid out like the
// timers. The goal is either an amount of screen time per day, or a schedule (days
// of the week, a start and an end time): then it shows its end time and notifies
// when that arrives, with no amount of time.
// Notifications are sent by TimerEngine; this only shows and edits the goal.
//
// Used both in the popup and on the settings page. `store` is the UsageStore, or
// an adapter with the same members (see configTimers.qml); the settings page has
// no usage to show, so it sets showProgress to false.
ColumnLayout {
    DurationFormat {
        id: fmtDuration
    }

    id: section

    property var store: null
    // False on the settings page: show the goal and its schedule, not its progress
    property bool showProgress: true

    // Today's screen time since the goal was set (the day's total,
    // minus what was already used when the goal was saved)
    property real usedSecs: 0

    // True on the settings page: edits go to the store as they are made and the
    // dialog's Apply button saves them (its Cancel discards them), so the editor
    // has no Save and Cancel buttons of its own.
    property bool liveEditing: false
    // True while the editor is being filled, so that does not count as an edit
    property bool loading: false

    // Editor state
    property bool editing: false
    property int editHours: 2
    property int editMinutes: 0

    readonly property bool hasGoal: store !== null && store.goalSecs > 0
    readonly property int editLimitSecs: editHours * 3600 + editMinutes * 60
    readonly property bool canSave: scheduleEditor.valid && (scheduleEditor.scheduled || editLimitSecs >= Usage.MIN_TIMER_SECS)
    // A goal with a schedule has an end time instead of an amount of time
    readonly property bool scheduled: hasGoal && !!store.goalSchedule
    // Whether the goal's schedule is running right now; refreshed with the usage
    property bool active: true
    property string scheduleText: ""
    property string endText: ""
    property var scheduleStatus: null
    readonly property var status: scheduled && scheduleStatus !== null ? scheduleStatus : hasGoal ? Usage.goalStatus(store.goalSecs, usedSecs, store.timerWarnMinutes * 60) : ({
            used: usedSecs,
            limit: 0,
            remaining: 0,
            fraction: 0,
            level: "ok"
        })
    readonly property color levelColor: status.level === "over" ? Kirigami.Theme.negativeTextColor : status.level === "warn" ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor

    spacing: Kirigami.Units.smallSpacing

    readonly property string editSignature: JSON.stringify([editLimitSecs, scheduleEditor.scheduled, scheduleEditor.schedule])
    onEditSignatureChanged: {
        if (liveEditing && editing && !loading && canSave) {
            save();
        }
    }
    onHasGoalChanged: {
        if (liveEditing && !hasGoal) {
            editing = false;
        }
    }

    // What the tooltip of the goal card says
    function tipText() {
        var lines = []
        if (scheduled) {
            lines.push(scheduleText)
            lines.push(active ? i18n("Running now, %1 left", durationText(status.remaining)) : i18n("Not running now"))
        } else {
            lines.push(i18n("Goal: %1 of screen time a day", durationText(status.limit)))
            if (showProgress) {
                lines.push(i18n("Used: %1", durationText(status.used)))
                lines.push(status.level === "over" ? i18n("Over the goal by %1", durationText(status.used - status.limit)) : i18n("Left: %1", durationText(status.remaining)))
                lines.push(i18n("Counted since the goal was set or last reset"))
            }
        }
        return lines.join("\n")
    }

    function durationText(secs) {
        return fmtDuration.text(secs);
    }

    ScheduleFormat {
        id: scheduleFormat
    }

    function refresh() {
        if (!store) {
            return;
        }
        usedSecs = Usage.goalUsed(store.records, store.todayKey, store.goalBaseSecs, store.goalBaseDay, store.goalSchedule);
        var now = new Date();
        var schedule = store.goalSchedule;
        active = Usage.scheduleActiveAt(schedule, now);
        scheduleStatus = schedule ? Usage.scheduleStatus(schedule, now, store.timerWarnMinutes * 60) : null;
        endText = schedule ? scheduleFormat.endText(schedule) : "";
        var text = scheduleFormat.summary(schedule);
        if (schedule && !active) {
            text += " · " + scheduleFormat.nextText(schedule, now);
        } else if (schedule) {
            text += " · " + i18n("%1 left", durationText(scheduleStatus.remaining));
        }
        scheduleText = text;
    }

    function openEditor() {
        // A goal with a schedule has no amount of time to edit; offer the usual one
        // should the schedule be switched off
        var secs = hasGoal && !store.goalSchedule ? store.goalSecs : 2 * 3600;
        loading = true;
        editHours = Math.floor(secs / 3600);
        editMinutes = Math.floor((secs % 3600) / 60);
        scheduleEditor.load(hasGoal ? store.goalSchedule : null);
        loading = false;
        editing = true;
        // On the settings page a new goal exists at once, with the usual amount
        if (liveEditing && !hasGoal) {
            save();
        }
    }

    function save() {
        if (!canSave) {
            return;
        }
        var schedule = scheduleEditor.schedule;
        // With a schedule the goal's "amount" is just the length of its window
        var secs = schedule !== null ? (schedule.toHour - schedule.fromHour) * 3600 : editLimitSecs;
        store.setGoal(secs, schedule);
        if (!liveEditing) {
            editing = false;
        }
    }

    Connections {
        target: section.store
        function onRevisionChanged() {
            section.refresh();
        }
        function onGoalSecsChanged() {
            section.refresh();
        }
        function onGoalBaseSecsChanged() {
            section.refresh();
        }
        function onGoalBaseDayChanged() {
            section.refresh();
        }
        function onGoalScheduleChanged() {
            section.refresh();
        }
    }
    Component.onCompleted: refresh()

    // A schedule opens and closes with the clock, not with new usage
    Timer {
        interval: 30000
        repeat: true
        running: section.visible
        onTriggered: section.refresh()
    }

    // ── Header ──────────────────────────────────────────────────────
    GroupHeader {
        title: i18n("Screen goal")
        Layout.fillWidth: true

        PlasmaComponents3.ToolButton {
            visible: !section.hasGoal && !section.editing
            icon.name: "list-add"
            text: i18n("Set goal")
            onClicked: section.openEditor()
        }
    }

    PlasmaComponents3.Label {
        visible: !section.hasGoal && !section.editing
        Layout.fillWidth: true
        text: i18n("No goal yet. Set a daily screen time goal and you will get a notification when you are nearly there and when you reach it.")
        wrapMode: Text.WordWrap
        opacity: 0.75
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    // ── Goal card ───────────────────────────────────────────────────
    Rectangle {
        visible: section.hasGoal && (section.liveEditing || !section.editing)
        Layout.fillWidth: true
        implicitHeight: cardContent.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: Kirigami.Units.largeSpacing
        color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
        // A goal outside its schedule is not running right now
        opacity: section.active || !section.showProgress ? 1 : 0.6

        RowLayout {
            id: cardContent
            anchors {
                fill: parent
                margins: Kirigami.Units.largeSpacing
            }
            spacing: Kirigami.Units.largeSpacing

            Kirigami.Icon {
                source: section.status.level === "over" ? "dialog-warning" : "flag"
                fallback: "preferences-system-time"
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            }

            ColumnLayout {
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true

                // The details, while the pointer is over the goal (not its buttons)
                HoverHandler {
                    id: infoHover
                }
                PlasmaComponents3.ToolTip.text: section.tipText()
                PlasmaComponents3.ToolTip.visible: infoHover.hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay

                RowLayout {
                    Layout.fillWidth: true

                    PlasmaComponents3.Label {
                        text: i18n("Daily screen time")
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    PlasmaComponents3.Label {
                        text: section.scheduled ? (section.active ? i18n("Ends at %1", section.endText) : i18n("Until %1", section.endText)) : !section.showProgress ? i18n("Goal %1", section.durationText(section.status.limit)) : section.status.level === "over" ? i18n("Goal reached") : i18n("%1 of %2", section.durationText(section.status.used), section.durationText(section.status.limit))
                        color: section.status.level === "ok" || !section.showProgress ? Kirigami.Theme.textColor : section.levelColor
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                    }
                }

                Rectangle {
                    visible: section.showProgress
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 0.4)
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.1)

                    Rectangle {
                        width: parent.width * section.status.fraction
                        height: parent.height
                        radius: height / 2
                        color: section.levelColor
                    }
                }

                PlasmaComponents3.Label {
                    visible: !!(section.store && section.store.goalSchedule)
                    text: section.scheduleText
                    elide: Text.ElideRight
                    opacity: 0.75
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    Layout.fillWidth: true
                }
            }

            // Only for a daily amount of time: a schedule has nothing to count
            PlasmaComponents3.ToolButton {
                visible: section.showProgress && !section.scheduled
                enabled: section.status.used > 0
                icon.name: "view-refresh"
                display: QQC2.AbstractButton.IconOnly
                text: i18n("Reset goal")
                PlasmaComponents3.ToolTip.text: text
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                onClicked: section.store.resetGoal()
            }

            PlasmaComponents3.ToolButton {
                icon.name: "document-edit"
                display: QQC2.AbstractButton.IconOnly
                text: i18n("Edit goal")
                PlasmaComponents3.ToolTip.text: text
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                onClicked: {
                    // On the settings page the editor opens and closes with this button
                    if (section.liveEditing && section.editing) {
                        section.editing = false;
                    } else {
                        section.openEditor();
                    }
                }
            }

            PlasmaComponents3.ToolButton {
                icon.name: "edit-delete"
                display: QQC2.AbstractButton.IconOnly
                text: i18n("Delete goal")
                PlasmaComponents3.ToolTip.text: text
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                onClicked: section.store.clearGoal()
            }
        }
    }

    // ── Editor ──────────────────────────────────────────────────────
    Rectangle {
        visible: section.editing
        Layout.fillWidth: true
        implicitHeight: editorContent.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: Kirigami.Units.largeSpacing
        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.12)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.5)

        ColumnLayout {
            id: editorContent
            anchors {
                fill: parent
                margins: Kirigami.Units.largeSpacing
            }
            spacing: Kirigami.Units.largeSpacing

            PlasmaComponents3.Label {
                text: section.hasGoal ? i18n("Edit screen goal") : i18n("New screen goal")
                font.bold: true
            }

            // With a schedule the end time is the goal; there is no amount of time
            RowLayout {
                visible: !scheduleEditor.scheduled
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    text: i18n("Daily screen time:")
                }

                PlasmaComponents3.SpinBox {
                    from: 0
                    to: 23
                    value: section.editHours
                    onValueModified: section.editHours = value
                }

                PlasmaComponents3.Label {
                    text: i18nc("Unit next to the hours box of a limit", "hours")
                }

                PlasmaComponents3.SpinBox {
                    from: 0
                    to: 59
                    value: section.editMinutes
                    onValueModified: section.editMinutes = value
                }

                PlasmaComponents3.Label {
                    text: i18nc("Unit next to the minutes box of a limit", "minutes")
                }
            }

            ScheduleEditor {
                id: scheduleEditor
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                visible: !scheduleEditor.scheduled
                text: section.liveEditing ? i18n("Counts from the moment you press Apply.") : i18n("Counts from the moment you save it.")
                opacity: 0.75
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                Layout.fillWidth: true
            }

            RowLayout {
                visible: !section.liveEditing
                Layout.fillWidth: true

                Item {
                    Layout.fillWidth: true
                }

                PlasmaComponents3.Button {
                    text: i18n("Cancel")
                    onClicked: section.editing = false
                }

                PlasmaComponents3.Button {
                    text: i18n("Save")
                    enabled: section.canSave
                    highlighted: true
                    onClicked: section.save()
                }
            }
        }
    }
}
