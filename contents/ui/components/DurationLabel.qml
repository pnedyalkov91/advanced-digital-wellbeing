import QtQuick
import org.kde.plasma.components as PlasmaComponents3

// A label that shows a number of seconds in words: "2 hours 5 minutes", "5 minutes"
// or "42 seconds" (see DurationFormat).
PlasmaComponents3.Label {
    property real seconds: 0

    DurationFormat {
        id: format
    }

    text: format.text(seconds)
}
