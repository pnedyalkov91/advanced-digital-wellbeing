import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../js/usage.js" as Usage
import "../js/formatters.js" as Fmt

// Seven bars, oldest to newest. `days` is [{ day: "YYYY-MM-DD", secs }].
Item {
    id: chart

    property var days: []
    property string todayKey: ""

    readonly property real maxSecs: {
        var m = 0;
        for (var i = 0; i < days.length; i++) {
            m = Math.max(m, days[i].secs);
        }
        return m;
    }

    RowLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: chart.days

            delegate: ColumnLayout {
                id: column

                required property var modelData

                readonly property bool isToday: modelData.day === chart.todayKey
                readonly property string weekday: Qt.locale().dayName(Usage.parseDateKey(modelData.day).getDay(), Locale.ShortFormat)

                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Kirigami.Units.smallSpacing

                Item {
                    id: barArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width * 0.6, Kirigami.Units.gridUnit * 2)
                        height: chart.maxSecs > 0 && column.modelData.secs > 0 ? Math.max(3, column.modelData.secs / chart.maxSecs * parent.height) : 0
                        radius: Kirigami.Units.smallSpacing / 2
                        color: column.isToday ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.highlightColor, 0.5)
                    }

                    HoverHandler {
                        id: hover
                    }

                    PlasmaComponents3.ToolTip {
                        visible: hover.hovered
                        text: column.weekday + ": " + Fmt.formatDuration(column.modelData.secs, i18nc("Abbreviation for hours, e.g. 2h 5m", "h"), i18nc("Abbreviation for minutes, e.g. 2h 5m", "m"), i18nc("Abbreviation for seconds, e.g. 45s", "s"))
                    }
                }

                PlasmaComponents3.Label {
                    text: column.weekday
                    font.weight: column.isToday ? Font.DemiBold : Font.Normal
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                }
            }
        }
    }
}
