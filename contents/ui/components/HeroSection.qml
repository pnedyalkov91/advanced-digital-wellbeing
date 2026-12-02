import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// The total at the top of the Dashboard (today) and of Reports (the period shown
// there): the big number, a caption under it and a comparison line. The donut charts
// are in the Categories and Applications groups (see DonutSection).
//   totalSecs:   the big number
//   title:       caption under it
//   compareText: small line under the caption (yesterday, the average); may be empty
Item {
    id: hero

    property real totalSecs: 0
    property string title: ""
    property string compareText: ""

    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 1

        DurationLabel {
            seconds: hero.totalSecs
            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 2.8)
            font.bold: true
            minimumPixelSize: 14
            fontSizeMode: Text.HorizontalFit
            Layout.maximumWidth: column.width
        }

        PlasmaComponents3.Label {
            text: hero.title
            font.bold: true
            font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 1.25)
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        PlasmaComponents3.Label {
            visible: hero.compareText !== ""
            text: hero.compareText
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
}
