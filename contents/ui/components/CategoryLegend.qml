import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Colour key under a stacked bar chart: dot, category, time.
//   groups: [{ id, secs }] as returned by Usage.report()
ColumnLayout {
    id: legend

    property var groups: []

    spacing: Kirigami.Units.smallSpacing

    CategoryNames {
        id: names
    }

    Repeater {
        model: legend.groups

        delegate: RowLayout {
            id: row

            required property var modelData

            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.55)
                Layout.preferredHeight: Layout.preferredWidth
                Layout.alignment: Qt.AlignVCenter
                radius: width / 2
                color: names.color(row.modelData.id)
            }

            PlasmaComponents3.Label {
                text: names.label(row.modelData.id)
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            DurationLabel {
                seconds: row.modelData.secs
            }
        }
    }
}
