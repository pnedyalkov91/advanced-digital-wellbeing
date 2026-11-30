import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// One section of the Dashboard. Normally just its content; in edit mode it also
// has a bar with a handle to drag it, arrows to move it a step, and its name, and
// the content is shown dimmed and cannot be used.
//
// The owner places the frame in a ColumnLayout, reorders them, and answers
//   moveRequested(delta)           an arrow was pressed (-1 up, +1 down)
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
    property bool canMoveUp: true
    property bool canMoveDown: true

    // Set by the owner while this frame is dragged: the top of the frame follows
    // the pointer (a visual offset only; the layout keeps its place until the
    // owner reorders).
    property bool dragging: false
    property real dragTop: 0

    signal moveRequested(int delta)
    signal dragMoved(real pointerY, real grabY)
    signal dragFinished()

    visible: shown || editMode
    spacing: Kirigami.Units.smallSpacing
    z: dragging ? 10 : 0
    opacity: dragging ? 0.92 : 1

    transform: Translate {
        y: frame.dragging ? frame.dragTop - frame.y : 0
    }

    // ── Edit bar ──────────────────────────────────────────────────
    Rectangle {
        id: bar
        visible: frame.editMode
        Layout.fillWidth: true
        implicitHeight: barRow.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.smallSpacing
        color: frame.dragging ? Qt.alpha(Kirigami.Theme.highlightColor, 0.35)
                              : Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.6)

        RowLayout {
            id: barRow
            anchors {
                fill: parent
                leftMargin: Kirigami.Units.smallSpacing
                rightMargin: Kirigami.Units.smallSpacing
            }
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
        active: frame.shown
        sourceComponent: frame.content
        enabled: !frame.editMode
        opacity: frame.editMode ? 0.55 : 1
        Layout.fillWidth: true
        // The loaded item sizes itself by its own implicit size; a section that
        // hides itself (see its own visible) takes no room.
        Layout.preferredHeight: item && item.visible ? item.implicitHeight : 0
    }
}
