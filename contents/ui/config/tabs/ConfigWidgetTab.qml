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
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "../controls"
import "../editors"
import "../../js/looks.js" as Looks
import "../../js/usage.js" as Usage

// Appearance > Widget: the popup.
ConfigGrid {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Content")
    }

    FormRow {
        label: i18n("Default tab:")

        PlasmaComponents3.ComboBox {
            readonly property var tabs: [
                {
                    key: "dashboard",
                    text: i18n("Dashboard")
                },
                {
                    key: "reports",
                    text: i18n("Reports")
                }
            ]
            model: tabs
            textRole: "text"
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 12
            currentIndex: Math.max(0, tabs.findIndex(t => t.key === tab.configRoot.cfg_defaultTab))
            onActivated: index => tab.configRoot.cfg_defaultTab = tabs[index].key
        }
    }

    FormRow {
        label: i18n("Applications first shown:")

        PlasmaComponents3.SpinBox {
            from: 1
            to: 10
            value: tab.configRoot.cfg_topAppsCount
            onValueModified: tab.configRoot.cfg_topAppsCount = value
        }
    }

    SectionHeader {
        title: i18n("Size")
    }

    FormRow {
        label: i18n("Width:")

        PlasmaComponents3.SpinBox {
            from: 26
            to: 60
            value: tab.configRoot.cfg_popupWidth
            onValueModified: tab.configRoot.cfg_popupWidth = value
        }
    }

    FormRow {
        label: i18n("Height:")
        labelOnTop: true

        PlasmaComponents3.SpinBox {
            from: 30
            to: 60
            value: tab.configRoot.cfg_popupHeight
            onValueModified: tab.configRoot.cfg_popupHeight = value
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("The size is in grid units (about the height of a line of text). The popup is never larger than the screen allows.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    SectionHeader {
        title: i18n("Popup header")
    }

    FormRow {
        label: i18n("Locked screen:")

        LabeledSwitch {
            text: checked ? i18n("Show a lock icon while counting is paused") : i18n("Hidden")
            checked: tab.configRoot.cfg_showLockedHint
            onToggled: tab.configRoot.cfg_showLockedHint = checked
        }
    }

    FormRow {
        label: i18n("Edit button:")

        LabeledSwitch {
            text: checked ? i18n("Shown") : i18n("Hidden")
            checked: tab.configRoot.cfg_showEditButton
            onToggled: tab.configRoot.cfg_showEditButton = checked
        }
    }

    FormRow {
        label: i18n("Configure button:")
        labelOnTop: true

        LabeledSwitch {
            text: checked ? i18n("Shown") : i18n("Hidden")
            checked: tab.configRoot.cfg_showConfigureButton
            onToggled: tab.configRoot.cfg_showConfigureButton = checked
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("Opens these settings from the popup. In the System Tray the tray's own settings button is used instead.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    // ── Colors of the graphs ─────────────────────────────────────
    // Names as in CategoryNames (the same texts, so they are translated the same)
    readonly property var categoryNames: ({
            internet: i18nc("App category", "Internet"),
            multimedia: i18nc("App category", "Multimedia"),
            development: i18nc("App category", "Development"),
            games: i18nc("App category", "Games"),
            graphics: i18nc("App category", "Graphics"),
            office: i18nc("App category", "Office"),
            system: i18nc("App category", "System"),
            utilities: i18nc("App category", "Utilities"),
            education: i18nc("App category", "Education"),
            science: i18nc("App category", "Science"),
            other: i18nc("App category", "Other")
        })
    // Applications seen so far (the widget writes them for this dialog)
    readonly property var knownApps: {
        try {
            var list = JSON.parse(Plasmoid.configuration.knownApps);
            return Array.isArray(list) ? list : [];
        } catch (e) {
            return [];
        }
    }
    readonly property var categoryIds: Object.keys(Usage.CATEGORY_COLORS)
    // The colors of the applications, as chosen ("" = the default of that place)
    readonly property var appChosen: Looks.appColorList(configRoot.cfg_colorApps)
    readonly property var categoryChosen: Looks.categoryOverrides(configRoot.cfg_colorCategories)
    readonly property bool anyColorChosen: configRoot.cfg_colorScreenOn !== "" || configRoot.cfg_colorScreenLocked !== "" || configRoot.cfg_colorScreenOff !== "" || configRoot.cfg_colorApps !== "" || configRoot.cfg_colorAppMap !== "" || configRoot.cfg_colorCategories !== ""

    SectionHeader {
        title: i18n("Colors: screen time")
    }

    FormRow {
        label: i18n("Screen time, screen on:")

        ColorField {
            title: i18n("Screen time color")
            value: tab.configRoot.cfg_colorScreenOn
            fallback: Looks.SCREEN_COLORS.on
            onPicked: color => tab.configRoot.cfg_colorScreenOn = Looks.validColor(color)
            onCleared: tab.configRoot.cfg_colorScreenOn = ""
        }
    }

    FormRow {
        label: i18n("Screen locked:")

        ColorField {
            title: i18n("Locked screen color")
            value: tab.configRoot.cfg_colorScreenLocked
            fallback: Looks.SCREEN_COLORS.locked
            onPicked: color => tab.configRoot.cfg_colorScreenLocked = Looks.validColor(color)
            onCleared: tab.configRoot.cfg_colorScreenLocked = ""
        }
    }

    FormRow {
        label: i18n("Screen off:")

        ColorField {
            title: i18n("Screen off color")
            value: tab.configRoot.cfg_colorScreenOff
            fallback: Looks.SCREEN_COLORS.off
            onPicked: color => tab.configRoot.cfg_colorScreenOff = Looks.validColor(color)
            onCleared: tab.configRoot.cfg_colorScreenOff = ""
        }
    }

    SectionHeader {
        title: i18n("Colors: applications")
    }

    // Each application can have a color of its own. The others get the colors of
    // this row, the most used first
    FormRow {
        label: i18n("Other applications:")
        labelOnTop: true

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: Looks.APP_COLOR_COUNT

                delegate: ColorSwatch {
                    id: orderSwatch

                    required property int index

                    title: i18n("Application color")
                    description: orderSwatch.index === 0 ? i18n("Most used application") : i18n("Application no. %1", orderSwatch.index + 1)
                    value: tab.appChosen[orderSwatch.index]
                    fallback: Looks.DEFAULT_APP_COLORS[orderSwatch.index]
                    onPicked: color => tab.configRoot.cfg_colorApps = Looks.setAppColor(tab.configRoot.cfg_colorApps, orderSwatch.index, color)
                }
            }

            PlasmaComponents3.ToolButton {
                visible: tab.configRoot.cfg_colorApps !== ""
                icon.name: "edit-undo"
                onClicked: tab.configRoot.cfg_colorApps = ""
                PlasmaComponents3.ToolTip.text: i18n("Back to the default colors")
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("An application without a color of its own gets one of these, the most used first.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    FormRow {
        label: i18n("Each application:")
        labelOnTop: true

        AppColorsEditor {
            apps: tab.knownApps
            value: tab.configRoot.cfg_colorAppMap
            startColor: Looks.DEFAULT_APP_COLORS[0]
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            onChanged: text => tab.configRoot.cfg_colorAppMap = text
        }
    }

    SectionHeader {
        title: i18n("Colors: categories")
    }

    Repeater {
        model: tab.categoryIds

        delegate: FormRow {
            id: categoryRow

            required property string modelData

            label: tab.categoryNames[categoryRow.modelData] !== undefined ? tab.categoryNames[categoryRow.modelData] : categoryRow.modelData

            ColorField {
                title: i18n("Category color")
                value: tab.categoryChosen[categoryRow.modelData] !== undefined ? tab.categoryChosen[categoryRow.modelData] : ""
                fallback: Usage.CATEGORY_COLORS[categoryRow.modelData]
                onPicked: color => tab.configRoot.cfg_colorCategories = Looks.setCategoryColor(tab.configRoot.cfg_colorCategories, categoryRow.modelData, color)
                onCleared: tab.configRoot.cfg_colorCategories = Looks.setCategoryColor(tab.configRoot.cfg_colorCategories, categoryRow.modelData, "")
            }
        }
    }

    FormRow {
        label: ""

        PlasmaComponents3.Button {
            text: i18n("Reset all colors to the default")
            icon.name: "edit-undo"
            enabled: tab.anyColorChosen
            onClicked: {
                tab.configRoot.cfg_colorScreenOn = "";
                tab.configRoot.cfg_colorScreenLocked = "";
                tab.configRoot.cfg_colorScreenOff = "";
                tab.configRoot.cfg_colorApps = "";
                tab.configRoot.cfg_colorAppMap = "";
                tab.configRoot.cfg_colorCategories = "";
            }
        }
    }
}
