import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../js/usage.js" as Usage

// One bar per hour, day, week or month, oldest to newest, each stacked by app
// category in the category's colour (biggest at the bottom). Every slot of the period
// has its bar, also the empty ones, so a day always shows all 24 hours, a week all 7
// days, a year all 12 months (or all its weeks). The bar of the present moment is
// drawn emphasised and its label is bold.
//
//   bars:   [{ key, secs, parts: [{ id, secs }], from?, to?, week? }] as returned by
//           Usage.report(). key is the hour "0".."23", a day key "YYYY-MM-DD", a month
//           key "YYYY-MM", or for a week its first day; from / to / week describe a week
//   unit:   "hour" | "day" | "week" | "month"
//   highlightIndex: bar drawn emphasised (default: the last one; -1 for none)
//   drillable: bars can be opened with a double click; barActivated(key) is then
//           emitted with the bar's key
//
// Labels are as many as fit: all of them when there is room, otherwise every second,
// third ... one.
Item {
    DurationFormat {
        id: fmtDuration
    }

    id: chart

    property var bars: []
    property string unit: "day"
    property int highlightIndex: bars.length - 1
    property bool drillable: false

    signal barActivated(string key)

    // Hours and weeks are many narrow bars
    readonly property bool narrow: unit === "hour" || unit === "week"
    readonly property real barSpacing: narrow ? 2 : Kirigami.Units.smallSpacing
    readonly property real slotWidth: bars.length > 0 ? Math.max(1, (width - (bars.length - 1) * barSpacing) / bars.length) : width

    // Many narrow bars get a smaller label to fit more of them
    readonly property font labelFont: narrow ? Kirigami.Theme.smallFont : Kirigami.Theme.defaultFont
    // With room for it a week is "W44", else just "44"
    readonly property bool weekPrefix: slotWidth >= Kirigami.Units.gridUnit * 2.4

    CategoryNames {
        id: names
    }

    // The longest short month or weekday name of the language, which decides how
    // wide the labels of months and days can get
    function longestName(count, nameOf) {
        var longest = "";
        for (var i = 0; i < count; i++) {
            var n = nameOf(i);
            if (n.length > longest.length) {
                longest = n;
            }
        }
        return longest;
    }

    readonly property string longestMonth: longestName(12, i => Qt.locale().monthName(i, Locale.ShortFormat))
    readonly property string longestDay: longestName(7, i => Qt.locale().dayName(i, Locale.ShortFormat))

    // The widest label there can be, to know how many fit
    TextMetrics {
        id: probe
        font: chart.labelFont
        text: chart.unit === "hour" ? "00" : (chart.unit === "week" ? (chart.weekPrefix ? "W00" : "00") : (chart.unit === "month" ? chart.longestMonth : chart.longestDay + " 28"))
    }

    readonly property real maxSecs: {
        var m = 0;
        for (var i = 0; i < bars.length; i++) {
            m = Math.max(m, bars[i].secs);
        }
        return m;
    }

    // Every how many bars one is labelled: 1 when all labels fit
    readonly property int labelEvery: Math.max(1, Math.ceil((probe.width + Kirigami.Units.smallSpacing) / slotWidth))

    function isLabelled(index) {
        return index % labelEvery === 0;
    }

    // Stands in for a bar that is gone while its column is being removed
    function emptyBar() {
        return { key: unit === "month" ? "2000-01" : (unit === "hour" ? "0" : "2000-01-01"), secs: 0, parts: [], week: 0 }
    }

    function barDate(key) {
        return unit === "month" ? Usage.parseMonthKey(key) : Usage.parseDateKey(key);
    }

    function shortLabel(bar) {
        if (unit === "hour") {
            return bar.key;
        }
        if (unit === "week") {
            return weekPrefix ? "W" + bar.week : String(bar.week);
        }
        var d = barDate(bar.key);
        if (unit === "month") {
            return Qt.locale().monthName(d.getMonth(), Locale.ShortFormat);
        }
        return Qt.locale().toString(d, "ddd d");
    }

    function durationText(secs) {
        return fmtDuration.text(secs);
    }

    // Date, total and the split by category, newest part last
    function tooltipText(bar) {
        var lines = [longLabel(bar) + ": " + durationText(bar.secs)];
        var parts = bar.parts || [];
        if (parts.length > 1) {
            for (var i = 0; i < parts.length; i++) {
                lines.push(names.label(parts[i].id) + ": " + durationText(parts[i].secs));
            }
        }
        if (drillable) {
            lines.push(i18n("Double-click to open"));
        }
        return lines.join("\n");
    }

    function longLabel(bar) {
        if (unit === "hour") {
            return ("0" + bar.key).slice(-2) + ":00";
        }
        if (unit === "week") {
            var from = bar.from !== undefined ? bar.from : bar.key;
            var to = bar.to !== undefined ? bar.to : bar.key;
            var range = from === to ? Qt.formatDate(Usage.parseDateKey(from), "d MMM") : Qt.formatDate(Usage.parseDateKey(from), "d MMM") + " – " + Qt.formatDate(Usage.parseDateKey(to), "d MMM");
            return i18n("Week %1 (%2)", bar.week, range);
        }
        var d = barDate(bar.key);
        return unit === "month" ? Qt.locale().toString(d, "MMMM yyyy") : Qt.formatDate(d, Locale.LongFormat);
    }

    RowLayout {
        anchors.fill: parent
        spacing: chart.barSpacing

        // The model is the number of bars, not the bars: the bars are a new array
        // on every refresh, which would rebuild every column (and hide the tooltip
        // being shown) once a second. Each column reads its bar by position.
        Repeater {
            model: chart.bars.length

            delegate: ColumnLayout {
                id: column

                required property int index

                readonly property var modelData: chart.bars[index] !== undefined ? chart.bars[index] : chart.emptyBar()

                readonly property bool isLast: index === chart.highlightIndex
                readonly property bool labelled: chart.isLabelled(index)

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: Kirigami.Units.smallSpacing

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // Under the pointer, a bar that can be opened is marked
                    Rectangle {
                        anchors.fill: parent
                        radius: Kirigami.Units.smallSpacing
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                        visible: chart.drillable && hover.hovered
                    }

                    // The bar: category segments stacked from the bottom up.
                    Item {
                        id: bar

                        readonly property real fullHeight: chart.maxSecs > 0 && column.modelData.secs > 0 ? Math.max(3, column.modelData.secs / chart.maxSecs * parent.height) : 0

                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width * (chart.narrow ? 0.8 : 0.6), Kirigami.Units.gridUnit * 2)
                        height: fullHeight

                        // Column lays out top to bottom, so the biggest part comes last.
                        Column {
                            anchors.fill: parent

                            Repeater {
                                model: (column.modelData.parts || []).length

                                delegate: Rectangle {
                                    required property int index

                                    // Biggest part last (Column lays out top to bottom)
                                    readonly property var modelData: {
                                        var parts = column.modelData.parts || []
                                        return parts[parts.length - 1 - index] || { id: "other", secs: 0 }
                                    }

                                    width: parent.width
                                    height: column.modelData.secs > 0 ? bar.fullHeight * modelData.secs / column.modelData.secs : 0
                                    color: names.color(modelData.id)
                                    opacity: column.isLast ? 1.0 : 0.85
                                }
                            }
                        }
                    }

                    HoverHandler {
                        id: hover
                        cursorShape: chart.drillable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }

                    // Double click opens the bar (the next smaller period)
                    TapHandler {
                        enabled: chart.drillable
                        onDoubleTapped: chart.barActivated(column.modelData.key)
                    }

                    PlasmaComponents3.ToolTip {
                        visible: hover.hovered
                        text: chart.tooltipText(column.modelData)
                    }
                }

                // The label may be wider than a narrow bar's column, so it is
                // centred on the column instead of being laid out inside it.
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: label.implicitHeight

                    PlasmaComponents3.Label {
                        id: label
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: column.labelled
                        text: chart.shortLabel(column.modelData)
                        font.pointSize: chart.labelFont.pointSize
                        font.weight: column.isLast ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }
    }
}
