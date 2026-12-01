import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "js/usage.js" as Usage
import "components"

// "Today" tab: today's most used categories, then the apps, biggest first.
Item {
    id: view

    property var store: null

    // Usage.report() for today; only its category groups are used here.
    property var groups: []

    function refresh() {
        if (!store) {
            return;
        }
        groups = Usage.report(store.records, store.months, store.todayKey, "today", store.categories).groups;
    }

    Connections {
        target: view.store
        function onRevisionChanged() {
            if (view.visible) {
                view.refresh();
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            refresh();
        }
    }
    Component.onCompleted: refresh()

    AppUsageList {
        anchors.fill: parent
        store: view.store
        period: "today"

        listHeader: Component {
            ColumnLayout {
                width: view.width
                spacing: Kirigami.Units.largeSpacing

                CategoryCards {
                    groups: view.groups
                    Layout.fillWidth: true
                }

                PlasmaComponents3.Label {
                    text: i18n("Most used applications")
                    font.bold: true
                    bottomPadding: Kirigami.Units.smallSpacing
                }
            }
        }
    }
}
