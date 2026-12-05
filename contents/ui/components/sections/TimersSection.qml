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

// Daily limits for applications and categories: a card per timer with its
// progress, and an inline editor (a dialog would fight with the popup). A timer is
// either a daily amount of time, or a schedule (days of the week, a start and an
// end time): then it shows its end time and notifies when that arrives, with no
// amount of time.
// Notifications are sent by TimerEngine; this only shows and edits the timers.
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
    // The AppIconCatalog of the store (the icons of the applications the timers limit)
    readonly property var icons: store && store.appIcons ? store.appIcons : null
    // False on the settings page: show each timer's limit and schedule, not its progress
    property bool showProgress: true

    // [{ timer, status, active, scheduleText, endText }] for the timers in the store
    property var rows: []
    // The ids of those timers, in order. The cards are made from this list and
    // each one looks up its row, so the list only changes when a timer is added,
    // removed or moved: refreshing the numbers every second keeps the cards (and
    // the tooltip being shown over their buttons) instead of rebuilding them.
    property var order: []

    // True on the settings page: edits go to the store as they are made and the
    // dialog's Apply button saves them (its Cancel discards them), so the editor
    // has no Save and Cancel buttons of its own.
    property bool liveEditing: false
    // True while the editor is being filled, so that does not count as an edit
    property bool loading: false

    // Where the editor goes among the cards: after the row of the timer being edited,
    // or after all of them (a new timer, or no editor)
    readonly property int editRow: editing && editId !== "" ? order.indexOf(editId) : -1
    readonly property var idsBefore: editRow >= 0 ? order.slice(0, editRow + 1) : order
    readonly property var idsAfter: editRow >= 0 ? order.slice(editRow + 1) : []

    // Editor state. editId is "" for a new timer.
    property bool editing: false
    property string editId: ""
    property int editKind: 0            // 0 = application, 1 = category
    property string editTarget: ""
    property int editHours: 1
    property int editMinutes: 0
    property var appOptions: []
    // True while the list of installed applications is open below the target button
    property bool pickerOpen: false

    readonly property var categoryOptions: Usage.CATEGORY_IDS.filter(id => id !== "other").map(id => ({
                key: id,
                name: names.label(id)
            }))
    readonly property var targetOptions: editKind === 0 ? appOptions : categoryOptions
    readonly property int editLimitSecs: editHours * 3600 + editMinutes * 60
    // The target must belong to the chosen kind: while the kind is being switched
    // the old target does not, and nothing is saved then.
    readonly property bool canSave: editTarget !== "" && hasKey(targetOptions, editTarget) && scheduleEditor.valid && (scheduleEditor.scheduled || editLimitSecs >= Usage.MIN_TIMER_SECS)
    readonly property string editSignature: JSON.stringify([editKind, editTarget, editLimitSecs, scheduleEditor.scheduled, scheduleEditor.schedule])

    onEditSignatureChanged: {
        if (liveEditing && editing && !loading && canSave) {
            save();
        }
    }

    spacing: Kirigami.Units.smallSpacing

    CategoryNames {
        id: names
    }

    ScheduleFormat {
        id: scheduleFormat
    }

    function durationText(secs) {
        return fmtDuration.text(secs);
    }

    function refresh() {
        if (!store) {
            return;
        }
        var day = Usage.has(store.records, store.todayKey) ? store.records[store.todayKey] : null;
        var warn = store.timerWarnMinutes * 60;
        var now = new Date();
        var out = [];
        for (var i = 0; i < store.timers.length; i++) {
            var t = store.timers[i];
            var active = Usage.scheduleActiveAt(t.schedule, now);
            // A timer with a schedule has an end time, not an amount of time
            var status = t.schedule ? Usage.scheduleStatus(t.schedule, now, warn) : Usage.timerStatus(t, Usage.timerUsed(day, store.categories, t, store.todayKey), warn);
            var text = scheduleFormat.summary(t.schedule);
            if (t.schedule && !active) {
                text += " · " + scheduleFormat.nextText(t.schedule, now);
            } else if (t.schedule) {
                text += " · " + i18n("%1 left", durationText(status.remaining));
            }
            out.push({
                timer: t,
                status: status,
                active: active,
                scheduleText: text,
                endText: t.schedule ? scheduleFormat.endText(t.schedule) : ""
            });
        }
        var ids = out.map(r => r.timer.id);
        // Cards of removed timers go first, while their rows still exist
        var kept = order.filter(id => ids.indexOf(id) >= 0);
        if (kept.length !== order.length) {
            order = kept;
        }
        rows = out;
        // Then the cards of new timers, and any change of order
        if (ids.join("|") !== order.join("|")) {
            order = ids;
        }
    }

    function targetName(timer) {
        return timer.kind === "category" ? names.label(timer.target) : timer.name;
    }

    function hasKey(options, key) {
        return options.some(o => o.key === key);
    }

    function indexOfKey(options, key) {
        for (var i = 0; i < options.length; i++) {
            if (options[i].key === key) {
                return i;
            }
        }
        return options.length > 0 ? 0 : -1;
    }

    // An application chosen in the picker: it becomes selectable even though the
    // history does not know it (installed but never used, or found with Browse)
    function pickApp(app) {
        if (!hasKey(appOptions, app.key)) {
            appOptions = appOptions.concat([
                {
                    key: app.key,
                    name: app.name
                }
            ]);
        }
        editTarget = app.key;
        pickerOpen = false;
    }

    function openEditor(timer) {
        loading = true;
        appOptions = store ? store.appChoices() : [];
        editId = timer ? timer.id : "";
        editKind = timer && timer.kind === "category" ? 1 : 0;
        scheduleEditor.load(timer ? timer.schedule : null);
        if (timer) {
            editTarget = timer.target;
            // A timer with a schedule has no amount of time to edit; offer the
            // usual one should the schedule be switched off
            var secs = timer.schedule ? 3600 : timer.limitSecs;
            editHours = Math.floor(secs / 3600);
            editMinutes = Math.floor((secs % 3600) / 60);
            // An app that is no longer in the history must stay selectable
            if (timer.kind === "app" && !hasKey(appOptions, timer.target)) {
                appOptions = appOptions.concat([
                    {
                        key: timer.target,
                        name: timer.name
                    }
                ]);
            }
        } else {
            editTarget = targetOptions.length > 0 ? targetOptions[0].key : "";
            editHours = 1;
            editMinutes = 0;
        }
        loading = false;
        editing = true;
        // A new timer with no application to start from opens the list at once
        pickerOpen = !timer && editKind === 0 && editTarget === "";
        if (pickerOpen) {
            appPicker.open();
        }
        // On the settings page a new timer exists at once, with the first target
        // and the usual amount (nothing yet if no application has been recorded)
        if (liveEditing && !timer) {
            save();
        }
    }

    function save() {
        if (!canSave) {
            return;
        }
        var option = targetOptions[indexOfKey(targetOptions, editTarget)];
        var schedule = scheduleEditor.schedule;
        // With a schedule the timer's "amount" is just the length of its window
        var limit = schedule !== null ? (schedule.toHour - schedule.fromHour) * 3600 : editLimitSecs;
        var id = editId !== "" ? editId : Usage.newTimerId();
        store.saveTimer({
            id: id,
            kind: editKind === 0 ? "app" : "category",
            target: editTarget,
            name: option ? option.name : editTarget,
            limitSecs: limit,
            schedule: schedule
        });
        if (liveEditing) {
            // Later edits change this timer rather than adding another
            editId = id;
        } else {
            editing = false;
        }
    }

    Connections {
        target: section.store
        function onRevisionChanged() {
            section.refresh();
        }
        function onTimersChanged() {
            section.refresh();
        }
    }
    function loadIcons() {
        if (icons) {
            icons.load();
        }
    }
    onIconsChanged: loadIcons()

    Component.onCompleted: {
        loadIcons();
        refresh();
    }

    // A schedule opens and closes with the clock, not with new usage
    Timer {
        interval: 30000
        repeat: true
        running: section.visible
        onTriggered: section.refresh()
    }

    // ── Header ──────────────────────────────────────────────────────
    GroupHeader {
        title: i18n("Timers")
        Layout.fillWidth: true

        PlasmaComponents3.ToolButton {
            visible: !section.editing
            icon.name: "list-add"
            text: i18n("Add timer")
            onClicked: section.openEditor(null)
        }
    }

    PlasmaComponents3.Label {
        visible: section.rows.length === 0 && !section.editing
        Layout.fillWidth: true
        text: i18n("No timers yet. Add a daily limit for an application or a category and you will get a notification when it is nearly used up and when it ends.")
        wrapMode: Text.WordWrap
        opacity: 0.75
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }

    // ── Timer cards ─────────────────────────────────────────────────
    // The editor opens right below the timer being edited, so the cards are in two
    // lists: up to and including that one, then the rest. A new timer's editor
    // comes after all of them.
    Component {
        id: cardDelegate

        Rectangle {
            id: card

            // The timer's id; its row is looked up in the section's rows
            required property string modelData

            // (refresh() removes the cards of removed timers before the rows go, and
            // makes the cards of new ones after the rows are there)
            readonly property var row: section.rows.find(r => r.timer.id === modelData)

            readonly property var timer: row.timer
            readonly property var status: row.status
            readonly property color levelColor: status.level === "over" ? Kirigami.Theme.negativeTextColor : status.level === "warn" ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor

            // What the tooltip of the timer says
            function tipText() {
                var lines = [section.targetName(timer) + " (" + (timer.kind === "category" ? i18n("category") : i18n("application")) + ")"]
                if (timer.schedule) {
                    lines.push(row.scheduleText)
                    lines.push(row.active ? i18n("Running now, %1 left", section.durationText(status.remaining)) : i18n("Not running now"))
                } else {
                    lines.push(i18n("Limit: %1 a day", section.durationText(status.limit)))
                    if (section.showProgress) {
                        lines.push(i18n("Used: %1", section.durationText(status.used)))
                        lines.push(status.level === "over" ? i18n("Over the limit by %1", section.durationText(status.used - status.limit)) : i18n("Left: %1", section.durationText(status.remaining)))
                        lines.push(i18n("Counted since the timer was set or last reset"))
                    }
                }
                return lines.join("\n")
            }

            Layout.fillWidth: true
            implicitHeight: cardContent.implicitHeight + Kirigami.Units.largeSpacing * 2
            radius: Kirigami.Units.largeSpacing
            color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
            // A timer outside its schedule is not running right now
            opacity: row.active || !section.showProgress ? 1 : 0.6

            RowLayout {
                id: cardContent
                anchors {
                    fill: parent
                    margins: Kirigami.Units.largeSpacing
                }
                spacing: Kirigami.Units.largeSpacing

                Kirigami.Icon {
                    source: card.timer.kind === "category" ? Usage.CATEGORY_ICONS[card.timer.target] || "applications-other" : (section.icons ? section.icons.iconFor(card.timer.target) : card.timer.target)
                    fallback: "application-x-executable"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                }

                ColumnLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true

                    // The details, while the pointer is over the timer (not its buttons)
                    HoverHandler {
                        id: infoHover
                    }
                    PlasmaComponents3.ToolTip.text: card.tipText()
                    PlasmaComponents3.ToolTip.visible: infoHover.hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay

                    RowLayout {
                        Layout.fillWidth: true

                        PlasmaComponents3.Label {
                            text: section.targetName(card.timer)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        PlasmaComponents3.Label {
                            text: card.timer.schedule ? (card.row.active ? i18n("Ends at %1", card.row.endText) : i18n("Until %1", card.row.endText)) : !section.showProgress ? i18n("Limit %1", section.durationText(card.status.limit)) : card.status.level === "over" ? i18n("Limit reached") : i18n("%1 of %2", section.durationText(card.status.used), section.durationText(card.status.limit))
                            color: card.status.level === "ok" || !section.showProgress ? Kirigami.Theme.textColor : card.levelColor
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
                            width: parent.width * card.status.fraction
                            height: parent.height
                            radius: height / 2
                            color: card.levelColor
                        }
                    }

                    PlasmaComponents3.Label {
                        visible: !!card.timer.schedule
                        text: card.row.scheduleText
                        elide: Text.ElideRight
                        opacity: 0.75
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        Layout.fillWidth: true
                    }
                }

                // Only for a daily amount of time: a schedule has nothing to count
                PlasmaComponents3.ToolButton {
                    visible: section.showProgress && !card.timer.schedule
                    enabled: card.status.used > 0
                    icon.name: "view-refresh"
                    display: QQC2.AbstractButton.IconOnly
                    text: i18n("Reset timer")
                    PlasmaComponents3.ToolTip.text: text
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: section.store.resetTimer(card.timer.id)
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "document-edit"
                    display: QQC2.AbstractButton.IconOnly
                    text: i18n("Edit timer")
                    PlasmaComponents3.ToolTip.text: text
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: {
                        // On the settings page the editor opens and closes with this button
                        if (section.liveEditing && section.editing && section.editId === card.timer.id) {
                            section.editing = false;
                        } else {
                            section.openEditor(card.timer);
                        }
                    }
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "edit-delete"
                    display: QQC2.AbstractButton.IconOnly
                    text: i18n("Delete timer")
                    PlasmaComponents3.ToolTip.text: text
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: {
                        if (section.editing && section.editId === card.timer.id) {
                            section.editing = false;
                        }
                        section.store.removeTimer(card.timer.id);
                    }
                }
            }
        }
    }

    Repeater {
        model: section.idsBefore
        delegate: cardDelegate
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
                text: section.editId === "" ? i18n("New timer") : i18n("Edit timer")
                font.bold: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.ComboBox {
                    id: kindBox
                    model: [i18n("Application"), i18n("Category")]
                    currentIndex: section.editKind
                    onActivated: index => {
                        section.editKind = index;
                        section.editTarget = section.targetOptions.length > 0 ? section.targetOptions[0].key : "";
                        section.pickerOpen = index === 0 && section.editTarget === "";
                        if (section.pickerOpen) {
                            appPicker.open();
                        }
                    }
                }

                PlasmaComponents3.ComboBox {
                    id: targetBox
                    visible: section.editKind === 1
                    Layout.fillWidth: true
                    model: section.categoryOptions
                    textRole: "name"
                    currentIndex: section.indexOfKey(section.categoryOptions, section.editTarget)
                    onActivated: index => section.editTarget = section.categoryOptions[index].key
                }

                // The application: opens the list of every installed application
                PlasmaComponents3.Button {
                    id: appButton

                    readonly property string appName: {
                        var i = section.appOptions.findIndex(o => o.key === section.editTarget);
                        return i >= 0 ? section.appOptions[i].name : "";
                    }
                    readonly property string appIcon: appPicker.iconFor(section.editTarget)

                    visible: section.editKind === 0
                    Layout.fillWidth: true
                    icon.name: appIcon.indexOf("file:") === 0 ? "" : (appIcon !== "" ? appIcon : "application-x-executable")
                    icon.source: appIcon.indexOf("file:") === 0 ? appIcon : ""
                    text: appName !== "" ? appName : i18n("Choose an application…")
                    checkable: true
                    checked: section.pickerOpen
                    onToggled: {
                        section.pickerOpen = checked;
                        if (checked) {
                            appPicker.open();
                        }
                    }
                }
            }

            // What Browse found, once the list has closed
            PlasmaComponents3.Label {
                visible: section.editKind === 0 && appPicker.browsedText !== "" && !section.pickerOpen
                text: appPicker.browsedText
                wrapMode: Text.WordWrap
                color: Kirigami.Theme.neutralTextColor
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                Layout.fillWidth: true
            }

            AppPicker {
                id: appPicker
                visible: section.editKind === 0 && section.pickerOpen
                recent: section.appOptions
                selectedKey: section.editTarget
                onPicked: app => section.pickApp(app)
                onBrowsingChanged: {
                    // The file chooser is a window of its own: do not let the popup
                    // close when it takes the focus
                    if (section.store && section.store.popupPinned !== undefined) {
                        section.store.popupPinned = browsing;
                    }
                }
                Layout.fillWidth: true
            }

            // With a schedule the end time is the limit; there is no amount of time
            RowLayout {
                visible: !scheduleEditor.scheduled
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    text: i18n("Daily limit:")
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

    Repeater {
        model: section.idsAfter
        delegate: cardDelegate
    }
}
