import QtQuick
import org.kde.kirigami as Kirigami

// One graph of a period as a section of its own: usage by category, by application, or
// the screen time (on / locked / off). It is a UsageGraph that builds its series from
// Usage.report(), so every section only says which one it is.
//
//   report:      Usage.report() of the period
//   kind:        "categories" | "apps" | "screen"
//   graphStyle:  "lines" | "bars" (stacked bars); the section frame sets it from what
//                the user chose in edit mode
//   hoverIndex / pointerMoved(index): the slot under the pointer, shared by the owner
//                with the other graphs of the page so they show the same slot
//   drillable / barActivated(key): a double click opens a slot
UsageGraph {
    id: graph

    property var report: null
    property string kind: "categories"
    property string graphStyle: "lines"

    readonly property var seriesData: report && report.series ? report.series : ({
            categories: [],
            apps: [],
            screen: null
        })

    // The screen state is only kept per day, so a day has no such series
    readonly property bool available: kind === "screen" ? (seriesData.screen !== null && seriesData.screen !== undefined) : true

    // The lines of the applications have no colour of their own: the first few of
    // this palette, in the order of use
    readonly property var appColors: ["#42a5f5", "#ef5350", "#66bb6a", "#ffa726", "#ab47bc"]

    CategoryNames {
        id: names
    }

    function linesOf() {
        if (kind === "categories") {
            return seriesData.categories.map(c => ({
                        id: c.id,
                        label: names.label(c.id),
                        color: names.color(c.id),
                        values: c.values
                    }));
        }
        if (kind === "apps") {
            return seriesData.apps.map((a, i) => ({
                        id: a.key,
                        label: a.name,
                        color: appColors[i % appColors.length],
                        values: a.values
                    }));
        }
        if (!available) {
            return [];
        }
        return seriesData.screen.map(s => ({
                    id: s.id,
                    label: s.id === "on" ? i18n("Screen on") : (s.id === "locked" ? i18n("Locked") : i18n("Off")),
                    color: s.id === "on" ? Kirigami.Theme.highlightColor : (s.id === "locked" ? Kirigami.Theme.neutralTextColor : Qt.alpha(Kirigami.Theme.textColor, 0.35)),
                    values: s.values
                }));
    }

    title: kind === "categories" ? i18n("Categories") : (kind === "apps" ? i18n("Applications") : i18n("Screen"))
    slots: report ? report.bars : []
    unit: report ? report.unit : "day"
    series: linesOf()
    highlightIndex: report ? report.todayIndex : -1
    barMode: graphStyle === "bars"
    showAverage: kind !== "screen"
    showLabels: true
}
