import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// The "Applications" group of the Dashboard and Reports, in one block: a donut chart
// of the period by application, the list of the most used ones, and the usage by
// application over the period as a graph.
//
//   report:     Usage.report() of the period (the donut and the graph)
//   rows:       the applications the list shows, biggest first; the Dashboard lists
//               only a few, Reports all of them
//   showSeeAll: a "See all" button in the header, which emits seeAll()
//   showGraph:  false when the period has no split to draw (see ReportsView.showChart)
//   graphStyle: "lines" | "bars", set by the section frame from the edit mode choice
//   hoverIndex / pointerMoved(index), drillable / barActivated(key): as SeriesGraph
ColumnLayout {
    id: group

    property string title: i18n("Applications")
    property var report: null
    property var rows: []
    property bool showSeeAll: false
    property bool showGraph: true
    property string graphStyle: "lines"
    property int hoverIndex: -1
    property bool drillable: false

    signal seeAll
    signal pointerMoved(int index)
    signal barActivated(string key)

    readonly property bool hasApps: report !== null && report.apps !== undefined && report.apps.length > 0

    spacing: Kirigami.Units.largeSpacing

    GroupHeader {
        title: group.title
        Layout.fillWidth: true

        PlasmaComponents3.ToolButton {
            visible: group.showSeeAll && group.hasApps
            text: i18n("See all")
            onClicked: group.seeAll()
        }
    }

    DonutSection {
        visible: group.hasApps
        mode: "apps"
        apps: group.report ? group.report.apps : []
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? implicitHeight : 0
    }

    AppUsageRows {
        visible: group.hasApps
        apps: group.rows
        Layout.fillWidth: true
    }

    PlasmaComponents3.Label {
        visible: !group.hasApps
        text: i18n("No usage recorded yet")
        opacity: 0.75
        Layout.alignment: Qt.AlignHCenter
    }

    SeriesGraph {
        kind: "apps"
        title: ""
        visible: group.hasApps && group.showGraph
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
