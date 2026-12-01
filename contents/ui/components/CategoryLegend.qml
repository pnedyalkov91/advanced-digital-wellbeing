import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Colour key under a stacked bar chart: dot, category, time.
//   groups: [{ id, secs, apps }] as returned by Usage.report(); the first few
//   applications follow the name in brackets: "Internet (Firefox, Brave, Edge, …)"
ColumnLayout {
    id: legend

    property var groups: []

    // How many applications are named after a category
    readonly property int namedApps: 3

    function appsText(group) {
        var apps = group.apps || []
        if (apps.length === 0) {
            return ""
        }
        var names = apps.slice(0, namedApps).map(a => a.name || a.key)
        return "(" + names.join(", ") + (apps.length > namedApps ? ", …" : "") + ")"
    }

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
            }

            PlasmaComponents3.Label {
                text: legend.appsText(row.modelData)
                elide: Text.ElideRight
                maximumLineCount: 1
                opacity: 0.65
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                Layout.fillWidth: true
            }

            DurationLabel {
                seconds: row.modelData.secs
            }
        }
    }
}
