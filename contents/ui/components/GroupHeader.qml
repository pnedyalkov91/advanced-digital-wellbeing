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

    // The gaps are margins, so that nothing is left over when there is no button.
    // (The row of buttons must not hide itself while it has no visible button: a
    // child of a hidden item is hidden too, so a button that shows up later, such as
    // "Add timer" after the editor was closed, would never be seen again.)
    spacing: 0

    PlasmaComponents3.Label {
        text: header.title
        font.bold: true
        Layout.rightMargin: Kirigami.Units.largeSpacing
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        Layout.alignment: Qt.AlignVCenter
        Layout.rightMargin: trailingRow.implicitWidth > 0 ? Kirigami.Units.largeSpacing : 0
        color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
    }

    RowLayout {
        id: trailingRow
        spacing: Kirigami.Units.smallSpacing
    }
}
