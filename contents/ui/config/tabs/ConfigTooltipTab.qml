import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Appearance > Tooltip: what the tooltip over the panel icon says.
Kirigami.FormLayout {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    PlasmaComponents3.Switch {
        id: enabledBox
        Kirigami.FormData.label: i18n("Tooltip:")
        text: i18n("Show a tooltip over the icon")
        checked: tab.configRoot.cfg_tooltipEnabled
        onToggled: tab.configRoot.cfg_tooltipEnabled = checked
    }

    PlasmaComponents3.Switch {
        Kirigami.FormData.label: i18n("Show:")
        enabled: enabledBox.checked
        text: i18n("Today's total")
        checked: tab.configRoot.cfg_tooltipShowTotal
        onToggled: tab.configRoot.cfg_tooltipShowTotal = checked
    }

    PlasmaComponents3.Switch {
        enabled: enabledBox.checked
        text: i18n("How far the screen goal is")
        checked: tab.configRoot.cfg_tooltipShowGoal
        onToggled: tab.configRoot.cfg_tooltipShowGoal = checked
    }

    PlasmaComponents3.Switch {
        enabled: enabledBox.checked
        text: i18n("The application used most today")
        checked: tab.configRoot.cfg_tooltipShowTopApp
        onToggled: tab.configRoot.cfg_tooltipShowTopApp = checked
    }
}
