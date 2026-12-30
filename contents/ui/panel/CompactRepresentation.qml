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
import org.kde.kirigami as Kirigami
import "../js/panel.js" as Panel

// The widget in a panel: its icon and, beside it, what the user chose to show
// (Appearance > Panel). `entries` is what PanelContent made of the items:
//
//   one line     the entries side by side, with a separator
//   several      `lines` entries at a time, the others take their turn every few
//   lines        seconds. Without a number of lines it is as many as fit in the
//                height of the panel
//
// A vertical panel is too narrow for text: there only the icon is shown.
//
// The font, color and shadow of the text are the "Font" settings (PanelText).
// (In the system tray main.qml uses CompactRepresentationInTray instead.)
MouseArea {
    id: compact

    // [ { icon, text, over } ], see PanelContent
    property var entries: []
    // Plasmoid.configuration
    property var cfg: null
    property bool vertical: false
    property string iconName: "preferences-system-time"

    // The FocusEngine: a ring around the icon and the time beside it while a timer runs
    property var focusEngine: null
    readonly property bool timing: !!focusEngine && focusEngine.moduleEnabled && !focusEngine.idle
    readonly property bool ringOn: !cfg || cfg.panelFocusRing !== false

    signal toggled

    // ---- what to show -------------------------------------------------------
    readonly property bool infoOn: cfg ? cfg.showTotalInCompact !== false : true
    readonly property bool hasText: infoOn && !vertical && entries.length > 0
    // The live time of the timer, whatever else is shown; not twice when the person has
    // the Focus timer among the items
    readonly property bool focusInItems: hasText && !!cfg && Panel.enabledItems(cfg.panelItems || "").some(item => item.id === "focus")
    readonly property bool liveShown: timing && (!cfg || cfg.panelFocusTime !== false) && !focusInItems
    readonly property string liveText: liveShown ? focusEngine.clockText : ""
    // As wide as the widest time of that length, so the panel does not move every second
    readonly property string liveSizeText: liveText.replace(/[0-9]/g, "0")
    // Something is written beside the icon
    readonly property bool wide: !vertical && (hasText || liveShown)
    // Without text the icon is always there, or the widget would be empty
    readonly property bool iconShown: !hasText || !cfg || cfg.panelShowIcon !== false
    readonly property bool multiline: hasText && !!cfg && cfg.panelInfoMode === "multiline"
    readonly property string separator: cfg && cfg.panelSeparator !== undefined ? cfg.panelSeparator : "•"
    readonly property int itemSpacing: cfg && cfg.panelItemSpacing !== undefined ? cfg.panelItemSpacing : 6

    // ---- sizes --------------------------------------------------------------
    readonly property real defaultPx: Kirigami.Theme.defaultFont.pixelSize > 0 ? Kirigami.Theme.defaultFont.pixelSize : 13
    readonly property bool manualFont: !!cfg && cfg.panelUseSystemFont === false && cfg.panelFontSize > 0
    // The size of the text: the user's, or the system's
    readonly property real basePx: manualFont ? Math.round(cfg.panelFontSize * 4 / 3) : defaultPx

    // Rows shown at a time (several lines): the user's number, or as many as fit
    readonly property int maxLines: 8
    readonly property int configuredLines: cfg && cfg.panelMultiLines !== undefined ? cfg.panelMultiLines : 0
    readonly property int lines: {
        if (!multiline) {
            return 1;
        }
        var fit = height > 0 ? Math.floor(height / (basePx * 1.3)) : 1;
        var wanted = configuredLines > 0 ? configuredLines : fit;
        return Math.max(1, Math.min(maxLines, Math.min(wanted, entries.length)));
    }
    // Height of a row: a horizontal panel shares its height between the rows
    readonly property real rowHeight: {
        if (!multiline) {
            return Math.ceil(basePx * 1.4);
        }
        if (height <= 0) {
            return Math.ceil(basePx * 1.4);
        }
        return height / lines;
    }
    // The text of several lines is made smaller where the rows are too low for it
    readonly property real fontPx: multiline ? Math.max(8, Math.min(basePx, Math.floor(rowHeight * (manualFont ? 0.9 : 0.8)))) : basePx

    // ---- how the panel lays the widget out ------------------------------------
    readonly property real iconSide: vertical ? (width > 0 ? width : Kirigami.Units.iconSizes.smallMedium) : (height > 0 ? height : Kirigami.Units.iconSizes.smallMedium)

    hoverEnabled: true
    onClicked: toggled()

    Layout.minimumWidth: vertical ? Kirigami.Units.iconSizes.small : (wide ? hRow.implicitWidth : Kirigami.Units.iconSizes.small)
    Layout.minimumHeight: vertical ? vCol.implicitHeight : Kirigami.Units.iconSizes.small
    Layout.preferredWidth: vertical ? Kirigami.Units.iconSizes.smallMedium : (wide ? hRow.implicitWidth : iconSide)
    Layout.preferredHeight: vertical ? vCol.implicitHeight : -1

    // Measures the live time (never shown)
    PanelText {
        id: liveSize
        visible: false
        text: compact.liveSizeText
        cfg: compact.cfg
        pixelSize: compact.basePx
    }

    // ---- horizontal panel: the icon, then the text -----------------------------
    RowLayout {
        id: hRow

        visible: !compact.vertical
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        FocusHalo {
            objectName: "panelHalo"
            visible: compact.iconShown
            engine: compact.focusEngine
            iconName: compact.iconName
            ringOn: compact.ringOn
            hovered: compact.containsMouse
            Layout.fillHeight: true
            Layout.preferredWidth: compact.iconSide
        }

        // The time left, or in a Flowmodoro session the time so far
        PanelText {
            objectName: "liveTime"
            visible: compact.liveShown
            text: compact.liveText
            cfg: compact.cfg
            pixelSize: compact.basePx
            textOpacity: compact.focusEngine && compact.focusEngine.paused ? 0.55 : 1
            horizontalAlignment: Text.AlignHCenter
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: liveSize.implicitWidth
            Layout.minimumWidth: liveSize.implicitWidth
        }

        // One line
        Repeater {
            model: compact.hasText && !compact.multiline ? compact.entries : []

            delegate: RowLayout {
                id: cell

                required property var modelData
                required property int index

                spacing: compact.itemSpacing
                Layout.alignment: Qt.AlignVCenter

                PanelText {
                    visible: cell.index > 0 && compact.separator.trim() !== ""
                    text: compact.separator.trim()
                    cfg: compact.cfg
                    pixelSize: compact.fontPx
                    textOpacity: 0.6
                    Layout.alignment: Qt.AlignVCenter
                }

                PanelEntry {
                    info: cell.modelData
                    cfg: compact.cfg
                    fontPx: compact.fontPx
                    maxIconPx: compact.height
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: cellHeight
                }
            }
        }

        // Several lines
        PanelRotator {
            visible: compact.multiline
            entries: compact.entries
            cfg: compact.cfg
            lines: compact.lines
            rowHeight: compact.rowHeight
            fontPx: compact.fontPx
            seconds: compact.cfg && compact.cfg.panelScrollSeconds > 0 ? compact.cfg.panelScrollSeconds : 4
            animate: !compact.cfg || compact.cfg.panelMultiAnimate !== false
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: textWidth
            Layout.preferredHeight: lines * rowHeight
        }
    }

    // ---- vertical panel: only the icon ----------------------------------------
    ColumnLayout {
        id: vCol

        visible: compact.vertical
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0

        FocusHalo {
            engine: compact.focusEngine
            iconName: compact.iconName
            ringOn: compact.ringOn
            hovered: compact.containsMouse
            Layout.preferredWidth: compact.iconSide
            Layout.preferredHeight: compact.iconSide
            Layout.alignment: Qt.AlignHCenter
        }

        PanelText {
            visible: compact.liveShown
            text: compact.liveText
            cfg: compact.cfg
            pixelSize: compact.basePx
            fit: true
            textOpacity: compact.focusEngine && compact.focusEngine.paused ? 0.55 : 1
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
        }
    }
}
