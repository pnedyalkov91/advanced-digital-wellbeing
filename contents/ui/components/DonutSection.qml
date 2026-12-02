import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../js/usage.js" as Usage

// A donut chart with its legend, for one group of the Dashboard or Reports: the donut
// on the left, and on the right what each slice is and its share. Pointing at a slice
// (or at its row) shows its share and name in the hole.
//
//   mode:   "apps"       the slices are applications; give `apps` (as Usage.report()
//                        returns them, biggest first)
//           "categories" the slices are categories; give `groups` (the same)
// Only the biggest few are slices of their own; the rest are one muted "Other" slice.
Item {
    id: donut

    property string mode: "apps"
    property var apps: []
    property var groups: []

    // Slice highlighted by the pointer, on the donut or in the legend (-1 = none)
    property int activeIndex: -1

    readonly property bool byCategory: mode === "categories"
    readonly property int itemCount: byCategory ? groups.length : apps.length
    readonly property color otherColor: Qt.alpha(Kirigami.Theme.textColor, 0.35)
    readonly property real donutSize: Math.round(Kirigami.Units.gridUnit * 6.2)

    CategoryNames {
        id: names
    }

    function categorySlices() {
        var items = groups.map(g => ({
                    key: g.id,
                    name: names.label(g.id),
                    secs: g.secs
                }));
        return Usage.pieSlices(items, 6).map(s => ({
                    key: s.key,
                    name: s.name,
                    secs: s.secs,
                    fraction: s.fraction,
                    other: s.other,
                    color: s.other ? otherColor : names.color(s.key)
                }));
    }

    readonly property var slices: byCategory ? categorySlices() : Usage.donutSlices(apps, otherColor)

    function percentText(fraction) {
        return fraction < 0.01 ? "<1%" : Math.round(fraction * 100) + "%";
    }

    function sliceName(slice) {
        return slice.other ? i18n("Other") : slice.name;
    }

    onSlicesChanged: {
        if (activeIndex >= slices.length) {
            activeIndex = -1;
        }
    }

    implicitHeight: donutSize

    RowLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.gridUnit

        // The donut, with its centre text
        Item {
            Layout.preferredWidth: donut.donutSize
            Layout.preferredHeight: donut.donutSize
            Layout.alignment: Qt.AlignVCenter

            UsagePieChart {
                id: pie
                anchors.fill: parent
                slices: donut.slices
                activeIndex: donut.activeIndex
                onSliceHovered: index => donut.activeIndex = index
            }

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width * 0.46
                spacing: 0

                PlasmaComponents3.Label {
                    readonly property bool hasActive: donut.activeIndex >= 0 && donut.activeIndex < donut.slices.length
                    text: hasActive ? donut.percentText(donut.slices[donut.activeIndex].fraction) : String(donut.itemCount)
                    font.bold: true
                    font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.6)
                    Layout.alignment: Qt.AlignHCenter
                }

                PlasmaComponents3.Label {
                    readonly property bool hasActive: donut.activeIndex >= 0 && donut.activeIndex < donut.slices.length
                    text: hasActive ? donut.sliceName(donut.slices[donut.activeIndex]) : (donut.byCategory ? i18np("category", "categories", donut.itemCount) : i18np("app", "apps", donut.itemCount))
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.75
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                }
            }
        }

        // The legend: what each slice is, its time and its share
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                visible: donut.slices.length === 0
                text: i18n("No usage recorded yet")
                opacity: 0.75
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            Repeater {
                model: donut.slices

                delegate: RowLayout {
                    id: row

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    opacity: donut.activeIndex < 0 || donut.activeIndex === index ? 1.0 : 0.5

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 140
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.6)
                        Layout.preferredHeight: Layout.preferredWidth
                        Layout.alignment: Qt.AlignVCenter
                        radius: width / 2
                        color: row.modelData.color
                    }

                    PlasmaComponents3.Label {
                        text: donut.sliceName(row.modelData)
                        font.bold: donut.activeIndex === row.index
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    PlasmaComponents3.Label {
                        text: donut.percentText(row.modelData.fraction)
                        opacity: 0.75
                    }

                    HoverHandler {
                        onHoveredChanged: {
                            if (hovered) {
                                donut.activeIndex = row.index;
                            } else if (donut.activeIndex === row.index) {
                                donut.activeIndex = -1;
                            }
                        }
                    }
                }
            }
        }
    }
}
