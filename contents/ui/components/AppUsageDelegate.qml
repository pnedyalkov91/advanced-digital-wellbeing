import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmaComponents3.ItemDelegate {
    id: delegate

    // Roles from the ListModel in FullRepresentation
    required property string appKey
    required property string appName
    required property real secs
    required property real fraction

    width: ListView.view ? ListView.view.width : implicitWidth
    hoverEnabled: false

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Icon {
            // The normalized desktop-file id doubles as the icon name for most apps.
            source: delegate.appKey
            fallback: "application-x-executable"
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
        }

        ColumnLayout {
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true

            RowLayout {
                Layout.fillWidth: true

                PlasmaComponents3.Label {
                    text: delegate.appName
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                DurationLabel {
                    seconds: delegate.secs
                }
            }

            PlasmaComponents3.ProgressBar {
                from: 0
                to: 1
                value: delegate.fraction
                Layout.fillWidth: true
            }
        }
    }
}
