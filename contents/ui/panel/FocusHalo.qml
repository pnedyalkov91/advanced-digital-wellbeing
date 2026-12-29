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
import org.kde.kirigami as Kirigami
import "../components/focus"
import "../look"

// The widget's icon, with a ring around it while the Focus timer runs or is paused: in
// the panel, in the system tray and in the tooltip. The ring is the one of the Timer
// page in small: it fills as the phase goes by, goes round in a Flowmodoro session,
// stands still and fades while paused, and has the color of the phase. Without a timer
// this is the plain icon.
Item {
    id: halo

    // The FocusEngine, or null
    property var engine: null
    property string iconName: "preferences-system-time"
    property bool ringOn: true
    // The whole minutes (left, or in a Flowmodoro session so far) in place of the icon:
    // for the system tray, where there is no room for a time beside it
    property bool minutesOn: false
    property bool hovered: false

    readonly property bool timing: !!engine && engine.moduleEnabled && !engine.idle
    readonly property bool ringShown: timing && ringOn
    readonly property bool minutesShown: timing && minutesOn
    readonly property real side: Math.min(width, height)
    readonly property real stroke: Math.max(2, Math.round(side / 11))
    // Inside the ring, with a little air
    readonly property real innerSide: ringShown ? Math.max(8, Math.floor(side - 2 * stroke - 2)) : side
    readonly property int minutes: !timing ? 0 : engine.flowSession ? Math.floor(engine.displayMs / 60000) : Math.ceil(engine.remainingMs / 60000)

    Kirigami.Icon {
        anchors.centerIn: parent
        width: halo.ringShown ? halo.innerSide : halo.width
        height: halo.ringShown ? halo.innerSide : halo.height
        visible: !halo.minutesShown
        source: halo.iconName
        fallback: "preferences-system-time"
        active: halo.hovered
    }

    Text {
        objectName: "haloMinutes"
        anchors.centerIn: parent
        width: halo.innerSide
        height: halo.innerSide
        visible: halo.minutesShown
        text: halo.minutes
        color: Kirigami.Theme.textColor
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: Math.max(8, Math.round(halo.side * 0.5))
        font.bold: true
        fontSizeMode: Text.Fit
        minimumPixelSize: 6
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Loader {
        anchors.centerIn: parent
        width: halo.side
        height: halo.side
        active: halo.ringShown

        sourceComponent: FocusRing {
            objectName: "haloRing"
            implicitWidth: halo.side
            lineWidth: halo.stroke
            progress: halo.engine.progress
            color: Look.phaseColor(halo.engine.colorMode)
            trackColor: Qt.alpha(color, 0.3)
            openEnded: halo.engine.flowSession
            turning: halo.engine.running
            opacity: halo.engine.running ? 1 : 0.55
        }
    }
}
