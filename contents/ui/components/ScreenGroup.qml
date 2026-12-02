import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The "Screen" group of the Dashboard and Reports, in one block: the time the screen
// was on, locked and off with its share (ScreenStats), and under it, when the period
// has several days, the same by day as a graph.
//
//   screen:     { on, locked, off, tracked } of the period, see Usage.screenForPeriod()
//   report:     Usage.report() of the period, for the graph
//   showGraph:  false for a day: the screen state is only kept per day, so there is
//               nothing to draw by hour
//   graphStyle: "lines" | "bars", set by the section frame from the edit mode choice
//   hoverIndex / pointerMoved(index), drillable / barActivated(key): as SeriesGraph
ColumnLayout {
    id: group

    property string title: i18n("Screen")
    property var screen: null
    property var report: null
    property bool showGraph: false
    property string graphStyle: "lines"
    property int hoverIndex: -1
    property bool drillable: false

    signal pointerMoved(int index)
    signal barActivated(string key)

    visible: screen !== null && screen !== undefined && screen.tracked >= 1
    spacing: Kirigami.Units.largeSpacing

    GroupHeader {
        title: group.title
        Layout.fillWidth: true
    }

    ScreenStats {
        screen: group.screen
        Layout.fillWidth: true
    }

    SeriesGraph {
        kind: "screen"
        title: ""
        visible: group.showGraph && available
        report: group.report
        graphStyle: group.graphStyle
        hoverIndex: group.hoverIndex
        drillable: group.drillable
        onPointerMoved: index => group.pointerMoved(index)
        onBarActivated: key => group.barActivated(key)
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? implicitHeight : 0
    }
}
