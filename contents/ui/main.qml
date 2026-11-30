import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "js"
import "components"
import "js/formatters.js" as Fmt
import "js/usage.js" as Usage

PlasmoidItem {
    id: root

    Plasmoid.icon: "preferences-system-time"

    toolTipMainText: i18n("Screen time today")
    toolTipSubText: Fmt.formatDuration(usageStore.todaySecs, i18nc("Abbreviation for hours, e.g. 2h 5m", "h"), i18nc("Abbreviation for minutes, e.g. 2h 5m", "m"), i18nc("Abbreviation for seconds, e.g. 45s", "s"))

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
