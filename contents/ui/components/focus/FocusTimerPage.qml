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

    // ── The ring ─────────────────────────────────────────────────
    FocusRing {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Kirigami.Units.smallSpacing
        implicitWidth: Kirigami.Units.gridUnit * 11
        progress: page.engine ? page.engine.progress : 0
        color: page.phaseColor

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

            PlasmaComponents3.Label {
                text: page.engine ? page.engine.clockText : ""
                font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 2.6)
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                opacity: page.engine && page.engine.paused ? 0.55 : 1
                Layout.fillWidth: true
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

        RowLayout {
            id: row

            required property var modelData
            readonly property date startDate: new Date(modelData.started)
            readonly property date endDate: new Date(modelData.ended)
            readonly property bool today: Usage.dateKey(modelData.started) === Usage.dateKey(Date.now())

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
