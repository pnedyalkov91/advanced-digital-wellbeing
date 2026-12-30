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

// The timer page of the Focus tab: the ring with the time left, stop / start / skip,
// chips for the cycle, the lengths, the task and the sound, then today's totals and
// the latest sessions.
// `engine` is the FocusEngine; this only shows it and calls its actions.
ColumnLayout {
    id: page

    property var engine: null
    // The music player (FocusSounds in main.qml); null: no music button
    property var music: null

    readonly property color phaseColor: Look.phaseColor(engine !== null ? engine.colorMode : "focus")

    // The settings of the widget are asked for (to add music)
    signal settingsRequested
    // Sessions of the cycle that are done: a long break is the end of a full cycle
    readonly property int cycleDone: engine === null ? 0 : engine.shownPhase === "long" ? engine.cycleLength : engine.cycle

    readonly property string subtitle: {
        if (engine === null) {
            return "";
        }
        // Flowmodoro: what the break would be now, or how it works
        if (engine.flowSession) {
            var held = engine.pausedByLock ? i18n("Paused while the screen is locked") : engine.paused ? i18n("Paused") : "";
            if (!engine.canFinishFlow) {
                return held !== "" ? held : i18n("Counting up");
            }
            var earned = i18n("Break earned: %1 min", engine.flowBreakMinutes);
            return held !== "" ? held + " · " + earned : earned;
        }
        if (engine.idle && engine.colorMode === "flow") {
            return i18n("Counts up, with no time limit");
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
    readonly property var modes: ["focus", "flow", "short", "long"]
    readonly property var modeTabs: [
        {
            label: i18n("Pomodoro")
        },
        {
            label: i18n("Flowmodoro")
        },
        {
            label: i18n("Short break")
        },
        {
            label: i18n("Long break")
        }
    ]

    // The task choices of the box: no task, then the open tasks
    // (`label` is the entry of the list: the title with the time left and the date)
    readonly property var taskChoices: engine ? [{ id: 0, title: i18n("No task"), label: i18n("No task") }].concat(engine.openTasks.map(t => ({
                    id: t.id,
                    title: t.title,
                    label: taskLabel.text(t, engine.todayKey, engine.tasksAutoDone)
                }))) : []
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

    // The length of what starts next can be set: nothing runs or is paused, and what
    // waits has a length (a Flowmodoro session has none)
    readonly property bool canSetLength: engine !== null && engine.idle && engine.colorMode !== "flow"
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

    // Which of the chips of the second row there are. (Not read from their `visible`,
    // which is false whenever the row is hidden.)
    readonly property bool taskShown: engine !== null && engine.tasksEnabled && engine.tasksAvailable
    readonly property bool musicShown: music !== null && engine !== null && engine.soundsEnabled && music.playerAvailable && music.playlist.length > 0

    readonly property bool musicMissing: music !== null && engine !== null && engine.soundsEnabled && music.playerAvailable && music.playable.length === 0 && !(engine.config && engine.config.focusMusicHintHidden === true)

    // "Custom" was picked: the fields of own lengths are open, until "Done" or a start
    property bool customChosen: false
    // Whether the lengths in use are own ones, whatever the values of the fields
    readonly property bool customShown: customChosen || (engine !== null && engine.template === "")
    onCanSetLengthChanged: {
        if (!canSetLength) {
            customChosen = false;
        }
    }

    // On to the next phase: skips a break; before or during a focus session, stops it
    // and goes to the short break, which waits for Start
    function skip() {
        if (engine === null) {
            return;
        }
        if (engine.canSkipBreak) {
            engine.skipBreak();
            return;
        }
        if (engine.flowSession) {
            engine.finishFlow();
            return;
        }
        if (engine.phase === "focus") {
            engine.stop();
        }
        engine.selectPhase("short");
    }

    // The fields of own lengths: [name in the engine, label, smallest, biggest]
    readonly property var lengthFields: [
        { name: "focusMin", label: i18n("Focus (minutes):"), from: 1, to: 180 },
        { name: "shortMin", label: i18n("Short break (minutes):"), from: 1, to: 60 },
        { name: "longMin", label: i18n("Long break (minutes):"), from: 1, to: 120 },
        { name: "longEvery", label: i18n("Sessions before a long break:"), from: 2, to: 12 }
    ]

    // The latest sessions, newest first: [{ started, ended, secs, completed, task, taskId }]
    property var recent: []

    function reload() {
        recent = engine ? engine.recentSessions(5) : [];
    }

    spacing: Kirigami.Units.largeSpacing

    TaskLabel {
        id: taskLabel
    }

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

    // A task reached its own length and was marked done
    Kirigami.InlineMessage {
        id: doneMessage
        objectName: "taskDone"
        readonly property var task: page.engine !== null ? page.engine.autoDoneTask : null
        Layout.fillWidth: true
        visible: false
        type: Kirigami.MessageType.Positive
        showCloseButton: true
        text: task !== null ? i18n("“%1” is done: its %2 minutes of focus are reached.", task.title, task.minutes) : ""
        // (set, not bound: the close button sets `visible` itself)
        onTaskChanged: visible = task !== null
        Component.onCompleted: visible = task !== null
        actions: [
            Kirigami.Action {
                text: i18n("Reopen")
                icon.name: "edit-undo"
                onTriggered: {
                    var id = doneMessage.task.id;
                    page.engine.setTaskDone(id, false);
                    page.engine.selectTask(id);
                }
            }
        ]
    }

    // ── Pomodoro | Flowmodoro | Short break | Long break ─────────
    // They choose what Start begins; while a phase runs or is paused they only show it
    PillTabBar {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.7)
        model: page.modeTabs
        activeColor: page.phaseColor
        currentIndex: page.engine ? Math.max(0, page.modes.indexOf(page.engine.shownMode)) : 0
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
        openEnded: page.engine !== null && page.engine.flowSession
        turning: page.engine !== null && page.engine.running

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
                    // Signs, not icons: Breeze draws "list-remove" as a red cross
                    text: "−"
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                    Accessible.name: PlasmaComponents3.ToolTip.text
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
                    // Signs, not icons: Breeze draws "list-remove" as a red cross
                    text: "+"
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                    Accessible.name: PlasmaComponents3.ToolTip.text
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

    // ── Stop, start, skip ────────────────────────────────────────
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Kirigami.Units.smallSpacing
        spacing: Math.round(Kirigami.Units.gridUnit * 0.9)

        // Starts over: stops a focus session (a Flowmodoro one keeps its time and takes no
        // break); before the start, goes back from a length chosen for this one to the
        // length in the settings
        CircleButton {
            objectName: "resetButton"
            readonly property bool stops: page.engine !== null && page.engine.phase === "focus"
            enabled: stops || (page.engine !== null && page.engine.lengthChosen)
            readonly property bool flowing: page.engine !== null && page.engine.flowSession
            glyph: flowing ? "stop" : "reset"
            tip: page.engine === null ? "" : flowing ? i18n("Stop: the time is saved, with no break") : stops ? i18n("Stop and start over") : page.engine.taskMinutes > 0 ? i18n("Back to %1 minutes, the length of the task", page.engine.defaultMinutes) : i18n("Back to %1 minutes, the length in the settings", page.engine.defaultMinutes)
            onClicked: stops ? page.engine.stop() : page.engine.setLength(0)
        }

        PillButton {
            objectName: "startButton"
            readonly property var e: page.engine
            enabled: e !== null
            color: page.phaseColor
            text: !e ? "" : e.running ? i18n("Pause") : e.paused ? i18n("Resume") : i18n("Start")
            glyph: e && e.running ? "pause" : "play"
            onClicked: e.toggle()
        }

        // Flowmodoro: ends the session and takes the break it has earned
        PillButton {
            objectName: "flowBreakButton"
            visible: page.engine !== null && page.engine.flowSession
            enabled: page.engine !== null && page.engine.canFinishFlow
            minimumWidth: Math.round(Kirigami.Units.gridUnit * 6)
            color: Look.shortBreakColor
            glyph: "next"
            text: page.engine !== null && page.engine.canFinishFlow ? i18n("Break · %1 min", page.engine.flowBreakMinutes) : i18n("Break")
            onClicked: page.engine.finishFlow()
        }

        CircleButton {
            objectName: "skipButton"
            visible: page.engine === null || !page.engine.flowSession
            enabled: page.engine !== null
            glyph: "next"
            tip: page.engine !== null && page.engine.canSkipBreak ? i18n("Skip break") : i18n("Go to the break")
            onClicked: page.skip()
        }
    }

    // ── Chips: the cycle and the lengths ─────────────────────────
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing
        visible: page.engine !== null

        // A dot for each session before the long break, and the sessions finished today
        Rectangle {
            id: cycleChip
            objectName: "cycleChip"
            implicitWidth: cycleRow.implicitWidth + Math.round(Kirigami.Units.gridUnit * 1.2)
            implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.8)
            radius: height / 2
            color: Qt.alpha(Kirigami.Theme.textColor, 0.07)

            readonly property string tip: {
                if (page.engine && page.engine.flow) {
                    return i18np("%1 focus session finished today", "%1 focus sessions finished today", page.engine.todayCompleted);
                }
                var left = page.engine ? Math.max(0, page.engine.cycleLength - page.cycleDone) : 0;
                return left > 0 ? i18np("%1 focus session until the long break", "%1 focus sessions until the long break", left) : i18n("Time for the long break");
            }
            Accessible.name: tip
            PlasmaComponents3.ToolTip.visible: cycleHover.hovered
            PlasmaComponents3.ToolTip.text: tip

            HoverHandler {
                id: cycleHover
            }

            RowLayout {
                id: cycleRow
                anchors.centerIn: parent
                spacing: Math.round(Kirigami.Units.smallSpacing * 0.75)

                Repeater {
                    // Flowmodoro has no cycle
                    model: page.engine && !page.engine.flow ? page.engine.cycleLength : 0

                    Rectangle {
                        required property int index

                        readonly property bool done: index < page.cycleDone
                        readonly property bool current: !done && index === page.cycleDone && page.engine.phase === "focus"

                        Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.45)
                        Layout.preferredHeight: Layout.preferredWidth
                        radius: width / 2
                        color: done ? page.phaseColor : current ? "transparent" : Qt.alpha(Kirigami.Theme.textColor, 0.25)
                        border.width: current ? 1 : 0
                        border.color: page.phaseColor
                    }
                }

                PlasmaComponents3.Label {
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                    objectName: "todayLabel"
                    text: page.engine ? i18n("%1 today", page.engine.todayCompleted) : ""
                }
            }
        }

        // The same choice as under Lengths in the settings; off while a phase runs
        ChipBox {
            id: templateChip
            objectName: "templateBox"
            visible: page.engine !== null && !page.engine.flow
            enabled: page.canSetLength
            iconName: "chronometer"
            tip: page.engine !== null && page.engine.taskMinutes > 0 ? i18n("The focus length is the chosen task's own; the lengths here are for other tasks") : i18n("Lengths of focus and break")
            model: templates.labels
            chosen: templates.indexOf(page.customShown || page.engine === null ? "" : page.engine.template)
            chipText: !page.engine ? "" : page.engine.taskMinutes > 0 ? i18n("%1 / %2 · task", page.engine.timerSettings.focusMin, page.engine.settings.shortMin) : i18n("%1 / %2", page.engine.settings.focusMin, page.engine.settings.shortMin)
            onActivated: index => {
                var key = templates.keys[index];
                page.customChosen = key === "custom";
                page.engine.useTemplate(key);
            }

            TemplateChoices {
                id: templates
            }
        }

        // Flowmodoro: how much focus earns a minute of break
        ChipBox {
            objectName: "ratioBox"
            visible: page.engine !== null && page.engine.flow
            iconName: "chronometer"
            tip: i18n("How long the Flowmodoro break is")
            readonly property var ratios: [2, 3, 4, 5, 6, 7, 8, 9, 10]
            model: ratios.map(r => i18n("1 min break per %1 min focus", r))
            chosen: page.engine ? ratios.indexOf(page.engine.settings.flowRatio) : 3
            chipText: page.engine ? i18n("Break 1:%1", page.engine.settings.flowRatio) : ""
            onActivated: index => page.engine.setFlowRatio(ratios[index])
        }
    }

    // Own lengths, after "Custom" was picked
    GridLayout {
        objectName: "customLengths"
        Layout.alignment: Qt.AlignHCenter
        columns: 2
        columnSpacing: Kirigami.Units.largeSpacing
        rowSpacing: Kirigami.Units.smallSpacing
        visible: page.canSetLength && page.customChosen && !page.engine.flow

        Repeater {
            model: page.lengthFields

            delegate: PlasmaComponents3.Label {
                required property var modelData
                required property int index

                Layout.row: index
                Layout.column: 0
                text: modelData.label
            }
        }

        Repeater {
            model: page.lengthFields

            delegate: PlasmaComponents3.SpinBox {
                required property var modelData
                required property int index

                objectName: "custom_" + modelData.name
                Layout.row: index
                Layout.column: 1
                from: modelData.from
                to: modelData.to
                value: page.engine ? page.engine.settings[modelData.name] : modelData.from
                Accessible.name: modelData.label
                onValueModified: {
                    var change = {};
                    change[modelData.name] = value;
                    page.customChosen = true;
                    page.engine.setLengths(change);
                }
            }
        }

        PlasmaComponents3.ToolButton {
            objectName: "customDone"
            Layout.row: page.lengthFields.length
            Layout.column: 1
            Layout.alignment: Qt.AlignRight
            text: i18n("Done")
            icon.name: "dialog-ok-apply"
            onClicked: page.customChosen = false
        }
    }

    // ── Chips: the task and the sound ────────────────────────────
    RowLayout {
        id: extras
        Layout.alignment: Qt.AlignHCenter
        Layout.fillWidth: true
        Layout.maximumWidth: implicitWidth
        spacing: Kirigami.Units.smallSpacing
        visible: page.taskShown || page.musicShown

        // The task the focus sessions are for: "No task", then the open tasks
        ChipBox {
            id: taskBox
            objectName: "taskBox"
            visible: page.taskShown
            Layout.fillWidth: true
            Layout.maximumWidth: implicitWidth
            iconName: "checkbox-symbolic"
            tip: page.engine !== null && page.engine.openTasks.length === 0 ? i18n("No open tasks. Add some in the Tasks tab to count the sessions for them.") : i18n("The task the focus sessions are for")
            model: page.taskChoices
            textRole: "label"
            chipText: page.taskIndex > 0 && page.taskChoices[page.taskIndex] !== undefined ? page.taskChoices[page.taskIndex].title : i18n("No task")
            listWidth: Kirigami.Units.gridUnit * 18
            chosen: page.taskIndex
            onActivated: index => page.engine.selectTask(page.taskChoices[index].id)
        }

        // What is played is chosen here or in the Focus settings (it is the same choice)
        RowLayout {
            id: musicRow
            Layout.fillWidth: true
            Layout.maximumWidth: implicitWidth
            spacing: Kirigami.Units.smallSpacing
            visible: page.musicShown

            CircleButton {
                objectName: "playMusic"
                readonly property bool on: page.music !== null && page.music.playing
                diameter: Math.round(Kirigami.Units.gridUnit * 1.8)
                glyph: on ? "pause" : "play"
                tip: on ? i18n("Pause music") : i18n("Play music")
                onClicked: page.music.toggle()
            }

            ChipBox {
                id: soundBox
                objectName: "soundBox"
                Layout.fillWidth: true
                Layout.maximumWidth: implicitWidth
                iconName: "audio-headphones-symbolic"
                iconMask: true
                tip: i18n("The sound that is played")

                readonly property var entries: page.music === null ? [] : page.music.playable.map(x => ({
                                id: x.id,
                                title: x.title
                            })).concat([
                    {
                        id: 0,
                        title: i18n("All sounds, one after the other")
                    }
                ])

                model: entries.map(x => x.title)
                chosen: {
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
                // With the whole list: which of them it is
                chipText: page.music !== null && page.music.playAll ? (page.music.current !== null ? i18n("All: %1", page.music.current.title) : i18n("All sounds")) : displayText
                onActivated: index => page.music.choose(entries[index].id)
            }

            CircleButton {
                visible: page.music !== null && page.music.playAll && page.music.playlist.length > 1
                diameter: Math.round(Kirigami.Units.gridUnit * 1.8)
                glyph: "next"
                tip: i18n("Next sound")
                onClicked: page.music.skip(1)
            }
        }
    }

    // The widget comes without music: how to add some
    Kirigami.InlineMessage {
        objectName: "noMusic"
        Layout.fillWidth: true
        visible: page.musicMissing
        type: Kirigami.MessageType.Information
        text: i18n("The widget comes without music. To listen while you focus, add your own audio files in the widget settings, under Focus → Music.")
        actions: [
            Kirigami.Action {
                text: i18n("Open settings")
                icon.name: "configure"
                onTriggered: page.settingsRequested()
            },
            Kirigami.Action {
                text: i18n("Don't show again")
                icon.name: "dialog-close"
                onTriggered: page.engine.config.focusMusicHintHidden = true
            }
        ]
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
            accent: Look.pomodoroColor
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

        // One line: when, what for, how long
        RowLayout {
            id: row

            required property var modelData
            required property int index
            // "No task", the open tasks, and the session's own task when it is done
            readonly property var choices: {
                var own = modelData.taskId;
                var more = page.engine !== null ? page.engine.tasks.filter(t => (t.done || t.hidden) && t.id === own) : [];
                return page.taskChoices.concat(more.map(t => ({
                            id: t.id,
                            title: t.title,
                            label: t.title
                        })));
            }
            readonly property int chosenIndex: Math.max(0, choices.findIndex(c => c.id === modelData.taskId))
            readonly property date startDate: new Date(modelData.started)
            readonly property date endDate: new Date(modelData.ended)
            readonly property bool today: Usage.dateKey(modelData.started) === Usage.dateKey(Date.now())

            objectName: "sessionRow" + index
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: row.modelData.completed ? "dialog-ok-apply" : "dialog-cancel"
                opacity: row.modelData.completed ? 1 : 0.5
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaComponents3.Label {
                objectName: "sessionTime" + row.index
                text: (row.today ? "" : Look.formatDate(row.startDate, "short") + " ") + Look.formatTime(row.startDate) + " – " + Look.formatTime(row.endDate)
            }

            // What the session was for. It can be chosen or changed here too: the task is
            // often not picked before the timer is started. A long title is what gives way
            // when the line is short of room.
            ChipBox {
                objectName: "sessionTask" + row.index
                Layout.fillWidth: true
                Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                Layout.maximumWidth: implicitWidth
                implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.5)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                visible: page.taskShown && row.choices.length > 1
                iconName: "checkbox-symbolic"
                tip: chosen > 0 ? i18n("Task: %1", row.modelData.task) : i18n("The task this session was for")
                model: row.choices
                textRole: "label"
                listWidth: Kirigami.Units.gridUnit * 18
                chosen: row.chosenIndex
                chipText: chosen > 0 ? row.modelData.task : i18n("Add task")
                onActivated: index => page.engine.setSessionTask(row.modelData.started, row.choices[index].id)
            }

            Item {
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                objectName: "sessionSecs" + row.index
                text: fmtDuration.text(row.modelData.secs) + (row.modelData.completed ? "" : " · " + i18n("stopped"))
                opacity: 0.8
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
