import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import ".."

// Appearance > Tooltip: what the tooltip over the panel icon says.
ConfigGrid {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Tooltip")
    }

    FormRow {
        label: i18n("Tooltip:")

        LabeledSwitch {
            id: enabledSwitch
            text: checked ? i18n("Shown over the icon") : i18n("Disabled")
            checked: tab.configRoot.cfg_tooltipEnabled
            onToggled: tab.configRoot.cfg_tooltipEnabled = checked
        }
    }

    SectionHeader {
        title: i18n("Content")
        visible: enabledSwitch.checked
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Screen time:")

        LabeledSwitch {
            text: checked ? i18n("Show today's total") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowTotal
            onToggled: tab.configRoot.cfg_tooltipShowTotal = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Screen on, locked, off:")

        LabeledSwitch {
            text: checked ? i18n("Show how long the screen was on, locked and off today") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowScreen
            onToggled: tab.configRoot.cfg_tooltipShowScreen = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Screen goal:")

        LabeledSwitch {
            text: checked ? i18n("Show how far the goal is") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowGoal
            onToggled: tab.configRoot.cfg_tooltipShowGoal = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Timers:")

        LabeledSwitch {
            text: checked ? i18n("Show how far each timer is") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowTimers
            onToggled: tab.configRoot.cfg_tooltipShowTimers = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked
        label: i18n("Most used applications:")

        LabeledSwitch {
            id: topAppsSwitch
            text: checked ? i18n("Shown") : i18n("Hidden")
            checked: tab.configRoot.cfg_tooltipShowTopApp
            onToggled: tab.configRoot.cfg_tooltipShowTopApp = checked
        }
    }

    FormRow {
        visible: enabledSwitch.checked && topAppsSwitch.checked
        label: i18n("How many (up to 5):")

        PlasmaComponents3.SpinBox {
            from: 1
            to: 5
            value: tab.configRoot.cfg_tooltipTopAppsCount
            onValueModified: tab.configRoot.cfg_tooltipTopAppsCount = value
        }
    }
}
