import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// A switch with its text beside it. The text wraps when the window is narrow (the
// text of a Switch itself does not, and would be cut off).
RowLayout {
    id: item

    property string text: ""
    property alias checked: toggle.checked

    signal toggled

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents3.Switch {
        id: toggle
        Layout.alignment: Qt.AlignTop
        onToggled: item.toggled()
    }

    QQC2.Label {
        text: item.text
        wrapMode: Text.Wrap
        enabled: item.enabled
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignVCenter

        // The text also turns the switch
        MouseArea {
            anchors.fill: parent
            onClicked: toggle.toggle()
        }
    }
}
