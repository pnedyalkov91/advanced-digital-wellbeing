import QtQuick
import org.kde.kirigami as Kirigami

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
