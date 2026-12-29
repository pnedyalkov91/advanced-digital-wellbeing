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
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.iconthemes as KIconThemes
import "../../panel"
import "../controls"
import "../editors"

// Appearance > Panel: the widget as it looks in the panel. In the system tray the tab
// is called "System Tray" and only the icon can be set; on the desktop none of it
// applies. Each section is turned off by its own flag, so the page can tell which.
//
//   Icon         the icon, and whether it stays beside the information
//   Information  one line or several lines that rotate, and how they are written
//   Items        what is shown and in which order (the Reports of the day, the goal,
//                the timers, the most used applications and categories)
//   Font         font, size, color and shadow of the text, with a preview
ConfigGrid {
    id: tab

    // The icon can be chosen (a panel or the tray)
    property bool iconEditable: true
    // The information beside the icon can be set (a horizontal panel only)
    property bool infoEditable: true
    // The widget is in the system tray
    property bool inTray: false

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    readonly property bool infoOn: configRoot.cfg_showTotalInCompact
    readonly property bool multiline: configRoot.cfg_panelInfoMode === "multiline"
    readonly property bool manualFont: !configRoot.cfg_panelUseSystemFont

    // The size of the preview's text, as the panel works it out
    readonly property real previewPx: manualFont && configRoot.cfg_panelFontSize > 0 ? Math.round(configRoot.cfg_panelFontSize * 4 / 3) : Math.max(11, Kirigami.Theme.defaultFont.pixelSize)

    KIconThemes.IconDialog {
        id: iconDialog
        onIconNameChanged: iconName => {
            if (iconName !== "") {
                tab.configRoot.cfg_panelIcon = iconName;
            }
        }
    }

    // The values of the font settings that have not been applied yet, named like the
    // entries of the widget's configuration so the panel's own text can draw the preview
    QtObject {
        id: previewCfg

        readonly property bool panelUseSystemFont: tab.configRoot.cfg_panelUseSystemFont
        readonly property string panelFontFamily: tab.configRoot.cfg_panelFontFamily
        readonly property bool panelFontBold: tab.configRoot.cfg_panelFontBold
        readonly property bool panelFontItalic: tab.configRoot.cfg_panelFontItalic
        readonly property string panelTextColor: tab.configRoot.cfg_panelTextColor
        readonly property bool panelHighlightOver: tab.configRoot.cfg_panelHighlightOver
        readonly property bool panelShadowEnabled: tab.configRoot.cfg_panelShadowEnabled
        readonly property string panelShadowColor: tab.configRoot.cfg_panelShadowColor
        readonly property real panelShadowIntensity: tab.configRoot.cfg_panelShadowIntensity
        readonly property int panelShadowRadius: tab.configRoot.cfg_panelShadowRadius
        readonly property int panelShadowOffsetX: tab.configRoot.cfg_panelShadowOffsetX
        readonly property int panelShadowOffsetY: tab.configRoot.cfg_panelShadowOffsetY
    }

    FontDialog {
        id: fontDialog

        title: i18n("Choose a Panel Font")
        onAccepted: {
            tab.configRoot.cfg_panelFontFamily = selectedFont.family;
            if (selectedFont.pointSize > 0) {
                tab.configRoot.cfg_panelFontSize = Math.round(selectedFont.pointSize);
            }
            tab.configRoot.cfg_panelFontBold = selectedFont.bold;
            tab.configRoot.cfg_panelFontItalic = selectedFont.italic;
        }
    }

    function chooseFont() {
        var font = Qt.font({
            family: configRoot.cfg_panelFontFamily || Kirigami.Theme.defaultFont.family,
            pointSize: configRoot.cfg_panelFontSize > 0 ? configRoot.cfg_panelFontSize : 10,
            bold: configRoot.cfg_panelFontBold,
            italic: configRoot.cfg_panelFontItalic
        });
        fontDialog.selectedFont = font;
        fontDialog.currentFont = font;
        fontDialog.open();
    }

    // ---- Icon -------------------------------------------------------------------

    SectionHeader {
        title: i18n("Icon")
    }

    FormRow {
        enabled: tab.iconEditable
        label: i18n("Icon:")

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Button {
                implicitWidth: Kirigami.Units.iconSizes.large + Kirigami.Units.largeSpacing * 2
                implicitHeight: implicitWidth
                icon.name: tab.configRoot.cfg_panelIcon
                icon.width: Kirigami.Units.iconSizes.large
                icon.height: Kirigami.Units.iconSizes.large
                display: QQC2.AbstractButton.IconOnly
                onClicked: iconDialog.open()
                PlasmaComponents3.ToolTip.text: i18n("Choose an icon")
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }

            PlasmaComponents3.Button {
                text: i18n("Default")
                icon.name: "edit-undo"
                enabled: tab.configRoot.cfg_panelIcon !== tab.configRoot.cfg_panelIconDefault
                onClicked: tab.configRoot.cfg_panelIcon = tab.configRoot.cfg_panelIconDefault
            }
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn
        label: i18n("Show the icon:")

        LabeledSwitch {
            text: checked ? i18n("Shown beside the information") : i18n("Hidden, only the information")
            checked: tab.configRoot.cfg_panelShowIcon
            onToggled: tab.configRoot.cfg_panelShowIcon = checked
        }
    }

    // ---- While the Focus timer runs ---------------------------------------------

    SectionHeader {
        title: i18n("While the Focus timer runs")
        enabled: tab.iconEditable
    }

    FormRow {
        enabled: tab.iconEditable
        label: i18n("Ring:")

        LabeledSwitch {
            objectName: "focusRingSwitch"
            text: checked ? i18n("Around the icon") : i18n("Hidden")
            checked: tab.configRoot.cfg_panelFocusRing
            onToggled: tab.configRoot.cfg_panelFocusRing = checked
        }
    }

    FormRow {
        enabled: tab.iconEditable
        visible: !tab.inTray
        label: i18n("Live time:")

        LabeledSwitch {
            objectName: "focusTimeSwitch"
            text: checked ? i18n("Shown by the icon") : i18n("Hidden")
            checked: tab.configRoot.cfg_panelFocusTime
            onToggled: tab.configRoot.cfg_panelFocusTime = checked
        }
    }

    FormRow {
        enabled: tab.iconEditable
        visible: tab.inTray
        label: i18n("Minutes:")

        LabeledSwitch {
            objectName: "trayMinutesSwitch"
            text: checked ? i18n("Shown in place of the icon") : i18n("Not shown, the icon stays")
            checked: tab.configRoot.cfg_trayFocusMinutes
            onToggled: tab.configRoot.cfg_trayFocusMinutes = checked
        }
    }

    // ---- Information ----------------------------------------------------------------

    SectionHeader {
        title: i18n("Information")
        enabled: tab.infoEditable
    }

    FormRow {
        enabled: tab.infoEditable
        label: i18n("Information:")
        labelOnTop: true

        LabeledSwitch {
            text: checked ? i18n("Shown next to the icon") : i18n("Hidden, only the icon")
            checked: tab.configRoot.cfg_showTotalInCompact
            onToggled: tab.configRoot.cfg_showTotalInCompact = checked
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("In the System Tray, in a vertical panel and on the desktop only the icon is shown.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn
        label: i18n("Layout:")
        labelOnTop: true

        PlasmaComponents3.ComboBox {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            model: [i18n("One line"), i18n("Multiple lines")]
            currentIndex: tab.multiline ? 1 : 0
            onActivated: index => tab.configRoot.cfg_panelInfoMode = index === 1 ? "multiline" : "single"
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: tab.multiline ? i18n("Rows under each other that take turns: as many are shown at a time as fit in the panel, then the next ones fade in.") : i18n("All the items next to each other, one line.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn
        label: i18n("Time format:")

        PlasmaComponents3.ComboBox {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            model: [i18n("Short (2h 5m)"), i18n("Long (2 hours 5 minutes)")]
            currentIndex: tab.configRoot.cfg_panelDurationFormat === "long" ? 1 : 0
            onActivated: index => tab.configRoot.cfg_panelDurationFormat = index === 1 ? "long" : "short"
        }
    }

    // One line: how the items are told apart
    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && !tab.multiline
        label: i18n("Separator:")

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.ComboBox {
                id: separatorCombo

                // The last entry is for a text of one's own
                property bool custom: false
                readonly property var presets: ["•", "|", "–", "/", ""]

                Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                model: [i18n("Bullet  •"), i18n("Pipe  |"), i18n("Dash  –"), i18n("Slash  /"), i18n("None"), i18n("Custom…")]
                Component.onCompleted: {
                    var found = presets.indexOf(tab.configRoot.cfg_panelSeparator);
                    custom = found < 0;
                    currentIndex = found < 0 ? presets.length : found;
                }
                onActivated: index => {
                    custom = index === presets.length;
                    if (!custom) {
                        tab.configRoot.cfg_panelSeparator = presets[index];
                    }
                }
            }

            PlasmaComponents3.TextField {
                visible: separatorCombo.custom
                Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                placeholderText: i18n("e.g. ›")
                text: tab.configRoot.cfg_panelSeparator
                onTextEdited: tab.configRoot.cfg_panelSeparator = text
            }
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && !tab.multiline
        label: i18n("Space around it:")

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.SpinBox {
                from: 0
                to: 32
                value: tab.configRoot.cfg_panelItemSpacing
                onValueModified: tab.configRoot.cfg_panelItemSpacing = value
            }

            PlasmaComponents3.Label {
                text: i18n("px")
                opacity: 0.75
            }
        }
    }

    // Several lines: how many, and how often they change
    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.multiline
        label: i18n("Rows at a time:")
        labelOnTop: true

        PlasmaComponents3.SpinBox {
            from: 0
            to: 8
            value: tab.configRoot.cfg_panelMultiLines
            textFromValue: function (value) {
                return value === 0 ? i18n("Automatic") : String(value);
            }
            onValueModified: tab.configRoot.cfg_panelMultiLines = value
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Automatic fits as many rows as the panel's height allows. Items that do not fit take turns.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.multiline
        label: i18n("Change rows every:")

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.SpinBox {
                from: 1
                to: 60
                value: tab.configRoot.cfg_panelScrollSeconds
                onValueModified: tab.configRoot.cfg_panelScrollSeconds = value
            }

            PlasmaComponents3.Label {
                text: i18n("seconds")
                opacity: 0.75
            }
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.multiline
        label: i18n("Transition:")

        LabeledSwitch {
            text: checked ? i18n("Fade between the rows") : i18n("Change at once")
            checked: tab.configRoot.cfg_panelMultiAnimate
            onToggled: tab.configRoot.cfg_panelMultiAnimate = checked
        }
    }

    // ---- Items --------------------------------------------------------------------

    SectionHeader {
        title: i18n("Items")
        enabled: tab.infoEditable
        visible: tab.infoOn
    }

    PlasmaComponents3.Label {
        visible: tab.infoOn
        enabled: tab.infoEditable
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Choose what the panel shows and drag the items by their handle to put them in order. A goal or timer that is not set is left out.")
        opacity: 0.75
    }

    PanelItemsEditor {
        visible: tab.infoOn
        enabled: tab.infoEditable
        value: tab.configRoot.cfg_panelItems
        onEdited: text => tab.configRoot.cfg_panelItems = text
        Layout.fillWidth: true
    }

    // ---- Font -----------------------------------------------------------------------

    SectionHeader {
        title: i18n("Font")
        enabled: tab.infoEditable
        visible: tab.infoOn
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn
        label: i18n("Font:")
        labelOnTop: true

        LabeledSwitch {
            text: checked ? i18n("Manual") : i18n("Automatic (the system font)")
            checked: tab.manualFont
            onToggled: {
                tab.configRoot.cfg_panelUseSystemFont = !checked;
                if (checked) {
                    if (tab.configRoot.cfg_panelFontFamily.length === 0) {
                        tab.configRoot.cfg_panelFontFamily = Kirigami.Theme.defaultFont.family;
                    }
                    if (tab.configRoot.cfg_panelFontSize <= 0) {
                        tab.configRoot.cfg_panelFontSize = 10;
                    }
                }
            }
        }

        RowLayout {
            visible: tab.manualFont
            spacing: Kirigami.Units.largeSpacing

            PlasmaComponents3.Button {
                text: i18n("Choose Font…")
                icon.name: "preferences-desktop-font"
                onClicked: tab.chooseFont()
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: i18nc("@info %1 size in points, %2 font family", "%1 pt %2", tab.configRoot.cfg_panelFontSize, tab.configRoot.cfg_panelFontFamily)
                font.family: tab.configRoot.cfg_panelFontFamily
                font.bold: tab.configRoot.cfg_panelFontBold
                font.italic: tab.configRoot.cfg_panelFontItalic
            }
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.manualFont
        label: i18n("Size:")

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.SpinBox {
                from: 6
                to: 72
                value: tab.configRoot.cfg_panelFontSize
                onValueModified: tab.configRoot.cfg_panelFontSize = value
            }

            PlasmaComponents3.Label {
                text: i18n("pt")
                opacity: 0.75
            }
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.manualFont
        label: i18n("Style:")

        RowLayout {
            spacing: Kirigami.Units.largeSpacing

            PlasmaComponents3.CheckBox {
                text: i18n("Bold")
                checked: tab.configRoot.cfg_panelFontBold
                onToggled: tab.configRoot.cfg_panelFontBold = checked
            }

            PlasmaComponents3.CheckBox {
                text: i18n("Italic")
                checked: tab.configRoot.cfg_panelFontItalic
                onToggled: tab.configRoot.cfg_panelFontItalic = checked
            }
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn
        label: i18n("Text color:")

        ColorField {
            title: i18n("Text Color")
            value: tab.configRoot.cfg_panelTextColor
            fallback: Kirigami.Theme.textColor
            onPicked: color => tab.configRoot.cfg_panelTextColor = color
            onCleared: tab.configRoot.cfg_panelTextColor = ""
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn
        label: i18n("Limit reached:")

        LabeledSwitch {
            text: checked ? i18n("Shown in the warning color") : i18n("Drawn like the rest")
            checked: tab.configRoot.cfg_panelHighlightOver
            onToggled: tab.configRoot.cfg_panelHighlightOver = checked
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn
        label: i18n("Shadow:")

        LabeledSwitch {
            text: checked ? i18n("Enabled") : i18n("Disabled")
            checked: tab.configRoot.cfg_panelShadowEnabled
            onToggled: tab.configRoot.cfg_panelShadowEnabled = checked
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.configRoot.cfg_panelShadowEnabled
        label: i18n("Shadow color:")

        ColorField {
            title: i18n("Shadow Color")
            value: tab.configRoot.cfg_panelShadowColor
            fallback: Kirigami.Theme.backgroundColor
            onPicked: color => tab.configRoot.cfg_panelShadowColor = color
            onCleared: tab.configRoot.cfg_panelShadowColor = ""
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.configRoot.cfg_panelShadowEnabled
        label: i18n("Shadow intensity:")

        RowLayout {
            spacing: Kirigami.Units.largeSpacing

            PlasmaComponents3.Slider {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                from: 0.1
                to: 1
                stepSize: 0.05
                value: tab.configRoot.cfg_panelShadowIntensity
                onMoved: tab.configRoot.cfg_panelShadowIntensity = value
            }

            PlasmaComponents3.Label {
                text: Math.round(tab.configRoot.cfg_panelShadowIntensity * 100) + "%"
                opacity: 0.75
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
            }
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.configRoot.cfg_panelShadowEnabled
        label: i18n("Shadow radius:")

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.SpinBox {
                from: 0
                to: 12
                value: tab.configRoot.cfg_panelShadowRadius
                onValueModified: tab.configRoot.cfg_panelShadowRadius = value
            }

            PlasmaComponents3.Label {
                text: i18n("px")
                opacity: 0.75
            }
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn && tab.configRoot.cfg_panelShadowEnabled
        label: i18n("Shadow offset:")
        labelOnTop: true

        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    text: i18nc("Horizontal offset", "Horizontal:")
                }

                PlasmaComponents3.SpinBox {
                    from: -8
                    to: 8
                    value: tab.configRoot.cfg_panelShadowOffsetX
                    onValueModified: tab.configRoot.cfg_panelShadowOffsetX = value
                }
            }

            RowLayout {
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    text: i18nc("Vertical offset", "Vertical:")
                }

                PlasmaComponents3.SpinBox {
                    from: -8
                    to: 8
                    value: tab.configRoot.cfg_panelShadowOffsetY
                    onValueModified: tab.configRoot.cfg_panelShadowOffsetY = value
                }
            }
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("With no offset the shadow is an outline around the letters, which keeps text readable over a busy panel.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    FormRow {
        enabled: tab.infoEditable
        visible: tab.infoOn
        label: i18n("Preview:")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: previewRow.implicitHeight + Kirigami.Units.largeSpacing * 2
            radius: 4
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.2)
            clip: true

            RowLayout {
                id: previewRow

                anchors.centerIn: parent
                spacing: Kirigami.Units.largeSpacing

                PanelEntry {
                    info: ({
                            icon: "",
                            text: i18n("Screen time") + " 2h 5m",
                            over: false
                        })
                    cfg: previewCfg
                    fontPx: tab.previewPx
                }

                PanelEntry {
                    info: ({
                            icon: "flag",
                            text: i18n("Goal") + " 2h / 2h",
                            over: true
                        })
                    cfg: previewCfg
                    fontPx: tab.previewPx
                }
            }
        }
    }
}
