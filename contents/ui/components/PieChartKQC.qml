import QtQuick
import org.kde.quickcharts as Charts

// KQuickCharts backend of UsagePieChart (org.kde.quickcharts, KDE Frameworks 6).
// One value source = one ring, and the values inside it are its slices.
// Chart.IndexSourceValues makes colorSource colour each value, not each source.
Item {
    id: root

    property var host: null

    Charts.PieChart {
        anchors.centerIn: parent
        width: root.host ? root.host.outerRadius * 2 : 0
        height: width

        thickness: root.host ? root.host.thickness : 0
        filled: false
        fromAngle: 0
        toAngle: 360
        backgroundColor: "transparent"
        indexingMode: Charts.Chart.IndexSourceValues

        valueSources: [
            Charts.ArraySource {
                array: root.host ? root.host.values : []
            }
        ]
        colorSource: Charts.ArraySource {
            array: root.host ? root.host.colors : []
        }
    }
}
