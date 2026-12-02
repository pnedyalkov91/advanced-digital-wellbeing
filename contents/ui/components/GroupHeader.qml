import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// The heading of a group of the Dashboard or Reports: its name and a thin line that
// runs to the right edge, like "Applications ──────────". Anything put inside it (a
// button such as "See all") sits at the right end, after the line.
RowLayout {
    id: header

    property string title: ""
    default property alias trailing: trailingRow.data

    spacing: Kirigami.Units.largeSpacing

    PlasmaComponents3.Label {
        text: header.title
        font.bold: true
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        Layout.alignment: Qt.AlignVCenter
        color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
    }

    RowLayout {
        id: trailingRow
        visible: visibleChildren.length > 0
        spacing: Kirigami.Units.smallSpacing
    }
}
