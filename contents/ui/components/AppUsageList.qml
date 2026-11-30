import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "../js/usage.js" as Usage

// Scrollable list of apps with usage bars for a period ("today", "week",
// "month" or "year", see Usage.PERIODS).
// `listHeader` (optional) scrolls with the list, so a view can put a summary
// or a chart above it.
Item {
    id: list

    property var store: null
    property string period: "today"
    property Component listHeader: null

    // Width available to the header and the rows: the list minus the room kept
    // for the scrollbar (which overlays the right edge of the ListView). A
    // header should use this, not the width of the list.
    readonly property real contentWidth: width - scrollGap.current

    // True once the user has scrolled the list away from the top. While false,
    // the list stays at the top whatever the header or model do, because
    // ListView does not move contentY when the header grows or shrinks, and a
    // header that gains height after it was created ends up scrolled out of view.
    property bool scrolledByUser: false

    ListModel {
        id: appModel
    }

    function refresh() {
        if (!store) {
            return;
        }
        syncModel(Usage.appsForPeriod(store.records, store.months, store.todayKey, period));
    }

    // Updates the ListModel in place when the app order is unchanged, so the
    // list keeps its scroll position; rebuilds it (restoring the scroll
    // position) when apps appear, disappear or change order.
    function syncModel(apps) {
        var same = apps.length === appModel.count;
        if (same) {
            for (var i = 0; i < apps.length; i++) {
                if (appModel.get(i).appKey !== apps[i].key) {
                    same = false;
                    break;
                }
            }
        }
        if (same) {
            for (var j = 0; j < apps.length; j++) {
                appModel.setProperty(j, "secs", apps[j].secs);
                appModel.setProperty(j, "fraction", apps[j].fraction);
            }
            return;
        }
        // Distance scrolled from the very top. contentY itself starts at minus
        // the header height, so restoring a raw contentY would hide the header.
        var scrolled = listView.contentY - listView.originY;
        appModel.clear();
        for (var n = 0; n < apps.length; n++) {
            appModel.append({
                appKey: apps[n].key,
                appName: apps[n].name,
                secs: apps[n].secs,
                fraction: apps[n].fraction
            });
        }
        if (list.scrolledByUser && scrolled > 1) {
            listView.contentY = listView.originY + scrolled;
        } else {
            listView.positionViewAtBeginning();
        }
    }

    Connections {
        target: listView.headerItem
        function onHeightChanged() {
            if (!list.scrolledByUser) {
                listView.positionViewAtBeginning();
            }
        }
    }

    Connections {
        target: list.store
        function onRevisionChanged() {
            if (list.visible) {
                list.refresh();
            }
        }
    }

    onPeriodChanged: refresh()
    onVisibleChanged: {
        if (visible) {
            refresh();
        }
    }
    Component.onCompleted: refresh()

    ScrollGap {
        id: scrollGap
        flickable: listView
    }

    // A plain ListView with the native ScrollBar instead of a styled
    // ScrollView. The bar overlays the right edge of the ListView, so the header
    // and the rows are narrowed by the bar's width while the list scrolls (see
    // ScrollGap and contentWidth) and never end up underneath it.
    ListView {
        id: listView
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: appModel
        header: list.listHeader
        onMovementStarted: list.scrolledByUser = true
        onAtYBeginningChanged: {
            if (atYBeginning) {
                list.scrolledByUser = false;
            }
        }
        delegate: AppUsageDelegate {
            width: list.contentWidth
        }

        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }
    }

    // Empty state, centred below the header (if any). An overlay rather than a
    // ListView footer: a header plus a footer inside a ListView makes Qt warn
    // about re-entrant component creation.
    PlasmaExtras.PlaceholderMessage {
        readonly property real headerHeight: listView.headerItem ? listView.headerItem.height : 0

        visible: appModel.count === 0
        width: list.contentWidth - Kirigami.Units.gridUnit * 4
        x: (list.contentWidth - width) / 2
        y: headerHeight + Math.max(0, (parent.height - headerHeight - implicitHeight) / 2)
        iconName: "preferences-system-time"
        text: i18n("No usage recorded yet")
        explanation: i18n("Time spent in applications will appear here.")
    }
}
