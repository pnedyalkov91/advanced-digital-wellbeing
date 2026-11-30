import QtQuick
import org.kde.plasma.components as PlasmaComponents3
import "../js/formatters.js" as Fmt

// A label that shows a number of seconds as "2h 5m", "5m" or "42s".
PlasmaComponents3.Label {
    property real seconds: 0

    text: Fmt.formatDuration(seconds, i18nc("Abbreviation for hours, e.g. 2h 5m", "h"), i18nc("Abbreviation for minutes, e.g. 2h 5m", "m"), i18nc("Abbreviation for seconds, e.g. 45s", "s"))
}
