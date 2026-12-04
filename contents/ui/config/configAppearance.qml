import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid
import "tabs"
import "../js/tray.js" as Tray

// "Appearance" settings page, in four tabs like the Advanced Weather Widget's:
//   Panel    what the widget looks like in the panel
//   Widget   the popup
//   Tooltip  what the tooltip over the panel icon says
//   Misc     smaller things
//
// The page owns every cfg_ value (the settings dialog reads and writes them by
// name on this item); the tabs get this item as `configRoot` and bind to it.
KCM.SimpleKCM {
    id: root

    // The settings were opened for a widget in the system tray (see js/tray.js)
    readonly property bool inSystemTray: Tray.isSystemTray(Plasmoid.containment)

    // Panel
    property bool cfg_showTotalInCompact: true
    property string cfg_panelIcon: "preferences-system-time"
    // Widget
    property string cfg_defaultTab: "dashboard"
    property int cfg_topAppsCount: 5
    property int cfg_popupWidth: 30
    property int cfg_popupHeight: 35
    // Tooltip
    property bool cfg_tooltipEnabled: true
    property bool cfg_tooltipShowTotal: true
    property bool cfg_tooltipShowScreen: false
    property bool cfg_tooltipShowGoal: false
    property bool cfg_tooltipShowTimers: false
    property bool cfg_tooltipShowTopApp: false
    property int cfg_tooltipTopAppsCount: 3
    // Misc
    property bool cfg_showLockedHint: true
    property bool cfg_showEditButton: true
    property string cfg_dashboardLayout: ""
    property string cfg_reportsLayout: ""

    property bool cfg_showTotalInCompactDefault: true
    property string cfg_panelIconDefault: "preferences-system-time"
    property string cfg_defaultTabDefault: "dashboard"
    property int cfg_topAppsCountDefault: 5
    property int cfg_popupWidthDefault: 30
    property int cfg_popupHeightDefault: 35
    property bool cfg_tooltipEnabledDefault: true
    property bool cfg_tooltipShowTotalDefault: true
    property bool cfg_tooltipShowScreenDefault: false
    property bool cfg_tooltipShowGoalDefault: false
    property bool cfg_tooltipShowTimersDefault: false
    property bool cfg_tooltipShowTopAppDefault: false
    property int cfg_tooltipTopAppsCountDefault: 3
    property bool cfg_showLockedHintDefault: true
    property bool cfg_showEditButtonDefault: true
    property string cfg_dashboardLayoutDefault: ""
    property string cfg_reportsLayoutDefault: ""

    header: PlasmaComponents3.TabBar {
        id: tabBar

        PlasmaComponents3.TabButton {
            icon.name: "view-list-details"
            text: i18n("Panel")
        }
        PlasmaComponents3.TabButton {
            icon.name: "window"
            text: i18n("Widget")
        }
        PlasmaComponents3.TabButton {
            icon.name: "dialog-information"
            text: i18n("Tooltip")
        }
        PlasmaComponents3.TabButton {
            icon.name: "configure"
            text: i18n("Misc")
        }
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: Kirigami.Units.largeSpacing

        // In the tray the panel settings do not apply: the tray decides how its icons
        // look. The tab stays visible, but cannot be changed.
        Kirigami.InlineMessage {
            visible: tabBar.currentIndex === 0 && root.inSystemTray
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("This widget is in the System Tray, which decides how its icon looks: its size, and no label beside it. The settings of this tab are read-only here. They apply when the widget is placed directly on a panel.")
        }

        ConfigPanelTab {
            visible: tabBar.currentIndex === 0
            enabled: !root.inSystemTray
            configRoot: root
            Layout.fillWidth: true
        }

        ConfigWidgetTab {
            visible: tabBar.currentIndex === 1
            configRoot: root
            Layout.fillWidth: true
        }

        ConfigTooltipTab {
            visible: tabBar.currentIndex === 2
            configRoot: root
            Layout.fillWidth: true
        }

        ConfigMiscTab {
            visible: tabBar.currentIndex === 3
            configRoot: root
            Layout.fillWidth: true
        }
    }
}
