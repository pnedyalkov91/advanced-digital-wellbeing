import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../js/usage.js" as Usage

// One bar per day or month, oldest to newest, each stacked by app category in
// the category's colour (biggest at the bottom). The label of the last bar
// (today / this month) is bold.
//
//   bars:   [{ key, secs, parts: [{ id, secs }] }]; key is "YYYY-MM-DD", or
//           "YYYY-MM" when unit is "month"
//   unit:   "hour" (key "0".."23") | "day" | "month"
//   period: "today" | "week" | "month" | "year", decides how bars are labelled
//   highlightIndex: bar drawn emphasised (default: the last one; for hours, the current hour)
Item {
    DurationFormat {
        id: fmtDuration
    }

    id: chart

    property var bars: []
    property string unit: "day"
    property string period: "week"
    property int highlightIndex: bars.length - 1

    readonly property bool narrow: unit === "hour" || period === "month"

    CategoryNames {
        id: names
    }

    readonly property real maxSecs: {
        var m = 0;
        for (var i = 0; i < bars.length; i++) {
            m = Math.max(m, bars[i].secs);
        }
        return m;
    }

    // Bars of the 30-day and hourly views are too narrow to label each one.
    readonly property int labelEvery: unit === "hour" ? 3 : (period === "month" ? 5 : 1)

    function isLabelled(index) {
        // Hours are labelled from midnight (0, 3, 6 ...), the others back from the last bar
        return unit === "hour" ? index % labelEvery === 0 : (bars.length - 1 - index) % labelEvery === 0;
    }

    // Stands in for a bar that is gone while its column is being removed
    function emptyBar() {
        return { key: unit === "month" ? "2000-01" : (unit === "hour" ? "0" : "2000-01-01"), secs: 0, parts: [] }
    }

    function barDate(key) {
        return unit === "month" ? Usage.parseMonthKey(key) : Usage.parseDateKey(key);
    }

    function shortLabel(key) {
        if (unit === "hour") {
            return key;
        }
        var d = barDate(key);
        if (unit === "month") {
            return Qt.locale().monthName(d.getMonth(), Locale.ShortFormat);
        }
        return period === "week" ? Qt.locale().dayName(d.getDay(), Locale.ShortFormat) : String(d.getDate());
    }

    function durationText(secs) {
        return fmtDuration.text(secs);
    }

    // Date, total and the split by category, newest part last
    function tooltipText(bar) {
        var lines = [longLabel(bar.key) + ": " + durationText(bar.secs)];
        var parts = bar.parts || [];
        if (parts.length > 1) {
            for (var i = 0; i < parts.length; i++) {
                lines.push(names.label(parts[i].id) + ": " + durationText(parts[i].secs));
            }
        }
        return lines.join("\n");
    }

    function longLabel(key) {
        if (unit === "hour") {
            return ("0" + key).slice(-2) + ":00";
        }
        var d = barDate(key);
        return unit === "month" ? Qt.locale().toString(d, "MMMM yyyy") : Qt.formatDate(d, Locale.LongFormat);
    }

    RowLayout {
        anchors.fill: parent
        spacing: chart.narrow ? 2 : Kirigami.Units.smallSpacing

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
                        text: chart.shortLabel(column.modelData.key)
                        font.weight: column.isLast ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }
    }
}
