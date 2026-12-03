import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3

// "Load more" under a list that shows its first rows: each click adds a page of rows,
// and once all are shown the same button says "Show less" and goes back to the first
// page. It is not visible when everything fits on the first page.
//
//   total:    how many rows there are
//   shown:    how many are shown now (set by the list from loadMore() / showLess())
//   pageSize: how many rows the first page and each "Load more" has
PlasmaComponents3.ToolButton {
    id: button

    property int total: 0
    property int shown: 0
    property int pageSize: 5

    readonly property bool hasMore: shown < total

    signal loadMore
    signal showLess

    visible: total > pageSize
    icon.name: hasMore ? "arrow-down" : "arrow-up"
    text: hasMore ? i18n("Load more") : i18n("Show less")
    Layout.alignment: Qt.AlignHCenter

    onClicked: hasMore ? loadMore() : showLess()
}
