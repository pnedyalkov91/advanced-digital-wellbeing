import QtQuick
import QtQuick.Dialogs
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// A color setting as a swatch alone, for places where a ColorField is too wide:
// a click opens a color dialog, the tooltip says the color. `value` is "#rrggbb",
// or empty for the default, which is drawn as `fallback`. Nothing is written here:
// the owner answers picked().
Rectangle {
    id: swatch

    property string value: ""
    property color fallback: Kirigami.Theme.textColor
    property string title: ""
    // Says what the swatch is, in the tooltip, before the color
    property string description: ""

    signal picked(string color)

    implicitWidth: Kirigami.Units.gridUnit * 1.5
    implicitHeight: Kirigami.Units.gridUnit * 1.5
    radius: 4
    color: value !== "" ? value : fallback
    border.width: 1
    border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, hover.hovered ? 0.7 : 0.3)

    ColorDialog {
        id: dialog
        title: swatch.title
        onAccepted: swatch.picked(selectedColor.toString())
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: {
            dialog.selectedColor = swatch.color;
            dialog.open();
        }
    }

    PlasmaComponents3.ToolTip.text: (swatch.description !== "" ? swatch.description + ": " : "") + (swatch.value !== "" ? swatch.value : i18n("Default"))
    PlasmaComponents3.ToolTip.visible: hover.hovered
    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
}
