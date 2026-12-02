import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// What the screen was doing in a period: on (unlocked), locked, or off (the
// computer was off or asleep, or the session was not running), as a proportion
// bar with the time and share of each.
//   screen: { on, locked, off, tracked } seconds, see Usage.screenForPeriod()
Item {
    id: stats

    property var screen: ({ on: 0, locked: 0, off: 0, tracked: 0 })

    readonly property real tracked: screen && screen.tracked ? screen.tracked : 0
    readonly property var parts: [
        { id: "on", label: i18n("Screen on"), color: Kirigami.Theme.highlightColor },
        { id: "locked", label: i18n("Locked"), color: Kirigami.Theme.neutralTextColor },
        { id: "off", label: i18n("Off"), color: Qt.alpha(Kirigami.Theme.textColor, 0.35) }
    ]

    function secsOf(id) {
        return screen && screen[id] ? screen[id] : 0
    }

    function percentText(secs) {
        var f = tracked > 0 ? secs / tracked : 0
        return secs > 0 && f < 0.01 ? "<1%" : Math.round(f * 100) + "%"
    }

    visible: tracked >= 1
    implicitHeight: content.implicitHeight

    ColumnLayout {
        id: content
        width: parent.width
        spacing: Kirigami.Units.smallSpacing

        // Proportion bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 0.6)
            radius: height / 2
            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
            clip: true

            Row {
                anchors.fill: parent

                Repeater {
                    model: stats.parts

                    delegate: Rectangle {
                        required property var modelData

                        width: stats.tracked > 0 ? parent.width * stats.secsOf(modelData.id) / stats.tracked : 0
                        height: parent.height
                        color: modelData.color
                    }
                }
            }
        }

        // On / locked / off, side by side with a thin line between them
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: 0

            Repeater {
                model: stats.parts

                delegate: RowLayout {
                    id: cell

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 0

                    // The line between this cell and the one before it
                    Rectangle {
                        visible: cell.index > 0
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        RowLayout {
                            spacing: Kirigami.Units.smallSpacing

                            Rectangle {
                                Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.55)
                                Layout.preferredHeight: Layout.preferredWidth
                                Layout.alignment: Qt.AlignVCenter
                                radius: width / 2
                                color: cell.modelData.color
                            }

                            PlasmaComponents3.Label {
                                text: cell.modelData.label
                                opacity: 0.75
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        DurationLabel {
                            seconds: stats.secsOf(cell.modelData.id)
                            font.bold: true
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                        }

                        PlasmaComponents3.Label {
                            text: stats.percentText(stats.secsOf(cell.modelData.id))
                            opacity: 0.75
                        }
                    }
                }
            }
        }
    }
}
