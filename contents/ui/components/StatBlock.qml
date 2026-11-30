import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Small caption above a bold duration, like the High / Low blocks of the weather hero.
ColumnLayout {
    id: block

    property string title: ""
    property real seconds: 0
    property color accent: Kirigami.Theme.textColor

    spacing: 1

    PlasmaComponents3.Label {
        text: block.title
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.75
        Layout.alignment: Qt.AlignHCenter
    }

    DurationLabel {
        seconds: block.seconds
        color: block.accent
        font.bold: true
        font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.4)
        Layout.alignment: Qt.AlignHCenter
    }
}
