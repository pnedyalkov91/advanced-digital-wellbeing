import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid
import "tabs"
import "../js/tray.js" as Tray

// "Appearance" settings page, in four tabs like the Advanced Weather Widget's:
//   Panel    what the widget looks like in the panel (called "System Tray" there,
//            where the icon is the only thing that can be set)
//   Widget   the popup
//   Tooltip  what the tooltip over the panel icon says
//   Misc     smaller things
//
// The page owns every cfg_ value (the settings dialog reads and writes them by
// name on this item); the tabs get this item as `configRoot` and bind to it.
KCM.SimpleKCM {
    id: root

    // Where the widget is placed (see js/tray.js): "tray", "panel" or "desktop".
    // The Panel and Tooltip tabs are about the icon in a panel or in the tray, so
    // they are read-only (or in the tray, in part) where there is none.
    readonly property string placement: Tray.placement(Plasmoid.containment, Plasmoid.formFactor)
    readonly property bool inSystemTray: placement === "tray"
    readonly property bool onDesktop: placement === "desktop"

    // Panel
    property bool cfg_showTotalInCompact: true
    property string cfg_panelIcon: "preferences-system-time"
    // Widget
    property string cfg_desktopBackground: "plasma"
    property int cfg_desktopBackgroundOpacity: 60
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
    property string cfg_desktopBackgroundDefault: "plasma"
    property int cfg_desktopBackgroundOpacityDefault: 60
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
            icon.name: root.inSystemTray ? "systemtray" : "view-list-details"
            text: root.inSystemTray ? i18n("System Tray") : i18n("Panel")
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

        // In the tray the icon can be chosen, but the tray decides how it looks (its
        // size, and no label beside it). On the desktop there is no icon at all.
        Kirigami.InlineMessage {
            visible: tabBar.currentIndex === 0 && root.inSystemTray
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("This widget is in the System Tray. You can choose its icon here, but the tray decides how the icon looks (its size, and no label beside it), so the Label settings are read-only. They apply when the widget is placed directly on a panel.")
        }

        Kirigami.InlineMessage {
            visible: tabBar.currentIndex === 0 && root.onDesktop
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("These settings are not used when the widget is placed on the desktop: there it has no icon, and the popup is shown as it is. They apply when the widget is placed on a panel or in the System Tray.")
        }

        Kirigami.InlineMessage {
            visible: tabBar.currentIndex === 2 && root.onDesktop
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("The tooltip is shown over the icon of the widget in a panel or in the System Tray. On the desktop the widget has no icon, so these settings are read-only and not used.")
        }

        ConfigPanelTab {
            visible: tabBar.currentIndex === 0
            iconEditable: !root.onDesktop
            labelEditable: !root.inSystemTray && !root.onDesktop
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
            enabled: !root.onDesktop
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
