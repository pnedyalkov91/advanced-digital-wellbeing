import QtQuick
import QtQuick.Layouts

// Several lines of the panel that take turns: `lines` entries are shown at a time and
// every `seconds` the next ones fade in, until all of them have been shown. With no
// more entries than lines nothing rotates.
Item {
    id: rot

    property var entries: []
    property var cfg: null
    property int lines: 1
    property real rowHeight: 20
    property real fontPx: 12
    // Shrink the text to the width (a vertical panel), else the width is that of the
    // widest entry
    property bool fit: false
    property int seconds: 4
    property bool animate: true

    readonly property int pages: Math.max(1, Math.ceil(entries.length / Math.max(1, lines)))
    property int page: 0
    property real textWidth: 0

    implicitWidth: fit ? 0 : textWidth
    implicitHeight: lines * rowHeight

    onPagesChanged: if (page >= pages) {
        page = 0;
    }

    function measure() {
        var w = 0;
        for (var i = 0; i < rows.count; i++) {
            var row = rows.itemAt(i);
            if (row) {
                w = Math.max(w, row.implicitWidth);
            }
        }
        textWidth = w;
    }

    Timer {
        interval: Math.max(1, rot.seconds) * 1000
        running: rot.pages > 1 && rot.visible
        repeat: true
        onTriggered: rot.page = (rot.page + 1) % rot.pages
    }

    Repeater {
        id: rows

        model: rot.entries

        onItemAdded: rot.measure()
        onItemRemoved: rot.measure()

        delegate: PanelEntry {
            required property var modelData
            required property int index

            readonly property bool current: Math.floor(index / Math.max(1, rot.lines)) === rot.page

            info: modelData
            cfg: rot.cfg
            fontPx: rot.fontPx
            maxIconPx: rot.rowHeight
            fit: rot.fit
            x: 0
            y: (index % Math.max(1, rot.lines)) * rot.rowHeight
            width: rot.fit ? rot.width : implicitWidth
            height: rot.rowHeight
            opacity: current ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                enabled: rot.animate
                NumberAnimation {
                    duration: 250
                }
            }

            onImplicitWidthChanged: rot.measure()
        }
    }
}
