import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// "Most used app categories": up to three cards, each with the category icon,
// its name and the time spent. "Other" is left out while there is anything
// better to show.
//   groups: [{ id, secs }] as returned by Usage.report(), biggest first
ColumnLayout {
    id: cards

    property var groups: []

    readonly property var topGroups: {
        var named = groups.filter(g => g.id !== "other")
        return (named.length > 0 ? named : groups).slice(0, 3)
    }

    visible: topGroups.length > 0
    spacing: Kirigami.Units.smallSpacing

    CategoryNames {
        id: names
    }

    PlasmaComponents3.Label {
        text: i18n("Most used categories")
        font.bold: true
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: cards.topGroups

            delegate: Rectangle {
                id: card

                required property var modelData

                Layout.fillWidth: true
                // Equal widths whatever the contents
                Layout.preferredWidth: 1
                implicitHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2
                radius: Kirigami.Units.largeSpacing
                color: Qt.alpha(Kirigami.Theme.textColor, 0.07)

                ColumnLayout {
                    id: content
                    anchors {
                        fill: parent
                        margins: Kirigami.Units.largeSpacing
                    }
                    spacing: 2

                    Kirigami.Icon {
                        source: names.icon(card.modelData.id)
                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    }

                    PlasmaComponents3.Label {
                        text: names.label(card.modelData.id)
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.75
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    DurationLabel {
                        seconds: card.modelData.secs
                        font.bold: true
                    }
                }
            }
        }
    }
}
