import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../js/layout.js" as Sections

// A scrolling page made of sections that the user can rearrange (the pencil in the
// popup's header turns editMode on). Used by the Dashboard and Reports tabs.
//
// The owner describes the sections and answers editDone():
//   sectionDefs   [{ id, title, shown, content }] in any order: `title` is the name
//                 listed in edit mode, `shown` is false while the section has
//                 nothing to show (it is then hidden, except in edit mode), and
//                 `content` is the Component the section is built from
//   defaultOrder  the ids in their default order (see layout.js)
//   configKey     the config entry the order is saved in; empty is the default order
//
// `order` is the order on screen; it is moved as the user drags, and what is saved
// is written when a move is finished.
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
    property string orderKey: ""
    readonly property bool isDefaultOrder: orderKey === defaultOrder.join("|")

    function defOf(sid) {
        for (var i = 0; i < sectionDefs.length; i++) {
            if (sectionDefs[i].id === sid) {
                return sectionDefs[i];
            }
        }
        return null;
    }

    function savedOrder() {
        var cfg = store ? store.config : null;
        return cfg && configKey !== "" && cfg[configKey] !== undefined ? cfg[configKey] : "";
    }

    function loadOrder() {
        var ids = Sections.mergeOrder(savedOrder(), defaultOrder);
        order.clear();
        for (var i = 0; i < ids.length; i++) {
            order.append({
                sid: ids[i]
            });
        }
        orderKey = ids.join("|");
    }

    function currentOrder() {
        var ids = [];
        for (var i = 0; i < order.count; i++) {
            ids.push(order.get(i).sid);
        }
        return ids;
    }

    function saveOrder() {
        var ids = currentOrder();
        orderKey = ids.join("|");
        if (store && store.config && configKey !== "") {
            store.config[configKey] = Sections.serialize(ids, defaultOrder);
        }
    }

    function resetOrder() {
        dragFrame = null;
        order.clear();
        for (var i = 0; i < defaultOrder.length; i++) {
            order.append({
                sid: defaultOrder[i]
            });
        }
        saveOrder();
    }

    function moveSection(from, to) {
        if (from !== to && to >= 0 && to < order.count) {
            order.move(from, to, 1);
        }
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
            saveOrder();
        }
    }

    Timer {
        id: unlock
        interval: 60
        onTriggered: host.reorderLocked = false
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
            loadOrder();
        }
    }
    onEditModeChanged: {
        if (!editMode) {
            dragFinished();
        }
    }
    Component.onCompleted: {
        ready = true;
        loadOrder();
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
                    text: i18n("Drag a section by its handle, or use the arrows.")
                    wrapMode: Text.WordWrap
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.8
                    Layout.fillWidth: true
                }

                PlasmaComponents3.Button {
                    text: i18n("Reset")
                    icon.name: "edit-undo"
                    enabled: !host.isDefaultOrder
                    onClicked: host.resetOrder()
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
                    editMode: host.editMode
                    canMoveUp: index > 0
                    canMoveDown: index < order.count - 1

                    onMoveRequested: delta => {
                        host.moveSection(index, index + delta);
                        host.saveOrder();
                    }
                    onDragMoved: (pointerY, grabY) => host.dragMoved(frame, index, pointerY, grabY)
                    onDragFinished: host.dragFinished()
                }
            }
        }
    }
}
