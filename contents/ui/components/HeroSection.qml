import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../js/usage.js" as Usage
import "../js/formatters.js" as Fmt

// Three-column hero, laid out like the weather widget's:
//   LEFT   today's total, caption, yesterday
//   CENTRE donut chart of today's usage by app
//   RIGHT  legend (doubles as hover target for the donut)
Item {
    id: hero

    property var store: null

    // Derived from the store by refresh()
    property var rawSlices: []
    property int appCount: 0
    property real yesterdaySecs: 0

    // Slice highlighted by the pointer, on the donut or in the legend (-1 = none)
    property int activeIndex: -1

    readonly property var sliceColors: ["#42a5f5", "#ff6e40", "#66bb6a", "#ab47bc"]
    readonly property color otherColor: Qt.alpha(Kirigami.Theme.textColor, 0.35)

    // Slices with their colour: the biggest apps get the sliceColors in order,
    // the merged "other" slice is muted.
    readonly property var slices: {
        var out = [];
        var p = 0;
        for (var i = 0; i < rawSlices.length; i++) {
            var s = rawSlices[i];
            out.push({
                key: s.key,
                name: s.name,
                secs: s.secs,
                fraction: s.fraction,
                other: s.other,
                color: s.other ? otherColor : sliceColors[p++ % sliceColors.length]
            });
        }
        return out;
    }

    readonly property real sideWidth: Math.max(0, (hero.width - pie.width) / 2 - Kirigami.Units.largeSpacing)

    function durationText(secs) {
        return Fmt.formatDuration(secs, i18nc("Abbreviation for hours, e.g. 2h 5m", "h"), i18nc("Abbreviation for minutes, e.g. 2h 5m", "m"), i18nc("Abbreviation for seconds, e.g. 45s", "s"));
    }

    function percentText(fraction) {
        return fraction < 0.01 ? "<1%" : Math.round(fraction * 100) + "%";
    }

    function sliceName(slice) {
        return slice.other ? i18n("Other") : slice.name;
    }

    function refresh() {
        if (!store) {
            return;
        }
        var apps = Usage.appsForRange(store.records, store.todayKey, 1);
        rawSlices = Usage.pieSlices(apps, sliceColors.length + 1);
        appCount = apps.length;
        yesterdaySecs = Usage.totalFor(store.records, Usage.shiftDateKey(store.todayKey, -1));
    }

    onSlicesChanged: {
        if (activeIndex >= slices.length) {
            activeIndex = -1;
        }
    }

    Connections {
        target: hero.store
        function onRevisionChanged() {
            hero.refresh();
        }
    }

    Component.onCompleted: refresh()

    // LEFT - total + caption + yesterday
    ColumnLayout {
        id: leftColumn
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
        }
        width: Math.min(Kirigami.Units.gridUnit * 9.5, hero.sideWidth)
        spacing: 1

        DurationLabel {
            seconds: hero.store ? hero.store.todaySecs : 0
            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 2.8)
            font.bold: true
            minimumPixelSize: 26
            fontSizeMode: Text.HorizontalFit
            Layout.maximumWidth: leftColumn.width
        }

        PlasmaComponents3.Label {
            text: i18n("Screen time today")
            font.bold: true
            font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.25)
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        PlasmaComponents3.Label {
            visible: hero.yesterdaySecs >= 1
            text: i18n("Yesterday: %1", hero.durationText(hero.yesterdaySecs))
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }

    // CENTRE - donut
    UsagePieChart {
        id: pie
        anchors.centerIn: parent
        height: parent.height
        width: height
        slices: hero.slices
        activeIndex: hero.activeIndex
        onSliceHovered: index => hero.activeIndex = index
    }

    // Centre text inside the donut hole: the hovered slice, else the app count
    ColumnLayout {
        anchors.centerIn: pie
        width: pie.width * 0.46
        spacing: 0

        PlasmaComponents3.Label {
            readonly property bool hasActive: hero.activeIndex >= 0 && hero.activeIndex < hero.slices.length
            text: hasActive ? hero.percentText(hero.slices[hero.activeIndex].fraction) : String(hero.appCount)
            font.bold: true
            font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.6)
            Layout.alignment: Qt.AlignHCenter
        }

        PlasmaComponents3.Label {
            readonly property bool hasActive: hero.activeIndex >= 0 && hero.activeIndex < hero.slices.length
            text: hasActive ? hero.sliceName(hero.slices[hero.activeIndex]) : i18np("app", "apps", hero.appCount)
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
        }
    }

    // RIGHT - legend
    ColumnLayout {
        id: legend
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        width: Math.min(Kirigami.Units.gridUnit * 10.5, hero.sideWidth)
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            visible: hero.slices.length === 0
            text: i18n("No usage recorded yet")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignRight
            Layout.fillWidth: true
        }

        Repeater {
            model: hero.slices

            delegate: RowLayout {
                id: row

                required property var modelData
                required property int index

                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                opacity: hero.activeIndex < 0 || hero.activeIndex === index ? 1.0 : 0.5

                Behavior on opacity {
                    NumberAnimation {
                        duration: 140
                    }
                }

                Rectangle {
                    Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.55)
                    Layout.preferredHeight: Layout.preferredWidth
                    Layout.alignment: Qt.AlignVCenter
                    radius: width / 2
                    color: row.modelData.color
                }

                PlasmaComponents3.Label {
                    text: hero.sliceName(row.modelData)
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.bold: hero.activeIndex === row.index
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                PlasmaComponents3.Label {
                    text: hero.percentText(row.modelData.fraction)
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.75
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered) {
                            hero.activeIndex = row.index;
                        } else if (hero.activeIndex === row.index) {
                            hero.activeIndex = -1;
                        }
                    }
                }
            }
        }
    }
}
