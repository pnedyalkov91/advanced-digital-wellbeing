import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "components"

MouseArea {
    id: compact

    property real seconds: 0
    property bool showTotal: true
    property bool vertical: false
    property string iconName: "preferences-system-time"

    readonly property bool showLabel: showTotal && !vertical

    signal toggled()

    hoverEnabled: true
    onClicked: toggled()

    Layout.minimumWidth: showLabel ? row.implicitWidth : Kirigami.Units.iconSizes.small
    Layout.minimumHeight: Kirigami.Units.iconSizes.small
    Layout.preferredWidth: showLabel ? row.implicitWidth : Kirigami.Units.iconSizes.medium
    Layout.preferredHeight: Kirigami.Units.iconSizes.medium

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: compact.iconName
            fallback: "preferences-system-time"
            active: compact.containsMouse
            Layout.fillHeight: true
            Layout.preferredWidth: compact.height
        }

        DurationLabel {
            visible: compact.showLabel
            seconds: compact.seconds
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
