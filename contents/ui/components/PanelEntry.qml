import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One thing the panel shows: an optional icon and its text, drawn with the panel font.
// `info` is { icon, text, over } (see PanelContent).
RowLayout {
    id: root

    property var info: ({ icon: "", text: "", over: false })
    property var cfg: null
    // The size of the text in pixels; the icon follows it
    property real fontPx: 12
    // Shrink the text to the width (a vertical panel)
    property bool fit: false

    // The icon cannot be higher than the room for it (a row of several lines)
    property real maxIconPx: 4096

    readonly property int iconPx: Math.max(8, Math.min(Math.round(maxIconPx), Math.max(12, Math.round(fontPx * 1.3))))
    // The same for every entry, with an icon or without, so they line up
    readonly property real cellHeight: Math.max(iconPx, Math.ceil(fontPx * 1.25))

    spacing: Math.max(2, Math.round(fontPx * 0.3))

    Kirigami.Icon {
        visible: !!root.info.icon
        source: root.info.icon || ""
        fallback: "application-x-executable"
        Layout.preferredWidth: root.iconPx
        Layout.preferredHeight: root.iconPx
        Layout.alignment: Qt.AlignVCenter
    }

    PanelText {
        text: root.info.text || ""
        cfg: root.cfg
        pixelSize: root.fontPx
        over: root.info.over === true
        fit: root.fit
        horizontalAlignment: root.fit ? Text.AlignHCenter : Text.AlignLeft
        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: root.fit
        Layout.minimumWidth: root.fit ? 0 : implicitWidth
    }
}
