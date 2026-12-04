import QtQuick
import org.kde.kirigami as Kirigami

// The widget's icon in the system tray. Built like the tray icons of Plasma's own
// applets (plasma-pa) and of the weather widget: a plain Item with the icon filling
// it, and no Layout hints. The tray decides how big its cells are (and so how big
// the icon is, in line with the icons beside it) and handles the click that opens
// the popup, so neither is done here. With size hints of its own (as the panel's
// compact view has) the icon came out bigger than the others.
Item {
    id: trayCompact

    property string iconName: "preferences-system-time"

    // Only a hint for the tray; it sets the real size
    implicitWidth: Kirigami.Units.iconSizes.smallMedium
    implicitHeight: Kirigami.Units.iconSizes.smallMedium

    // A HoverHandler takes no clicks, they go on to the tray
    HoverHandler {
        id: hover
    }

    Kirigami.Icon {
        anchors.fill: parent
        source: trayCompact.iconName
        fallback: "preferences-system-time"
        active: hover.hovered
    }
}
