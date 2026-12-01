import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The page body of the settings: sections (SectionHeader) with rows (FormRow),
// each row a label on the left and its controls to the right of it, everything
// aligned to the left, like the Advanced Weather Widget's settings. In a narrow
// window the label goes above its controls.
//
// Give it the width of the page (width: page.availableWidth): the settings dialog
// gives a page's content its own preferred width, and the content would run past
// the edge of a window that is narrower than that.
ColumnLayout {
    id: grid

    // True in a narrow window: labels go above their controls
    readonly property bool narrow: width < Kirigami.Units.gridUnit * 30
    // The longest a label may be before it wraps
    readonly property real maxLabelWidth: Kirigami.Units.gridUnit * 14
    // Width of the label column: that of the longest label, up to maxLabelWidth
    readonly property real labelWidth: {
        var widest = 0
        for (var i = 0; i < children.length; i++) {
            var child = children[i]
            if (child.labelTextWidth !== undefined) {
                widest = Math.max(widest, child.labelTextWidth)
            }
        }
        return Math.min(Math.ceil(widest), maxLabelWidth)
    }

    Layout.fillWidth: true
    Layout.alignment: Qt.AlignTop
    spacing: Kirigami.Units.largeSpacing
}
