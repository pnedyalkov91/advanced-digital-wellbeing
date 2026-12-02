import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The graphs of a period, one above the other, like the weather widget's stack of
// graphs: the total usage of each slot as bars with the average, usage by category,
// the most used applications, and the screen time (on / locked / off). They share the slots,
// the left gutter and the pointer: pointing at a slot in one graph shows the cursor
// and the values of that slot in all of them. The screen graph is left out when
// the period has none: a day, since the screen state is only kept per day.
//
//   report: Usage.report() of the period
//   drillable: a double click opens a slot; barActivated(key) is emitted
ColumnLayout {
    id: stack

    property var report: null
    property bool drillable: false
    // The slot under the pointer in any of the graphs
    property int hoverIndex: -1

    signal barActivated(string key)

    readonly property var bars: report ? report.bars : []
    readonly property var series: report ? report.series : ({
            categories: [],
            apps: [],
            screen: null
        })
    readonly property bool hasScreen: series.screen !== null && series.screen !== undefined

    // The lines of the applications have no colour of their own: the first few of
    // this palette, in the order of use
    readonly property var appColors: ["#42a5f5", "#ef5350", "#66bb6a", "#ffa726", "#ab47bc"]

    CategoryNames {
        id: names
    }

    readonly property var categoryLines: series.categories.map(c => ({
                id: c.id,
                label: names.label(c.id),
                color: names.color(c.id),
                values: c.values
            }))
    readonly property var appLines: series.apps.map((a, i) => ({
                id: a.key,
                label: a.name,
                color: appColors[i % appColors.length],
                values: a.values
            }))
    readonly property var screenLines: !hasScreen ? [] : series.screen.map(s => ({
                id: s.id,
                label: s.id === "on" ? i18n("Screen on") : (s.id === "locked" ? i18n("Locked") : i18n("Off")),
                color: s.id === "on" ? Kirigami.Theme.highlightColor : (s.id === "locked" ? Kirigami.Theme.neutralTextColor : Qt.alpha(Kirigami.Theme.textColor, 0.35)),
                values: s.values
            }))
    readonly property var totalLines: [
        {
            id: "total",
            label: i18n("Total"),
            color: Kirigami.Theme.highlightColor,
            values: bars.map(b => b.secs)
        }
    ]

    spacing: Kirigami.Units.largeSpacing

    UsageGraph {
        title: i18n("Usage")
        barMode: true
        plotHeight: Math.round(Kirigami.Units.gridUnit * 4.6)
        slots: stack.bars
        unit: stack.report ? stack.report.unit : "day"
        series: stack.totalLines
        highlightIndex: stack.report ? stack.report.todayIndex : -1
        hoverIndex: stack.hoverIndex
        drillable: stack.drillable
        showLabels: false
        onPointerMoved: index => stack.hoverIndex = index
        onBarActivated: key => stack.barActivated(key)
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
    }

    UsageGraph {
        title: i18n("Categories")
        slots: stack.bars
        unit: stack.report ? stack.report.unit : "day"
        series: stack.categoryLines
        highlightIndex: stack.report ? stack.report.todayIndex : -1
        hoverIndex: stack.hoverIndex
        drillable: stack.drillable
        showLabels: false
        onPointerMoved: index => stack.hoverIndex = index
        onBarActivated: key => stack.barActivated(key)
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
    }

    UsageGraph {
        title: i18n("Applications")
        slots: stack.bars
        unit: stack.report ? stack.report.unit : "day"
        series: stack.appLines
        highlightIndex: stack.report ? stack.report.todayIndex : -1
        hoverIndex: stack.hoverIndex
        drillable: stack.drillable
        showLabels: !stack.hasScreen
        onPointerMoved: index => stack.hoverIndex = index
        onBarActivated: key => stack.barActivated(key)
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
    }

    UsageGraph {
        visible: stack.hasScreen
        title: i18n("Screen")
        slots: stack.bars
        unit: stack.report ? stack.report.unit : "day"
        series: stack.screenLines
        highlightIndex: stack.report ? stack.report.todayIndex : -1
        hoverIndex: stack.hoverIndex
        drillable: stack.drillable
        showLabels: true
        onPointerMoved: index => stack.hoverIndex = index
        onBarActivated: key => stack.barActivated(key)
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? implicitHeight : 0
    }
}
