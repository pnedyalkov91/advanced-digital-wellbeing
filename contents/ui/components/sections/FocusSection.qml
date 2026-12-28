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
import "../../look"

// The Focus timer on the Dashboard: what runs and the time left, a button to start,
// pause or resume it, what was focused today, and the same charts as in the Reports for
// today (by hour). The Focus tab has the rest.
// `engine` is the FocusEngine. Emits openRequested() for the button that opens the
// Focus tab.
ColumnLayout {
    id: section

    property var engine: null

    // Usage.report() of today, for the charts; see FocusBreakdown for the others
    property var report: null
    property string graphStyle: "lines"
    property int hoverIndex: -1
    signal pointerMoved(int index)

    signal openRequested

    readonly property color phaseColor: Look.phaseColor(engine !== null ? engine.colorMode : "focus")

    spacing: Kirigami.Units.largeSpacing

    DurationFormat {
        id: fmtDuration
    }

    GroupHeader {
        title: i18n("Focus")
        Layout.fillWidth: true

        PlasmaComponents3.ToolButton {
            icon.name: "go-next"
            display: QQC2.AbstractButton.IconOnly
            text: i18n("Open the Focus tab")
            onClicked: section.openRequested()
            PlasmaComponents3.ToolTip.text: text
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Icon {
            source: section.engine ? section.engine.phaseIcon : "chronometer"
            color: section.phaseColor
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
        }

        ColumnLayout {
            spacing: 1
            Layout.fillWidth: true

            PlasmaComponents3.Label {
                text: section.engine ? (section.engine.paused ? i18n("%1 (paused)", section.engine.phaseTitle) : section.engine.phaseTitle) : ""
                font.bold: true
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                text: {
                    var e = section.engine;
                    if (!e) {
                        return "";
                    }
                    if (e.todayCount === 0 && e.todayBreakSecs === 0) {
                        return i18n("No focus session yet today");
                    }
                    var done = i18np("%1 session finished today, %2 of focus", "%1 sessions finished today, %2 of focus", e.todayCompleted, fmtDuration.text(e.todaySecs));
                    return e.todayBreakSecs > 0 ? i18n("%1, %2 of breaks", done, fmtDuration.text(e.todayBreakSecs)) : done;
                }
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                visible: section.engine !== null && section.engine.tasksEnabled && section.engine.activeTask !== null
                text: section.engine && section.engine.activeTask ? i18n("Task: %1", section.engine.activeTask.title) : ""
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        PlasmaComponents3.Label {
            text: section.engine ? section.engine.clockText : ""
            font.bold: true
            font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.6)
            opacity: section.engine && section.engine.paused ? 0.55 : 1
        }

        PlasmaComponents3.Button {
            visible: section.engine !== null && section.engine.canFinishFlow
            text: section.engine ? i18n("Break · %1 min", section.engine.flowBreakMinutes) : ""
            icon.name: "media-skip-forward"
            onClicked: section.engine.finishFlow()
        }

        PlasmaComponents3.Button {
            readonly property var e: section.engine

            text: !e ? "" : e.running ? i18n("Pause") : e.paused ? i18n("Resume") : e.breakWaiting ? i18n("Start break") : i18n("Start focus")
            icon.name: e && e.running ? "media-playback-pause" : "media-playback-start"
            onClicked: e.toggle()
        }
    }

    FocusBreakdown {
        engine: section.engine
        report: section.report
        graphStyle: section.graphStyle
        hoverIndex: section.hoverIndex
        maxTasks: 3
        onPointerMoved: index => section.pointerMoved(index)
        Layout.fillWidth: true
    }
}
