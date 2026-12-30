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
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "components/core"
import "components/format"
import "look"
import "panel"
import "popup"
import "js/looks.js" as Looks
import "js/tray.js" as Tray
import "js/usage.js" as Usage

PlasmoidItem {
    id: root
    DurationFormat {
        id: fmtDuration
    }

    readonly property string panelIcon: Plasmoid.configuration.panelIcon !== "" ? Plasmoid.configuration.panelIcon : "preferences-system-time"

    Plasmoid.icon: panelIcon
    // Always shown in the system tray (its "Automatic" setting hides passive items);
    // the tray's own settings can still hide it.
    Plasmoid.status: PlasmaCore.Types.ActiveStatus

    // Where the widget is placed (see js/tray.js): "tray", "panel" or "desktop".
    // In the tray its compact view is one icon in the tray's row of icons, so it never
    // shows the total beside it, and the edit button of the popup moves into the tray's
    // header. On the desktop there is no icon and no tooltip: the popup is shown as it is.
    readonly property string placement: Tray.placement(Plasmoid.containment, Plasmoid.formFactor)
    readonly property bool inSystemTray: placement === "tray"
    readonly property bool onDesktop: placement === "desktop"

    // What is monitored (General settings). The categories are worked out from the
    // times of the applications, so they need those to be monitored as well.
    readonly property bool monitorScreenTime: Plasmoid.configuration.monitorScreenTime
    readonly property bool monitorApps: Plasmoid.configuration.monitorApps
    readonly property bool monitorCategories: monitorApps && Plasmoid.configuration.monitorCategories

    // The background on the desktop is Plasma's own: in edit mode Plasma shows its
    // "Show Background" / "Hide Background" button for a widget that asks for a
    // configurable background, so the widget has no setting of its own for it. The
    // popup itself draws nothing (FullRepresentation), so it is transparent when the
    // background is hidden. Panels and the tray draw their own popup background.
    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground

    // The menu of a right click. In the tray the edit button is a button in the tray's
    // header (high priority), as the tray shows those there next to its own buttons;
    // on the desktop the actions are entries of the menu you get by right-clicking the
    // widget, along with Plasma's own "Configure…" and "Remove".
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            readonly property var full: root.fullRepresentationItem
            readonly property bool editing: !!full && full.editMode === true

            text: editing ? i18n("Finish editing") : (!!full && full.activeTab === full.tabReports ? i18n("Edit the Reports") : i18n("Edit the Dashboard"))
            icon.name: editing ? "dialog-ok-apply" : "edit-entry"
            priority: root.inSystemTray ? PlasmaCore.Action.HighPriority : PlasmaCore.Action.NormalPriority
            // The same rule as for the popup's own edit button; the Focus tab has nothing to edit
            visible: (root.inSystemTray || root.onDesktop) && !!full && (!full.cfg || full.cfg.showEditButton || editing) && (editing || full.activeTab !== full.tabFocus)
            onTriggered: {
                if (full) {
                    full.editMode = !full.editMode;
                }
            }
        },
        PlasmaCore.Action {
            readonly property var full: root.fullRepresentationItem

            text: i18n("Show the Dashboard")
            icon.name: "view-dashboard"
            visible: root.onDesktop && !!full && full.activeTab !== full.tabDashboard
            onTriggered: full.activeTab = full.tabDashboard
        },
        PlasmaCore.Action {
            readonly property var full: root.fullRepresentationItem

            text: i18n("Show the Reports")
            icon.name: "office-chart-bar"
            visible: root.onDesktop && !!full && full.activeTab !== full.tabReports
            onTriggered: full.activeTab = full.tabReports
        },
        PlasmaCore.Action {
            readonly property var full: root.fullRepresentationItem

            text: i18n("Show the Focus timer")
            icon.name: "appointment-soon"
            visible: root.onDesktop && focusTimer.moduleEnabled && !!full && full.activeTab !== full.tabFocus
            onTriggered: full.activeTab = full.tabFocus
        },
        // The Focus timer, from the menu of a right click
        PlasmaCore.Action {
            text: focusTimer.running ? i18n("Pause the focus timer") : focusTimer.paused ? i18n("Resume the focus timer") : focusTimer.breakWaiting ? i18n("Start the break") : i18n("Start a focus session")
            icon.name: focusTimer.running ? "media-playback-pause" : "media-playback-start"
            visible: focusTimer.moduleEnabled
            onTriggered: focusTimer.toggle()
        },
        PlasmaCore.Action {
            text: i18np("Take a %1-minute break", "Take a %1-minute break", focusTimer.flowBreakMinutes)
            icon.name: "media-skip-forward"
            visible: focusTimer.moduleEnabled && focusTimer.canFinishFlow
            onTriggered: focusTimer.finishFlow()
        },
        PlasmaCore.Action {
            text: i18n("Stop the focus session")
            icon.name: "media-playback-stop"
            visible: focusTimer.moduleEnabled && focusTimer.phase === "focus"
            onTriggered: focusTimer.stop()
        },
        PlasmaCore.Action {
            text: i18n("Skip the break")
            icon.name: "media-skip-forward"
            visible: focusTimer.moduleEnabled && focusTimer.canSkipBreak
            onTriggered: focusTimer.skipBreak()
        }
    ]

    // How many timers the tooltip lists at most (the applications are set in Appearance > Tooltip)
    readonly property int tooltipMaxTimers: 5

    CategoryNames {
        id: categoryNames
    }

    ScheduleFormat {
        id: scheduleFormat
    }

    // The goal or a timer as a row of the tooltip: how far it is, or, with a schedule,
    // until when it runs or when it starts. `over` turns it red.
    function tooltipLimitRow(icon, name, used, limitSecs, schedule, now) {
        var row = {
            icon: icon,
            label: name,
            value: "",
            over: false
        };
        if (schedule) {
            var span = Usage.scheduleStatus(schedule, now, 0);
            row.value = span.active ? i18n("until %1 (%2 left)", scheduleFormat.endText(schedule), fmtDuration.text(span.remaining)) : scheduleFormat.nextText(schedule, now);
        } else {
            row.value = i18n("%1 of %2", fmtDuration.text(used), fmtDuration.text(limitSecs));
            row.over = used >= limitSecs;
        }
        return row;
    }

    // What the tooltip over the icon shows: what is turned on in the settings (Appearance >
    // Tooltip), in three groups that the tooltip tells apart by a line: the screen
    // (time, on/locked/off, goal), the most used applications and the timers.
    // [ { title, rows: [ { icon, label, value, over } ] } ]; empty when nothing is on.
    function tooltipGroups() {
        var cfg = Plasmoid.configuration;
        var store = usageStore;
        var now = new Date();
        var groups = [];

        var screenRows = [];
        if (cfg.tooltipShowScreen && monitorScreenTime) {
            var screen = Usage.screenForPeriod(store.records, store.months, store.todayKey, "today");
            if (screen.tracked > 0) {
                screenRows.push({
                    icon: "video-display",
                    label: i18n("Screen on"),
                    value: fmtDuration.text(screen.on),
                    over: false
                });
                screenRows.push({
                    icon: "system-lock-screen",
                    label: i18n("Screen locked"),
                    value: fmtDuration.text(screen.locked),
                    over: false
                });
                screenRows.push({
                    icon: "system-suspend",
                    label: i18n("Screen off"),
                    value: fmtDuration.text(screen.off),
                    over: false
                });
            }
        }
        if (cfg.tooltipShowGoal && monitorScreenTime && store.goalSecs > 0) {
            var goalUsed = Usage.goalUsed(store.records, store.todayKey, store.goalBaseSecs, store.goalBaseDay, null);
            screenRows.push(tooltipLimitRow("flag", i18n("Screen goal"), goalUsed, store.goalSecs, store.goalSchedule, now));
        }
        if (screenRows.length > 0) {
            groups.push({
                title: i18n("Screen"),
                rows: screenRows
            });
        }

        if (cfg.tooltipShowTopApp && monitorApps) {
            var apps = Usage.appsForPeriod(store.records, store.months, store.todayKey, "today");
            var count = Math.min(apps.length, Math.max(1, Math.min(5, cfg.tooltipTopAppsCount)));
            var appRows = [];
            for (var a = 0; a < count; a++) {
                appRows.push({
                    icon: store.appIcons.iconFor(apps[a].key),
                    label: apps[a].name || apps[a].key,
                    value: fmtDuration.text(apps[a].secs),
                    over: false
                });
            }
            if (count > 0) {
                groups.push({
                    title: count === 1 ? i18n("Most used application") : i18n("Most used applications"),
                    rows: appRows
                });
            }
        }

        if (cfg.tooltipShowTimers && monitorApps && store.timers.length > 0) {
            var day = Usage.has(store.records, store.todayKey) ? store.records[store.todayKey] : null;
            var shown = Math.min(store.timers.length, tooltipMaxTimers);
            var timerRows = [];
            for (var t = 0; t < shown; t++) {
                var timer = store.timers[t];
                var isCategory = timer.kind === "category";
                timerRows.push(tooltipLimitRow(isCategory ? (Usage.CATEGORY_ICONS[timer.target] || "applications-other") : store.appIcons.iconFor(timer.target), isCategory ? categoryNames.label(timer.target) : timer.name, Usage.timerUsed(day, store.categories, timer, store.todayKey), timer.limitSecs, timer.schedule, now));
            }
            if (store.timers.length > shown) {
                timerRows.push({
                    icon: "view-more-horizontal-symbolic",
                    label: i18np("… and %1 more timer", "… and %1 more timers", store.timers.length - shown),
                    value: "",
                    over: false
                });
            }
            groups.push({
                title: i18n("Timers"),
                rows: timerRows
            });
        }

        // The Focus timer: the phase and the time left while one runs (to the minute, so
        // the rows are not built again every second; the live time is the ring's, above
        // them), and how much was focused today
        if (cfg.tooltipShowFocus && focusTimer.moduleEnabled && (!focusTimer.idle || focusTimer.todayCount > 0)) {
            var focusRows = [];
            if (!focusTimer.idle) {
                focusRows.push({
                    icon: focusTimer.phaseIcon,
                    label: focusTimer.paused ? i18n("%1 (paused)", focusTimer.phaseTitle) : focusTimer.phaseTitle,
                    value: focusTimer.flowSession ? i18n("%1 so far", fmtDuration.text(Math.floor(focusTimer.displayMs / 60000) * 60)) : i18n("%1 left", fmtDuration.text(Math.ceil(focusTimer.remainingMs / 60000) * 60)),
                    over: false,
                    // The tooltip item shows this one as the ring with a live time
                    live: true
                });
            }
            if (focusTimer.todayCount > 0) {
                focusRows.push({
                    icon: "dialog-ok-apply",
                    label: i18np("Focus today (%1 session finished)", "Focus today (%1 sessions finished)", focusTimer.todayCompleted),
                    value: fmtDuration.text(focusTimer.todaySecs),
                    over: false
                });
            }
            if (focusRows.length > 0) {
                groups.push({
                    title: i18n("Focus"),
                    rows: focusRows
                });
            }
        }
        return groups;
    }

    // As text, so the tooltip is only built again when what it says changes. The
    // revision makes it follow the usage.
    readonly property string tooltipJson: usageStore.revision >= 0 && Plasmoid.configuration.tooltipEnabled ? JSON.stringify(tooltipGroups()) : "[]"
    readonly property bool tooltipHasContent: tooltipJson !== "[]"

    // Plasma's text tooltip stops after 8 lines, so the tooltip is an item of its own.
    // The text is what a place without room for an item (or a screen reader) gets.
    toolTipMainText: tooltipHasContent ? i18n("Screen time") : ""
    toolTipSubText: {
        if (!tooltipHasContent) {
            return "";
        }
        return JSON.parse(tooltipJson).map(function (group) {
            return group.rows.map(function (row) {
                return row.value !== "" ? row.label + ": " + row.value : row.label;
            }).join("\n");
        }).join("\n\n");
    }

    toolTipItem: Loader {
        id: tooltipLoader

        Layout.minimumWidth: item ? item.implicitWidth : 0
        Layout.maximumWidth: item ? item.implicitWidth : 0
        Layout.minimumHeight: item ? item.implicitHeight : 0
        Layout.maximumHeight: item ? item.implicitHeight : 0

        sourceComponent: TooltipContent {
            title: i18n("Screen time")
            titleIcon: root.panelIcon
            json: root.tooltipJson
            focusEngine: focusTimer
            focusShown: Plasmoid.configuration.tooltipShowFocus
        }
    }

    // With nothing to show there is no tooltip item either (it would be an empty frame)
    function updateToolTipItem() {
        root.toolTipItem = tooltipHasContent ? tooltipLoader : null;
    }
    onTooltipHasContentChanged: updateToolTipItem()
    Component.onCompleted: {
        // The colors, dates and times everything draws (Appearance > Widget, Misc)
        Look.config = Plasmoid.configuration;
        updateToolTipItem();
    }

    // Non-visual services. Dependencies are injected here rather than looked up
    // from inside the components.

    // The settings, kept for the next time the widget is added (see SettingsKeeper.qml)
    SettingsKeeper {
        id: keptSettings
        config: Plasmoid.configuration
    }

    UsageStore {
        id: usageStore
        config: Plasmoid.configuration
        settingsKeeper: keptSettings
        retentionMonths: Plasmoid.configuration.retentionMonths
        timerWarnMinutes: Plasmoid.configuration.timerWarnMinutes
    }

    // While the timer editor has its file chooser open the popup must stay open,
    // or the chooser would close with it. The setting is put back afterwards.
    property bool _hideBeforePin: true
    Connections {
        target: usageStore
        function onPopupPinnedChanged() {
            if (usageStore.popupPinned) {
                root._hideBeforePin = root.hideOnWindowDeactivate;
                root.hideOnWindowDeactivate = false;
            } else {
                root.hideOnWindowDeactivate = root._hideBeforePin;
            }
        }
    }

    CategoryResolver {
        store: usageStore
        active: root.monitorCategories
    }

    TimerEngine {
        store: usageStore
    }

    // The Pomodoro timer of the Focus tab (a clock that keeps its state in a database of its own)
    FocusEngine {
        id: focusTimer
        config: Plasmoid.configuration
        settingsKeeper: keptSettings
        tracker: usageTracker
        retentionMonths: Plasmoid.configuration.retentionMonths
        monitorApps: root.monitorApps
    }

    // The music of the Focus tab. It is here, not in the popup, so that it goes on when the
    // popup is closed. It plays nothing until it is asked to.
    FocusSounds {
        id: focusMusic
        engine: focusTimer
        config: Plasmoid.configuration
    }

    // The alarm sound at the end of a focus session or a break (the person's choice in the
    // Focus settings; a sound of the system, a file, or none)
    FocusAlarm {
        id: focusAlarm
        engine: focusTimer
        config: Plasmoid.configuration
    }

    // To-dos from calendar files, brought in when the person asks (off unless turned on)
    FocusCalendar {
        id: calendarImport
        engine: focusTimer
        config: Plasmoid.configuration
    }

    // Do Not Disturb while a focus session runs (off unless the person turns it on)
    FocusQuiet {
        id: focusQuiet
        engine: focusTimer
        config: Plasmoid.configuration
    }

    UsageTracker {
        id: usageTracker
        store: usageStore
        lockCheckSeconds: Plasmoid.configuration.lockCheckSeconds
        popupOpen: root.expanded
        countMode: Usage.normalizeCountMode(Plasmoid.configuration.countMode)
        monitorScreenTime: root.monitorScreenTime
        monitorApps: root.monitorApps
        excludedKeys: Looks.excludedKeys(Plasmoid.configuration.excludedApps)
    }

    // In the tray the compact view is a plain icon that the tray sizes and clicks;
    // in a panel it is the icon with the optional total beside it.
    compactRepresentation: root.inSystemTray ? trayCompactView : panelCompactView

    property Component trayCompactView: CompactRepresentationInTray {
        iconName: root.panelIcon
        cfg: Plasmoid.configuration
        focusEngine: focusTimer
    }

    // What the panel shows next to the icon (Appearance > Panel): the items the user
    // turned on, in their order
    PanelContent {
        id: panelContent
        store: usageStore
        config: Plasmoid.configuration
        monitorScreenTime: root.monitorScreenTime
        focusEngine: focusTimer
    }

    property Component panelCompactView: CompactRepresentation {
        entries: panelContent.entries
        cfg: Plasmoid.configuration
        iconName: root.panelIcon
        focusEngine: focusTimer
        vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
        onToggled: root.expanded = !root.expanded
    }

    fullRepresentation: FullRepresentation {
        store: usageStore
        tracker: usageTracker
        focusEngine: focusTimer
        focusSounds: focusMusic
        focusCalendar: calendarImport
        inTray: root.inSystemTray
    }

    Component.onDestruction: {
        usageTracker.commit();
        usageStore.flush();
        focusTimer.saveNow();
    }
}
