import QtQuick
import org.kde.plasma.components as PlasmaComponents3

PlasmaComponents3.TabBar {
    // Number of days the view should cover.
    readonly property int rangeDays: currentIndex === 0 ? 1 : 7

    PlasmaComponents3.TabButton {
        text: i18n("Today")
    }

    PlasmaComponents3.TabButton {
        text: i18n("7 days")
    }
}
