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
import "../widgets"

// One section of the Dashboard or Reports. Normally just its content; in edit mode it
// also has a bar with a handle to drag it, arrows to move it a step, a button to
// remove it, and its name (a graph also has a switch between lines and bars), and the
// content is shown dimmed and cannot be used.
//
// The owner places the frame in a ColumnLayout, reorders them, and answers
//   moveRequested(delta)           an arrow was pressed (-1 up, +1 down)
//   removeRequested()              the remove button was pressed
//   styleRequested(style)          "lines" or "bars" was picked (graphs only)
//   dragMoved(pointerY, grabY)     the handle is dragged: pointer position in the
//                                  frame's parent, and where in the frame it grabbed
//   dragFinished()                 the handle was let go
ColumnLayout {
    id: frame

    property string sectionId: ""
    property string title: ""
    property bool editMode: false
    property Component content: null
    // False while the section has nothing to show; it is then hidden, except in
    // edit mode, where it is listed so its place can still be chosen.
    property bool shown: true
    // False when the settings turn this kind of monitoring off (General > Monitoring):
    // the section is not on the page at all, not even in edit mode.
    property bool available: true
    property bool canMoveUp: true
    property bool canMoveDown: true
    // A graph can be drawn as lines or as bars. The chosen one is handed to the
    // content's `graphStyle` property.
    property bool supportsStyle: false
    property string graphStyle: "lines"

    // Set by the owner while this frame is dragged: the top of the frame follows
    // the pointer (a visual offset only; the layout keeps its place until the
    // owner reorders).
    property bool dragging: false
    property real dragTop: 0

    signal moveRequested(int delta)
    signal removeRequested
    signal styleRequested(string style)
    signal dragMoved(real pointerY, real grabY)
    signal dragFinished()

    visible: available && (shown || editMode)
    spacing: Kirigami.Units.smallSpacing
    // Above the sections after it while dragged, and while the pointer is over it:
    // the badge of a graph can be taller than the graph
    z: dragging ? 10 : (frameHover.hovered ? 5 : 0)
    opacity: dragging ? 0.92 : 1

    HoverHandler {
        id: frameHover
    }

    transform: Translate {
        y: frame.dragging ? frame.dragTop - frame.y : 0
    }

    // ── Edit bar ──────────────────────────────────────────────────
    Rectangle {
        id: bar
        visible: frame.editMode
        Layout.fillWidth: true
        implicitHeight: barContent.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.smallSpacing
        color: frame.dragging ? Qt.alpha(Kirigami.Theme.highlightColor, 0.35)
                              : Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.6)

        ColumnLayout {
            id: barContent
            anchors {
                fill: parent
                leftMargin: Kirigami.Units.smallSpacing
                rightMargin: Kirigami.Units.smallSpacing
            }
            spacing: 0

            RowLayout {
                id: barRow
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                // The handle: drag it up or down
                Kirigami.Icon {
                    source: "handle-sort"
                    fallback: "transform-move"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium

                    MouseArea {
                        id: grab
                        anchors.fill: parent
                        anchors.margins: -Kirigami.Units.smallSpacing
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        preventStealing: true

                        property real grabY: 0

                        onPressed: mouse => {
                            grabY = mapToItem(frame, mouse.x, mouse.y).y
                            frame.dragMoved(mapToItem(frame.parent, mouse.x, mouse.y).y, grabY)
                        }
                        onPositionChanged: mouse => {
                            if (pressed) {
                                frame.dragMoved(mapToItem(frame.parent, mouse.x, mouse.y).y, grabY)
                            }
                        }
                        onReleased: frame.dragFinished()
                        onCanceled: frame.dragFinished()
                    }
                }

                PlasmaComponents3.Label {
                    text: frame.title
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "go-up"
                    enabled: frame.canMoveUp
                    onClicked: frame.moveRequested(-1)
                    PlasmaComponents3.ToolTip.text: i18n("Move up")
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "go-down"
                    enabled: frame.canMoveDown
                    onClicked: frame.moveRequested(1)
                    PlasmaComponents3.ToolTip.text: i18n("Move down")
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "list-remove"
                    onClicked: frame.removeRequested()
                    PlasmaComponents3.ToolTip.text: i18n("Remove from this page")
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                }
            }

            // A graph: lines or bars
            RowLayout {
                visible: frame.supportsStyle
                Layout.fillWidth: true
                Layout.bottomMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.largeSpacing

                PlasmaComponents3.Label {
                    text: i18n("Drawn as")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.8
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                }

                PillTabBar {
                    model: [
                        {
                            label: i18n("Lines")
                        },
                        {
                            label: i18n("Bars")
                        }
                    ]
                    currentIndex: frame.graphStyle === "bars" ? 1 : 0
                    onTabSelected: index => frame.styleRequested(index === 1 ? "bars" : "lines")
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 9
                    Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.5)
                }

                Item {
                    Layout.fillWidth: true
                }
            }
        }
    }

    // ── Content ───────────────────────────────────────────────────
    PlasmaComponents3.Label {
        visible: frame.editMode && !frame.shown
        text: i18n("Nothing to show yet")
        opacity: 0.6
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        Layout.leftMargin: Kirigami.Units.smallSpacing
    }

    Loader {
        id: loader
        active: frame.shown && frame.available
        sourceComponent: frame.content
        enabled: !frame.editMode
        opacity: frame.editMode ? 0.55 : 1
        Layout.fillWidth: true
        // The loaded item sizes itself by its own implicit size; a section that
        // hides itself (see its own visible) takes no room.
        Layout.preferredHeight: item && item.visible ? item.implicitHeight : 0
    }

    // How the graph is drawn, handed to the content
    Binding {
        target: loader.item
        property: "graphStyle"
        value: frame.graphStyle
        when: frame.supportsStyle && loader.item !== null
        restoreMode: Binding.RestoreNone
    }
}
