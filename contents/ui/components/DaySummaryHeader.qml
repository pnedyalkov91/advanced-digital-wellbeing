import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Big total plus a subtitle line. averageSeconds < 0 hides the average.
ColumnLayout {
    id: header

    property real seconds: 0
    property string subtitle: ""
    property real averageSeconds: -1

    spacing: 0

    DurationLabel {
        seconds: header.seconds
        font.pointSize: Math.round(Kirigami.Theme.defaultFont.pointSize * 2.4)
        font.weight: Font.DemiBold
    }

    RowLayout {
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            text: header.subtitle
            opacity: 0.7
        }

        PlasmaComponents3.Label {
            visible: header.averageSeconds >= 0
            text: i18n("· Daily average:")
            opacity: 0.7
        }

        DurationLabel {
            visible: header.averageSeconds >= 0
            seconds: Math.max(0, header.averageSeconds)
            opacity: 0.7
        }
    }
}
