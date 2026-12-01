import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "js"
import "components"
import "js/usage.js" as Usage

PlasmoidItem {
    DurationFormat {
        id: fmtDuration
    }

    id: root

    readonly property string panelIcon: Plasmoid.configuration.panelIcon !== "" ? Plasmoid.configuration.panelIcon : "preferences-system-time"

    Plasmoid.icon: panelIcon

    // The tooltip over the panel icon: one line for each thing turned on in the
    // settings. With all of them off, or the tooltip off, it has no text.
    function tooltipLines() {
        var cfg = Plasmoid.configuration
        var lines = []
        if (cfg.tooltipShowTotal) {
            lines.push(i18n("Today: %1", fmtDuration.text(usageStore.todaySecs)))
        }
        if (cfg.tooltipShowGoal && usageStore.goalSecs > 0) {
            var used = Usage.goalUsed(usageStore.records, usageStore.todayKey, usageStore.goalBaseSecs, usageStore.goalBaseDay, usageStore.goalSchedule)
            lines.push(i18n("Screen goal: %1 of %2", fmtDuration.text(used), fmtDuration.text(usageStore.goalSecs)))
        }
        if (cfg.tooltipShowTopApp) {
            var apps = Usage.appsForPeriod(usageStore.records, usageStore.months, usageStore.todayKey, "today")
            if (apps.length > 0) {
                lines.push(i18n("Most used: %1 (%2)", apps[0].name || apps[0].key, fmtDuration.text(apps[0].secs)))
            }
        }
        return lines
    }

    // revision makes the lines follow the usage
    readonly property var tooltipText: usageStore.revision >= 0 && Plasmoid.configuration.tooltipEnabled ? tooltipLines() : []

    toolTipMainText: tooltipText.length > 0 ? i18n("Screen time") : ""
    toolTipSubText: tooltipText.join("\n")

    // Non-visual services. Dependencies are injected here rather than looked up
    // from inside the components.
    UsageStore {
        id: usageStore
        config: Plasmoid.configuration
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
    }

    TimerEngine {
        store: usageStore
    }

    UsageTracker {
        id: usageTracker
        store: usageStore
        lockCheckSeconds: Plasmoid.configuration.lockCheckSeconds
        popupOpen: root.expanded
        countMode: Usage.normalizeCountMode(Plasmoid.configuration.countMode)
    }

    compactRepresentation: CompactRepresentation {
        seconds: usageStore.todaySecs
        showTotal: Plasmoid.configuration.showTotalInCompact
        iconName: root.panelIcon
        vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
        onToggled: root.expanded = !root.expanded
    }

    fullRepresentation: FullRepresentation {
        store: usageStore
        tracker: usageTracker
    }

    Component.onDestruction: {
        usageTracker.commit();
        usageStore.flush();
    }
}
