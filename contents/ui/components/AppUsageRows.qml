import QtQuick
import QtQuick.Layouts

// The rows of an application list (icon, name, time, bar), one under the other.
// Unlike AppUsageList it does not scroll by itself: it is a section of a page that
// scrolls as a whole.
//   apps: [{ key, name, secs, fraction }] as returned by Usage.appsForPeriod()
ColumnLayout {
    id: rows

    property var apps: []
    // The AppIconCatalog that knows the icons of the applications (null: use the ids)
    property var icons: null

    spacing: 0

    ListModel {
        id: appModel
    }

    // Updates the ListModel in place when the app order is unchanged, so the rows
    // are not rebuilt on every refresh; rebuilds it when apps appear, disappear or
    // change order.
    function syncModel() {
        var list = apps || []
        var same = list.length === appModel.count
        if (same) {
            for (var i = 0; i < list.length; i++) {
                if (appModel.get(i).appKey !== list[i].key) {
                    same = false
                    break
                }
            }
        }
        if (same) {
            for (var j = 0; j < list.length; j++) {
                appModel.setProperty(j, "secs", list[j].secs)
                appModel.setProperty(j, "fraction", list[j].fraction)
            }
            return
        }
        appModel.clear()
        for (var n = 0; n < list.length; n++) {
            appModel.append({
                appKey: list[n].key,
                appName: list[n].name,
                secs: list[n].secs,
                fraction: list[n].fraction
            })
        }
    }

    onAppsChanged: syncModel()
    Component.onCompleted: syncModel()

    Repeater {
        model: appModel

        delegate: AppUsageDelegate {
            icons: rows.icons
            Layout.fillWidth: true
        }
    }
}
