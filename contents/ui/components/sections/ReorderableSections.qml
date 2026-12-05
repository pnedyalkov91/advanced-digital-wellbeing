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
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../widgets"
import "../../js/layout.js" as Sections

// A scrolling page made of sections that the user can edit (the pencil in the
// popup's header turns editMode on): move them, remove the ones they do not want,
// add them back, and choose how a graph is drawn. Used by the Dashboard and Reports.
//
// The owner describes the sections and answers editDone():
//   sectionDefs   [{ id, title, shown, content, graph?, enabled? }] in any order (a
//                 section with `enabled: false` is monitored no more, see General
//                 settings: it is left off the page and the list of removed ones): `title` is the
//                 name listed in edit mode, `shown` is false while the section has
//                 nothing to show (it is then hidden, except in edit mode),
//                 `content` is the Component the section is built from, and `graph`
//                 is true for a section that can be drawn as lines or as bars (its
//                 content then has a `graphStyle` property, set by the frame)
//   defaultOrder  the ids in their default order (see layout.js)
//   configKey     the config entry the layout is saved in; empty is the default layout
//
// `order` holds the sections that are on the page, in the order on screen; it is moved
// as the user drags. The sections the user removed are in `hidden` (listed at the end
// of the page in edit mode, to be added again). Everything is written to the config
// when a change is finished (see layout.js for what is saved).
Item {
    id: host

    property var store: null
    property bool editMode: false
    property string configKey: ""
    property var defaultOrder: []
    property var sectionDefs: []

    signal editDone

    ListModel {
        id: order
    }

    property bool ready: false
    // The ids removed from the page, and how each graph section is drawn: { id: style }
    property var hidden: []
    property var styles: ({})
    // What is saved for the layout on screen; empty when it is the default layout
    property string layoutText: ""
    readonly property bool isDefaultLayout: layoutText === ""

    // The sections that were removed, as their definitions
    readonly property var removedDefs: hidden.map(sid => defOf(sid)).filter(d => d !== null && d.enabled !== false)

    function defOf(sid) {
        for (var i = 0; i < sectionDefs.length; i++) {
            if (sectionDefs[i].id === sid) {
                return sectionDefs[i];
            }
        }
        return null;
    }

    function savedLayout() {
        var cfg = store ? store.config : null;
        return cfg && configKey !== "" && cfg[configKey] !== undefined ? cfg[configKey] : "";
    }

    function loadLayout() {
        var saved = Sections.parse(savedLayout());
        var gone = Sections.validHidden(saved.hidden, defaultOrder);
        var ids = Sections.mergeOrder(saved.order, defaultOrder, gone);
        order.clear();
        for (var i = 0; i < ids.length; i++) {
            order.append({
                sid: ids[i]
            });
        }
        hidden = gone;
        styles = saved.styles;
        layoutText = Sections.serialize(ids, defaultOrder, gone, saved.styles);
    }

    function currentOrder() {
        var ids = [];
        for (var i = 0; i < order.count; i++) {
            ids.push(order.get(i).sid);
        }
        return ids;
    }

    function saveLayout() {
        layoutText = Sections.serialize(currentOrder(), defaultOrder, hidden, styles);
        if (store && store.config && configKey !== "") {
            store.config[configKey] = layoutText;
        }
    }

    function resetLayout() {
        dragFrame = null;
        hidden = [];
        styles = ({});
        order.clear();
        for (var i = 0; i < defaultOrder.length; i++) {
            order.append({
                sid: defaultOrder[i]
            });
        }
        saveLayout();
    }

    function moveSection(from, to) {
        if (from !== to && to >= 0 && to < order.count) {
            order.move(from, to, 1);
        }
    }

    // Takes a section off the page; it can be added again from the list at the end
    function removeSection(index) {
        if (index < 0 || index >= order.count) {
            return;
        }
        var sid = order.get(index).sid;
        dragFrame = null;
        order.remove(index);
        hidden = hidden.concat([sid]);
        saveLayout();
    }

    // Puts a removed section back, at the end of the page, and scrolls to it
    function addSection(sid) {
        if (hidden.indexOf(sid) < 0) {
            return;
        }
        hidden = hidden.filter(h => h !== sid);
        order.append({
            sid: sid
        });
        saveLayout();
        // Once the layout has made room for it
        revealId = sid;
        reveal.restart();
    }

    // How a graph section is drawn: "lines" (the default) or "bars"
    function styleOf(sid) {
        return styles[sid] === "bars" ? "bars" : "lines";
    }

    function setStyle(sid, style) {
        var next = Object.assign({}, styles);
        if (style === "bars") {
            next[sid] = "bars";
        } else {
            delete next[sid];
        }
        styles = next;
        saveLayout();
    }

    // ── Dragging by the handle ───────────────────────────────────
    // The frame follows the pointer (frame.dragTop); once its middle passes the
    // middle of the neighbour it swaps places with it.
    property Item dragFrame: null
    property real dragGrab: 0
    property real dragPointer: 0
    property bool reorderLocked: false

    function dragMoved(frame, index, pointerY, grabY) {
        dragFrame = frame;
        dragGrab = grabY;
        dragPointer = pointerY;
        frame.dragging = true;
        followPointer(index);
    }

    function followPointer(index) {
        var frame = dragFrame;
        if (!frame) {
            return;
        }
        frame.dragTop = dragPointer - dragGrab;
        if (reorderLocked) {
            return;
        }
        var middle = frame.dragTop + frame.height / 2;
        var above = index > 0 ? sectionRepeater.itemAt(index - 1) : null;
        var below = index < order.count - 1 ? sectionRepeater.itemAt(index + 1) : null;
        if (above && middle < above.y + above.height / 2) {
            moveSection(index, index - 1);
        } else if (below && middle > below.y + below.height / 2) {
            moveSection(index, index + 1);
        } else {
            return;
        }
        // The layout takes a moment to put the others in their new places
        reorderLocked = true;
        unlock.restart();
    }

    // Scrolls the page so that the section starts at the top
    function scrollTo(sid) {
        for (var i = 0; i < order.count; i++) {
            if (order.get(i).sid === sid) {
                var frame = sectionRepeater.itemAt(i);
                if (frame) {
                    scroll.contentY = Math.max(0, Math.min(frame.y, scroll.contentHeight - scroll.height));
                }
                return;
            }
        }
    }

    function dragFinished() {
        if (dragFrame) {
            dragFrame.dragging = false;
            dragFrame = null;
            saveLayout();
        }
    }

    Timer {
        id: unlock
        interval: 60
        onTriggered: host.reorderLocked = false
    }

    // Scrolls to a section that was just added
    property string revealId: ""

    Timer {
        id: reveal
        interval: 80
        onTriggered: host.scrollTo(host.revealId)
    }

    // Near the top or bottom edge while dragging: scroll
    Timer {
        interval: 30
        repeat: true
        running: host.dragFrame !== null
        onTriggered: {
            var edge = Kirigami.Units.gridUnit * 2;
            var inView = host.dragPointer - scroll.contentY;
            var dy = 0;
            if (inView < edge) {
                dy = -Math.min(18, (edge - inView) / 3 + 2);
            } else if (inView > scroll.height - edge) {
                dy = Math.min(18, (inView - (scroll.height - edge)) / 3 + 2);
            }
            if (dy !== 0) {
                var target = Math.max(0, Math.min(scroll.contentHeight - scroll.height, scroll.contentY + dy));
                var applied = target - scroll.contentY;
                scroll.contentY = target;
                host.dragPointer += applied;
            }
            // Also while the pointer rests: the layout may have moved under it
            var i = -1;
            for (var k = 0; k < order.count; k++) {
                if (sectionRepeater.itemAt(k) === host.dragFrame) {
                    i = k;
                }
            }
            if (i >= 0) {
                host.followPointer(i);
            }
        }
    }

    onStoreChanged: {
        if (ready) {
            loadLayout();
        }
    }
    onEditModeChanged: {
        if (!editMode) {
            dragFinished();
        }
    }
    Component.onCompleted: {
        ready = true;
        loadLayout();
    }

    // A Flickable with the native ScrollBar instead of a styled ScrollView: the
    // bar overlays the content, so the column is narrowed by the bar's width
    // while the page scrolls (see ScrollGap) and never ends up underneath it.
    Flickable {
        id: scroll
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: column.implicitHeight
        // While a section is dragged the page must not scroll under the pointer
        interactive: host.dragFrame === null

        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        ScrollGap {
            id: scrollGap
            flickable: scroll
        }

        ColumnLayout {
            id: column
            width: scroll.width - scrollGap.current
            spacing: Kirigami.Units.largeSpacing

            // ── Edit mode bar ────────────────────────────────────────
            RowLayout {
                visible: host.editMode
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    text: i18n("Drag a section by its handle, or use the arrows. Remove what you don't need; removed sections are listed at the end, to add again.")
                    wrapMode: Text.WordWrap
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.8
                    Layout.fillWidth: true
                }

                PlasmaComponents3.Button {
                    text: i18n("Reset")
                    icon.name: "edit-undo"
                    enabled: !host.isDefaultLayout
                    onClicked: host.resetLayout()
                }

                PlasmaComponents3.Button {
                    text: i18n("Done")
                    icon.name: "dialog-ok-apply"
                    onClicked: host.editDone()
                }
            }

            Repeater {
                id: sectionRepeater
                model: order

                delegate: SectionFrame {
                    id: frame

                    required property int index
                    required property string sid

                    readonly property var def: host.defOf(sid)

                    Layout.fillWidth: true
                    sectionId: sid
                    title: def ? def.title : ""
                    content: def ? def.content : null
                    shown: def ? def.shown : false
                    available: def ? def.enabled !== false : false
                    editMode: host.editMode
                    canMoveUp: index > 0
                    canMoveDown: index < order.count - 1
                    supportsStyle: def ? def.graph === true : false
                    graphStyle: host.styleOf(sid)

                    onMoveRequested: delta => {
                        host.moveSection(index, index + delta);
                        host.saveLayout();
                    }
                    onRemoveRequested: host.removeSection(index)
                    onStyleRequested: style => host.setStyle(sid, style)
                    onDragMoved: (pointerY, grabY) => host.dragMoved(frame, index, pointerY, grabY)
                    onDragFinished: host.dragFinished()
                }
            }

            // ── Removed sections, to add again (edit mode) ───────────
            ColumnLayout {
                visible: host.editMode
                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true

                PlasmaComponents3.Label {
                    text: i18n("Removed sections")
                    font.bold: true
                    Layout.topMargin: Kirigami.Units.smallSpacing
                }

                PlasmaComponents3.Label {
                    visible: host.removedDefs.length === 0
                    text: i18n("Every section is on this page.")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.7
                    Layout.fillWidth: true
                }

                Repeater {
                    model: host.removedDefs

                    delegate: Rectangle {
                        id: removed

                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: removedRow.implicitHeight + Kirigami.Units.smallSpacing * 2
                        radius: Kirigami.Units.smallSpacing
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.07)

                        RowLayout {
                            id: removedRow
                            anchors {
                                fill: parent
                                leftMargin: Kirigami.Units.largeSpacing
                                rightMargin: Kirigami.Units.smallSpacing
                            }
                            spacing: Kirigami.Units.smallSpacing

                            PlasmaComponents3.Label {
                                text: removed.modelData.title
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            PlasmaComponents3.Button {
                                text: i18n("Add")
                                icon.name: "list-add"
                                onClicked: host.addSection(removed.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
