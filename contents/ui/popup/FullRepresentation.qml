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
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

PlasmaExtras.Representation {
    id: full

    // Injected from main.qml
    property var store: null
    property var tracker: null
    // The Focus timer (a FocusEngine)
    property var focusEngine: null
    property var focusSounds: null
    property var focusCalendar: null
    // In the system tray the edit button is in the tray's header (main.qml)
    property bool inTray: false

    // Tabs, in display order. The StackLayout below keeps the same order.
    readonly property int tabDashboard: 0
    readonly property int tabReports: 1
    // The Focus tab only exists while the Focus timer is on (Focus settings)
    readonly property int tabFocus: 2
    readonly property bool focusOn: focusEngine !== null && focusEngine.moduleEnabled
    // The popup's settings (Appearance page); the store hands out the configuration
    readonly property var cfg: store ? store.config : null
    // Opens on the tab chosen in the settings; later it follows the user
    property int activeTab: cfg && cfg.defaultTab === "reports" ? tabReports : tabDashboard
    // A day picked in the calendar before the Reports page was built; shown once it is
    property string pendingDay: ""
    // The sections of the shown tab can be edited while this is on (moved, removed,
    // added, graphs drawn as lines or as bars); it ends when another tab is opened
    property bool editMode: false
    onActiveTabChanged: editMode = false
    // The Focus timer was turned off while its tab was shown
    onFocusOnChanged: {
        if (!focusOn && activeTab === tabFocus) {
            activeTab = tabDashboard;
        }
    }

    Layout.minimumWidth: Kirigami.Units.gridUnit * 26
    Layout.minimumHeight: Kirigami.Units.gridUnit * 30
    Layout.preferredWidth: Kirigami.Units.gridUnit * (cfg && cfg.popupWidth > 0 ? cfg.popupWidth : 30)
    Layout.preferredHeight: Kirigami.Units.gridUnit * (cfg && cfg.popupHeight > 0 ? cfg.popupHeight : 35)

    collapseMarginsHint: true

    // No background of its own: on the desktop Plasma draws the frame (and its edit
    // mode button hides it), in a panel or the tray the popup does.
    background: null

    // ── Header: the tabs, then the pause hint and the edit button ──
    header: PlasmaExtras.PlasmoidHeading {
        // Lets the tab bar touch the header's bottom border
        bottomPadding: -bottomInset

        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.TabBar {
                id: tabBar
                Layout.fillWidth: true
                Layout.fillHeight: true

                currentIndex: full.activeTab
                // The user picks a tab. Not while the bar is being built: it may report
                // its first tab before the saved one is applied.
                property bool ready: false
                Component.onCompleted: ready = true
                onCurrentIndexChanged: {
                    if (ready && currentIndex >= 0) {
                        full.activeTab = currentIndex;
                    }
                }

                // One button for each tab. A Repeater, so the Focus tab can be left out
                // while the Focus timer is off (a button cannot be taken out of a bar).
                Repeater {
                    model: full.focusOn ? [i18n("Dashboard"), i18n("Reports"), i18n("Focus")] : [i18n("Dashboard"), i18n("Reports")]

                    PlasmaComponents3.TabButton {
                        required property string modelData
                        text: modelData
                    }
                }
            }

            // Counting is paused while the screen is locked
            Kirigami.Icon {
                visible: full.tracker !== null && full.tracker.locked && (!full.cfg || full.cfg.showLockedHint)
                source: "system-lock-screen"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                Layout.alignment: Qt.AlignVCenter

                HoverHandler {
                    id: lockedHover
                }

                PlasmaComponents3.ToolTip.text: i18n("Paused while the screen is locked")
                PlasmaComponents3.ToolTip.visible: lockedHover.hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }

            // Opens the settings of the widget. Not in the tray: its popup has the
            // settings button of its own in the header.
            PlasmaComponents3.ToolButton {
                id: configureButton

                // Plasma's own "Configure…" action; it is off while the widgets are locked
                readonly property var configureAction: Plasmoid.internalAction("configure")

                visible: !full.inTray && (!full.cfg || full.cfg.showConfigureButton !== false) && !!configureAction
                enabled: !!configureAction && configureAction.enabled
                icon.name: "configure"
                onClicked: configureAction.trigger()
                PlasmaComponents3.ToolTip.text: i18n("Configure…")
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }

            // Turns the shown tab into edit mode: move, remove and add its sections
            PlasmaComponents3.ToolButton {
                visible: !full.inTray && (!full.cfg || full.cfg.showEditButton || full.editMode) && (full.editMode || full.activeTab !== full.tabFocus)
                icon.name: "edit-entry"
                checkable: true
                checked: full.editMode
                onToggled: full.editMode = checked
                PlasmaComponents3.ToolTip.text: full.editMode ? i18n("Finish editing") : full.activeTab === full.tabDashboard ? i18n("Edit the Dashboard") : i18n("Edit the Reports")
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }

    // ── Tab pages ─────────────────────────────────────────────────
    // Each page is built by a Loader the first time its tab is shown and
    // stays alive afterwards, so the popup opens with only the first page.
    contentItem: Item {
        implicitWidth: tabContent.implicitWidth
        implicitHeight: tabContent.implicitHeight

        StackLayout {
            id: tabContent
            anchors {
                fill: parent
                topMargin: Kirigami.Units.largeSpacing
                leftMargin: 16
                rightMargin: 16
                bottomMargin: 8
            }
            currentIndex: full.activeTab

            // Dashboard
            Item {
                id: dashboardTab

                Loader {
                    id: dashboardLoader
                    anchors.fill: parent
                    asynchronous: true
                    active: dashboardTab.StackLayout.isCurrentItem || item !== null
                    sourceComponent: DashboardView {
                        store: full.store
                        focusEngine: full.focusEngine
                        onShowFocus: full.activeTab = full.tabFocus
                        editMode: full.editMode && full.activeTab === full.tabDashboard
                        onEditDone: full.editMode = false
                        onShowReports: {
                            // The full list of today is the first period of Reports
                            if (reportsLoader.item) {
                                reportsLoader.item.showDay(full.store.todayKey);
                            }
                            full.activeTab = full.tabReports;
                        }
                        onShowDay: key => {
                            if (reportsLoader.item) {
                                reportsLoader.item.showDay(key);
                            } else {
                                full.pendingDay = key;
                            }
                            full.activeTab = full.tabReports;
                        }
                    }
                }
            }

            // Reports
            Item {
                id: reportsTab

                Loader {
                    id: reportsLoader
                    anchors.fill: parent
                    asynchronous: true
                    active: reportsTab.StackLayout.isCurrentItem || item !== null
                    sourceComponent: ReportsView {
                        store: full.store
                        focusEngine: full.focusEngine
                        editMode: full.editMode && full.activeTab === full.tabReports
                        onEditDone: full.editMode = false
                        onShowCalendar: {
                            // The calendar is a section of the Dashboard
                            full.activeTab = full.tabDashboard;
                            Qt.callLater(() => {
                                if (dashboardLoader.item) {
                                    dashboardLoader.item.revealCalendar();
                                }
                            });
                        }
                    }
                    onLoaded: {
                        if (full.pendingDay !== "") {
                            item.showDay(full.pendingDay);
                            full.pendingDay = "";
                        }
                    }
                }
            }

            // Focus
            Item {
                id: focusTab

                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: full.focusOn && (focusTab.StackLayout.isCurrentItem || item !== null)
                    sourceComponent: FocusView {
                        engine: full.focusEngine
                        music: full.focusSounds
                        calendar: full.focusCalendar
                        onSettingsRequested: {
                            var action = Plasmoid.internalAction("configure");
                            if (action) {
                                action.trigger();
                            }
                        }
                    }
                }
            }
        }
    }
}
