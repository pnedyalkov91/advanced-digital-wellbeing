import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Pill-style tab bar, same look as the weather widget's: a faint rounded track
// with a brighter pill behind the active tab and dimmed inactive labels.
//
//   model:        [{ label }]
//   currentIndex: active tab
//   tabSelected(index): emitted when a tab is clicked / activated from the keyboard
Rectangle {
    id: bar

    property var model: []
    property int currentIndex: 0

    signal tabSelected(int index)

    readonly property color fg: Kirigami.Theme.textColor

    radius: height / 2
    color: Qt.rgba(fg.r, fg.g, fg.b, 0.07)

    RowLayout {
        anchors {
            fill: parent
            margins: 3
        }
        spacing: 0
        // Every tab gets the same width. Without this, fillWidth hands out the
        // spare space on top of each label's own width, so "Reports" would be
        // wider than "Today".
        uniformCellSizes: true

        Repeater {
            model: bar.model

            delegate: QQC2.AbstractButton {
                id: tab

                required property var modelData
                required property int index

                readonly property bool isActive: bar.currentIndex === index

                Layout.fillWidth: true
                Layout.fillHeight: true
                text: modelData.label
                hoverEnabled: true
                onClicked: bar.tabSelected(index)

                background: Rectangle {
                    radius: height / 2
                    color: tab.isActive ? Qt.rgba(bar.fg.r, bar.fg.g, bar.fg.b, 0.17) : (tab.hovered ? Qt.rgba(bar.fg.r, bar.fg.g, bar.fg.b, 0.07) : "transparent")
                    border.width: tab.visualFocus ? 1 : 0
                    border.color: Kirigami.Theme.focusColor

                    Behavior on color {
                        ColorAnimation {
                            duration: 140
                        }
                    }
                }

                contentItem: PlasmaComponents3.Label {
                    text: tab.text
                    font.bold: tab.isActive
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    opacity: tab.isActive ? 1.0 : (tab.hovered ? 0.7 : 0.42)

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 140
                        }
                    }
                }
            }
        }
    }
}
