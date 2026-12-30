/*
 * Copyright 2026 Petar Nedyalkov
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public License as
 * published by the Free Software Foundation; either version 3 of
 * the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "controls"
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
    // A vertical panel is too narrow for text: the widget shows only its icon there
    readonly property bool inVerticalPanel: placement === "panel" && Plasmoid.formFactor === Tray.FORM_FACTOR_VERTICAL

    // Panel
    property bool cfg_showTotalInCompact: true
    property string cfg_panelIcon: "preferences-system-time"
    property string cfg_panelInfoMode: "single"
    property string cfg_panelItems: ""
    property bool cfg_panelShowIcon: true
    property bool cfg_panelFocusRing: true
    property bool cfg_panelFocusTime: true
    property bool cfg_trayFocusMinutes: false
    property string cfg_panelDurationFormat: "short"
    property string cfg_panelSeparator: "\u2022"
    property int cfg_panelItemSpacing: 6
    property int cfg_panelMultiLines: 0
    property int cfg_panelScrollSeconds: 4
    property bool cfg_panelMultiAnimate: true
    property bool cfg_panelUseSystemFont: true
    property string cfg_panelFontFamily: ""
    property int cfg_panelFontSize: 0
    property bool cfg_panelFontBold: false
    property bool cfg_panelFontItalic: false
    property string cfg_panelTextColor: ""
    property bool cfg_panelHighlightOver: true
    property bool cfg_panelShadowEnabled: false
    property string cfg_panelShadowColor: ""
    property double cfg_panelShadowIntensity: 0.8
    property int cfg_panelShadowRadius: 3
    property int cfg_panelShadowOffsetX: 0
    property int cfg_panelShadowOffsetY: 0
    // Widget
    property string cfg_defaultTab: "dashboard"
    property int cfg_topAppsCount: 5
    property int cfg_popupWidth: 30
    property int cfg_popupHeight: 35
    // Tooltip
    property bool cfg_tooltipEnabled: true
    property bool cfg_tooltipShowScreen: false
    property bool cfg_tooltipShowGoal: false
    property bool cfg_tooltipShowTimers: false
    property bool cfg_tooltipShowFocus: true
    property bool cfg_tooltipShowTopApp: false
    property int cfg_tooltipTopAppsCount: 3
    // Widget: the header
    property bool cfg_showLockedHint: true
    property bool cfg_showEditButton: true
    property bool cfg_showConfigureButton: true
    // Widget: the colors of the graphs ("" = the default)
    property string cfg_colorScreenOn: ""
    property string cfg_colorScreenLocked: ""
    property string cfg_colorScreenOff: ""
    property string cfg_colorApps: ""
    property string cfg_colorAppMap: ""
    property string cfg_colorCategories: ""
    // Misc: dates, times and lengths of time
    property string cfg_timeFormat: "system"
    property string cfg_dateFormat: "system"
    property string cfg_durationFormat: "words"
    // Misc
    property string cfg_dashboardLayout: ""
    property string cfg_reportsLayout: ""

    property bool cfg_showTotalInCompactDefault: true
    property string cfg_panelIconDefault: "preferences-system-time"
    property string cfg_panelInfoModeDefault: "single"
    property string cfg_panelItemsDefault: ""
    property bool cfg_panelShowIconDefault: true
    property bool cfg_panelFocusRingDefault: true
    property bool cfg_panelFocusTimeDefault: true
    property bool cfg_trayFocusMinutesDefault: false
    property string cfg_panelDurationFormatDefault: "short"
    property string cfg_panelSeparatorDefault: "\u2022"
    property int cfg_panelItemSpacingDefault: 6
    property int cfg_panelMultiLinesDefault: 0
    property int cfg_panelScrollSecondsDefault: 4
    property bool cfg_panelMultiAnimateDefault: true
    property bool cfg_panelUseSystemFontDefault: true
    property string cfg_panelFontFamilyDefault: ""
    property int cfg_panelFontSizeDefault: 0
    property bool cfg_panelFontBoldDefault: false
    property bool cfg_panelFontItalicDefault: false
    property string cfg_panelTextColorDefault: ""
    property bool cfg_panelHighlightOverDefault: true
    property bool cfg_panelShadowEnabledDefault: false
    property string cfg_panelShadowColorDefault: ""
    property double cfg_panelShadowIntensityDefault: 0.8
    property int cfg_panelShadowRadiusDefault: 3
    property int cfg_panelShadowOffsetXDefault: 0
    property int cfg_panelShadowOffsetYDefault: 0
    property string cfg_defaultTabDefault: "dashboard"
    property int cfg_topAppsCountDefault: 5
    property int cfg_popupWidthDefault: 30
    property int cfg_popupHeightDefault: 35
    property bool cfg_tooltipEnabledDefault: true
    property bool cfg_tooltipShowScreenDefault: false
    property bool cfg_tooltipShowGoalDefault: false
    property bool cfg_tooltipShowTimersDefault: false
    property bool cfg_tooltipShowFocusDefault: true
    property bool cfg_tooltipShowTopAppDefault: false
    property int cfg_tooltipTopAppsCountDefault: 3
    property bool cfg_showLockedHintDefault: true
    property bool cfg_showEditButtonDefault: true
    property bool cfg_showConfigureButtonDefault: true
    property string cfg_colorScreenOnDefault: ""
    property string cfg_colorScreenLockedDefault: ""
    property string cfg_colorScreenOffDefault: ""
    property string cfg_colorAppsDefault: ""
    property string cfg_colorAppMapDefault: ""
    property string cfg_colorCategoriesDefault: ""
    property string cfg_timeFormatDefault: "system"
    property string cfg_dateFormatDefault: "system"
    property string cfg_durationFormatDefault: "words"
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

        RestartNotice {
            Layout.fillWidth: true
            settingsPage: root
            configuration: Plasmoid.configuration
        }

        // In the tray the icon can be chosen, but the tray decides how it looks (its
        // size, and no label beside it). On the desktop there is no icon at all.
        Kirigami.InlineMessage {
            visible: tabBar.currentIndex === 0 && root.inSystemTray
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("This widget is in the System Tray. You can choose its icon and set the Focus timer's ring here, but the tray decides how the icon looks (its size, and no text beside it), so the Information, Items and Font settings are read-only. They apply when the widget is placed directly on a panel.")
        }

        Kirigami.InlineMessage {
            visible: tabBar.currentIndex === 0 && root.inVerticalPanel
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("This widget is in a vertical panel, which is too narrow for text, so only its icon is shown (and, while it runs, the Focus timer). You can choose the icon and set the Focus timer here; the Information, Items and Font settings are read-only. They apply when the widget is placed on a horizontal panel.")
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
            infoEditable: !root.inSystemTray && !root.onDesktop && !root.inVerticalPanel
            inTray: root.inSystemTray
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
