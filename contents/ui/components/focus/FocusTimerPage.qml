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
import "../format"
import "../sections"
import "../widgets"
import "../../look"
import "../../js/usage.js" as Usage

// The timer page of the Focus tab: the ring with the time left, the buttons, the
// sessions of the cycle, today's totals and the latest sessions.
// `engine` is the FocusEngine; this only shows it and calls its actions.
ColumnLayout {
    id: page

    property var engine: null
    // The music player (FocusSounds in main.qml); null: no music button
    property var music: null

    readonly property bool breakPhase: engine !== null && engine.shownPhase !== "focus"
    readonly property color phaseColor: breakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.highlightColor
    // Sessions of the cycle that are done: a long break is the end of a full cycle
    readonly property int cycleDone: engine === null ? 0 : engine.shownPhase === "long" ? engine.cycleLength : engine.cycle

    readonly property string subtitle: {
        if (engine === null) {
            return "";
        }
        if (engine.paused) {
            return engine.pausedByLock ? i18n("Paused while the screen is locked") : i18n("Paused");
        }
        if (engine.breakWaiting) {
            return i18n("Waiting for you to start it");
        }
        if (engine.inBreak) {
            return i18n("Take a moment away from the screen");
        }
        return i18n("Session %1 of %2", engine.cycle + 1, engine.cycleLength);
    }

    // The tabs above the ring: what Start begins, in this order
    readonly property var modes: ["focus", "short", "long"]
    readonly property var modeTabs: [
        {
            label: i18n("Focus")
        },
        {
            label: i18n("Short break")
        },
        {
            label: i18n("Long break")
        }
    ]

    // The task choices of the box: no task, then the open tasks
    readonly property var taskChoices: engine ? [{ id: 0, title: i18n("No task") }].concat(engine.openTasks) : []
    readonly property int taskIndex: {
        if (engine) {
            for (var i = 1; i < taskChoices.length; i++) {
                if (taskChoices[i].id === engine.activeTaskId) {
                    return i;
                }
            }
        }
        return 0;
    }

    // The length of what starts next can be set: nothing runs or waits
    readonly property bool canSetLength: engine !== null && engine.idle
    // What the wheel has turned so far (a touchpad sends many small steps)
    property real wheelCollected: 0

    // The mouse wheel or the touchpad: one minute for each notch, five with Shift. Many
    // small steps are added up until they make a notch; a mouse without notches sends
    // pixels only, then 40 pixels count as a notch. Returns nothing; the event is accepted.
    function handleWheel(event) {
        event.accepted = true;
        if (!canSetLength) {
            return;
        }
        var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y * 3;
        wheelCollected += delta;
        var step = (event.modifiers & Qt.ShiftModifier) ? 5 : 1;
        while (wheelCollected >= 120) {
            changeLength(step);
            wheelCollected -= 120;
        }
        while (wheelCollected <= -120) {
            changeLength(-step);
            wheelCollected += 120;
        }
    }

    // Longer or shorter by `minutes`, within what the engine allows
    function changeLength(minutes) {
        if (!canSetLength) {
            return;
        }
        engine.setLength(Math.max(1, Math.min(engine.maxMinutes, engine.lengthMinutes + minutes)));
    }

    // The latest sessions, newest first: [{ started, ended, secs, completed }]
    property var recent: []

    function reload() {
        recent = engine ? engine.recentSessions(5) : [];
    }

    spacing: Kirigami.Units.largeSpacing

    DurationFormat {
        id: fmtDuration
    }

    Connections {
        target: page.engine
        function onHistoryRevisionChanged() {
            page.reload();
        }
    }
    Component.onCompleted: reload()

    // No database: the timer works, but nothing is remembered
    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: page.engine !== null && !page.engine.historyAvailable
        type: Kirigami.MessageType.Warning
        text: i18n("The sessions cannot be stored (the database module of Qt is missing or refused a write). The timer works, but it is forgotten when the shell restarts.")
    }

    // ── Focus | Short break | Long break ─────────────────────────
    // They choose what Start begins; while a phase runs or is paused they only show it
    PillTabBar {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.7)
        model: page.modeTabs
        currentIndex: page.engine ? Math.max(0, page.modes.indexOf(page.engine.shownPhase)) : 0
        enabled: page.engine !== null && page.engine.idle
        opacity: enabled ? 1 : 0.6
        onTabSelected: index => page.engine.selectPhase(page.modes[index])
    }

    // ── The ring ─────────────────────────────────────────────────
    FocusRing {
        objectName: "ring"
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Kirigami.Units.smallSpacing
        implicitWidth: Kirigami.Units.gridUnit * 12
        progress: page.engine ? page.engine.progress : 0
        color: page.phaseColor

        // The mouse wheel or the touchpad changes the length of what starts next, while
        // the timer is not running (see handleWheel); otherwise the page scrolls
        wheelEnabled: page.canSetLength
        onWheeled: event => page.handleWheel(event)

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: page.engine ? page.engine.phaseIcon : "chronometer"
                color: page.phaseColor
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            }

            PlasmaComponents3.Label {
                text: page.engine ? page.engine.phaseTitle : ""
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            // − time +: the buttons are there while the timer is not running
            RowLayout {
                Layout.fillWidth: true
                spacing: 0

                PlasmaComponents3.ToolButton {
                    visible: page.canSetLength
                    icon.name: "list-remove"
                    autoRepeat: true
                    onClicked: page.changeLength(-1)
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.text: i18n("One minute less (or scroll down over the circle)")
                }

                PlasmaComponents3.Label {
                    text: page.engine ? page.engine.clockText : ""
                    font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 2.6)
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    opacity: page.engine && page.engine.paused ? 0.55 : 1
                    fontSizeMode: Text.HorizontalFit
                    minimumPointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.5)
                    Layout.fillWidth: true
                }

                PlasmaComponents3.ToolButton {
                    visible: page.canSetLength
                    icon.name: "list-add"
                    autoRepeat: true
                    onClicked: page.changeLength(1)
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.text: i18n("One minute more (or scroll up over the circle)")
                }
            }

            PlasmaComponents3.Label {
                text: page.subtitle
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                Layout.fillWidth: true
            }
        }
    }

    // ── The length of what starts next ───────────────────────────
    // It is set with the buttons in the circle or the scroll wheel, for the next phase only;
    // the lengths of the settings stay as they are
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Kirigami.Units.smallSpacing
        visible: page.engine !== null && page.engine.lengthChosen

        PlasmaComponents3.Label {
            text: page.engine ? i18n("Only for this one. The default in the Focus settings stays %1 minutes.", page.engine.defaultMinutes) : ""
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.65
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            Layout.maximumWidth: Kirigami.Units.gridUnit * 14
        }

        PlasmaComponents3.ToolButton {
            icon.name: "edit-undo"
            onClicked: page.engine.setLength(0)
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.text: page.engine ? i18n("Back to %1 minutes, the length in the settings", page.engine.defaultMinutes) : ""
        }
    }

    // ── Buttons ──────────────────────────────────────────────────
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Button {
            readonly property var e: page.engine

            text: !e ? "" : e.running ? i18n("Pause") : e.paused ? i18n("Resume") : e.breakWaiting ? i18n("Start break") : i18n("Start focus")
            icon.name: e && e.running ? "media-playback-pause" : "media-playback-start"
            highlighted: true
            onClicked: e.toggle()
        }

        PlasmaComponents3.Button {
            text: i18n("Stop")
            icon.name: "media-playback-stop"
            visible: page.engine !== null && page.engine.phase === "focus"
            onClicked: page.engine.stop()
        }

        PlasmaComponents3.Button {
            text: i18n("Skip break")
            icon.name: "media-skip-forward"
            visible: page.engine !== null && page.engine.canSkipBreak
            onClicked: page.engine.skipBreak()
        }
    }

    // ── The task the focus sessions are for ──────────────────────
    // "No task", then the open tasks of the Tasks sub-tab
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Kirigami.Units.smallSpacing
        visible: page.engine !== null && page.engine.tasksEnabled && page.engine.tasksAvailable

        PlasmaComponents3.Label {
            text: i18n("Task:")
            visible: page.engine !== null && page.engine.openTasks.length > 0
        }

        PlasmaComponents3.ComboBox {
            id: taskBox
            visible: page.engine !== null && page.engine.openTasks.length > 0
            Layout.maximumWidth: Kirigami.Units.gridUnit * 16
            model: page.taskChoices
            textRole: "title"
            onActivated: index => page.engine.selectTask(page.taskChoices[index].id)

            // The box goes back to its first entry whenever its model is replaced (the
            // tasks are read again), so the chosen task is put back after every change
            // instead of being bound once
            function show() {
                Qt.callLater(function () {
                    taskBox.currentIndex = page.taskIndex;
                });
            }
            Component.onCompleted: show()
            onModelChanged: show()
            onCountChanged: show()

            Connections {
                target: page
                function onTaskIndexChanged() {
                    taskBox.show();
                }
            }
        }

        PlasmaComponents3.Label {
            visible: page.engine !== null && page.engine.openTasks.length === 0
            text: i18n("No open tasks. Add some in the Tasks tab to count the sessions for them.")
            opacity: 0.65
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
        }
    }

    // ── Music ────────────────────────────────────────────────────
    // What is played is chosen here or in the Focus settings (it is the same choice)
    PlasmaComponents3.ComboBox {
        id: soundBox
        objectName: "soundBox"
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: Kirigami.Units.gridUnit * 13
        visible: musicRow.visible

        readonly property var entries: page.music === null ? [] : page.music.playable.map(x => ({
                        id: x.id,
                        title: x.title
                    })).concat([
            {
                id: 0,
                title: i18n("All sounds, one after the other")
            }
        ])
        readonly property int chosen: {
            if (page.music === null) {
                return -1;
            }
            var id = page.music.playAll ? 0 : (page.music.selected !== null ? page.music.selected.id : 0);
            for (var i = 0; i < entries.length; i++) {
                if (entries[i].id === id) {
                    return i;
                }
            }
            return -1;
        }

        model: entries.map(x => x.title)
        onActivated: index => page.music.choose(entries[index].id)

        // A ComboBox goes back to the first entry when its list is replaced, so the
        // choice is put back after every change (like the task box above)
        function show() {
            Qt.callLater(function () {
                soundBox.currentIndex = soundBox.chosen;
            });
        }
        Component.onCompleted: show()
        onModelChanged: show()
        onCountChanged: show()
        onChosenChanged: show()
    }

    RowLayout {
        id: musicRow
        Layout.alignment: Qt.AlignHCenter
        spacing: Kirigami.Units.smallSpacing
        visible: page.music !== null && page.engine !== null && page.engine.soundsEnabled && page.music.playerAvailable && page.music.playlist.length > 0

        PlasmaComponents3.Button {
            readonly property bool on: page.music !== null && page.music.playing
            text: on ? i18n("Pause music") : i18n("Play music")
            icon.name: on ? "media-playback-pause" : "audio-headphones"
            onClicked: page.music.toggle()
        }

        // With the whole list: which of them it is
        PlasmaComponents3.Label {
            visible: page.music !== null && page.music.playAll && page.music.current !== null
            text: visible ? page.music.current.title : ""
            elide: Text.ElideRight
            opacity: 0.65
            Layout.maximumWidth: Kirigami.Units.gridUnit * 9
        }

        PlasmaComponents3.ToolButton {
            visible: page.music !== null && page.music.playAll && page.music.playlist.length > 1
            icon.name: "media-skip-forward"
            onClicked: page.music.skip(1)
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.text: i18n("Next sound")
        }
    }

    PlasmaComponents3.Label {
        visible: page.music !== null && page.music.error !== ""
        text: page.music ? i18n("This sound could not be played: %1", page.music.error) : ""
        color: Kirigami.Theme.negativeTextColor
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth: true
    }

    // ── The cycle: a dot for each session before the long break ──
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Kirigami.Units.smallSpacing
        visible: page.engine !== null

        Repeater {
            model: page.engine ? page.engine.cycleLength : 0

            Rectangle {
                required property int index

                readonly property bool done: index < page.cycleDone
                readonly property bool current: !done && index === page.cycleDone && page.engine.phase === "focus"

                Layout.preferredWidth: Kirigami.Units.gridUnit * 0.6
                Layout.preferredHeight: Layout.preferredWidth
                radius: width / 2
                color: done ? page.phaseColor : "transparent"
                border.width: 1
                border.color: done || current ? page.phaseColor : Qt.alpha(Kirigami.Theme.textColor, 0.35)
            }
        }
    }

    PlasmaComponents3.Label {
        text: i18np("%1 focus session until the long break", "%1 focus sessions until the long break", page.engine ? Math.max(0, page.engine.cycleLength - page.cycleDone) : 0)
        visible: page.engine !== null && page.cycleDone < page.engine.cycleLength
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.65
        Layout.alignment: Qt.AlignHCenter
    }

    // ── Today ────────────────────────────────────────────────────
    GroupHeader {
        title: i18n("Today")
        Layout.fillWidth: true
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing * 2

        Item {
            Layout.fillWidth: true
        }

        StatBlock {
            title: i18n("Focus time")
            seconds: page.engine ? page.engine.todaySecs : 0
            accent: Kirigami.Theme.highlightColor
        }

        ColumnLayout {
            spacing: 1

            PlasmaComponents3.Label {
                text: i18n("Finished sessions")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
                Layout.alignment: Qt.AlignHCenter
            }

            PlasmaComponents3.Label {
                text: page.engine ? page.engine.todayCompleted : 0
                font.bold: true
                font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.4)
                Layout.alignment: Qt.AlignHCenter
            }
        }

        Item {
            Layout.fillWidth: true
        }
    }

    // ── Latest sessions ──────────────────────────────────────────
    GroupHeader {
        title: i18n("Latest sessions")
        visible: page.recent.length > 0
        Layout.fillWidth: true
    }

    Repeater {
        model: page.recent

        ColumnLayout {
            id: row

            required property var modelData
            readonly property date startDate: new Date(modelData.started)
            readonly property date endDate: new Date(modelData.ended)
            readonly property bool today: Usage.dateKey(modelData.started) === Usage.dateKey(Date.now())

            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: row.modelData.completed ? "dialog-ok-apply" : "dialog-cancel"
                    opacity: row.modelData.completed ? 1 : 0.5
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }

                PlasmaComponents3.Label {
                    text: (row.today ? "" : Look.formatDate(row.startDate, "short") + " ") + Look.formatTime(row.startDate) + " – " + Look.formatTime(row.endDate)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                PlasmaComponents3.Label {
                    text: fmtDuration.text(row.modelData.secs) + (row.modelData.completed ? "" : " · " + i18n("stopped"))
                    opacity: 0.8
                }
            }

            // What the session was for, under the time, as wide as there is room
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                visible: row.modelData.task !== ""

                Kirigami.Icon {
                    source: "checkbox-symbolic"
                    opacity: 0.6
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }

                PlasmaComponents3.Label {
                    text: row.modelData.task
                    elide: Text.ElideRight
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.75
                    Layout.fillWidth: true
                }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: page.recent.length === 0 && page.engine !== null && page.engine.historyAvailable
        text: i18n("Your finished focus sessions will be listed here.")
        opacity: 0.65
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth: true
    }
}
