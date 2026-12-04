import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "components"

MouseArea {
    id: compact

    property real seconds: 0
    property bool showTotal: true
    property bool vertical: false
    // (In the system tray main.qml uses CompactRepresentationInTray instead.)
    property string iconName: "preferences-system-time"

    readonly property bool showLabel: showTotal && !vertical

    signal toggled()

    hoverEnabled: true
    onClicked: toggled()

    // Only an icon is as wide as it is high: the size the panel gives it.
    Layout.minimumWidth: showLabel ? row.implicitWidth : Kirigami.Units.iconSizes.small
    Layout.minimumHeight: Kirigami.Units.iconSizes.small
    Layout.preferredWidth: showLabel ? row.implicitWidth : (vertical || compact.height <= 0 ? Kirigami.Units.iconSizes.smallMedium : compact.height)
    Layout.preferredHeight: vertical && compact.width > 0 ? compact.width : -1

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
