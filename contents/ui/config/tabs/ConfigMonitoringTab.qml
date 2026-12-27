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
import "../../components/widgets"
import "../controls"
import "../../js/looks.js" as Looks
import "../../js/usage.js" as Usage

// General > Monitoring: what is recorded, and the applications that are left out.
ConfigGrid {
    id: tab

    // The General page, which owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Monitoring")
    }

    FormRow {
        label: i18n("Screen time:")

        LabeledSwitch {
            text: checked ? i18n("Record the day's total and when the screen is on, locked or off") : i18n("Not recorded")
            checked: tab.configRoot.cfg_monitorScreenTime
            onToggled: tab.configRoot.cfg_monitorScreenTime = checked
        }
    }

    FormRow {
        label: i18n("Applications:")

        LabeledSwitch {
            text: checked ? i18n("Record the time of each application") : i18n("Not recorded")
            checked: tab.configRoot.cfg_monitorApps
            onToggled: tab.configRoot.cfg_monitorApps = checked
        }
    }

    FormRow {
        label: i18n("Categories:")
        labelOnTop: true

        LabeledSwitch {
            enabled: tab.configRoot.cfg_monitorApps
            text: checked && tab.configRoot.cfg_monitorApps ? i18n("Work out the category of each application") : i18n("Not used")
            checked: tab.configRoot.cfg_monitorCategories
            onToggled: tab.configRoot.cfg_monitorCategories = checked
        }

        PlasmaComponents3.Label {
            visible: !tab.configRoot.cfg_monitorApps
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Categories are worked out from the time of the applications, so they need Applications to be turned on.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: tab.configRoot.anythingOff
        type: Kirigami.MessageType.Warning
        text: i18n("What is turned off is no longer recorded, and its sections are left out of the Dashboard, the Reports and the tooltip. Timers need Applications, and the screen goal and the calendar need Screen time. What was recorded before is kept, and shows again when you turn it back on.")
    }

    SectionHeader {
        title: i18n("Excluded applications")
    }

    FormRow {
        label: i18n("Not monitored:")
        labelOnTop: true

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("The time spent in these applications is not recorded at all: it counts neither for the application nor for the day's total. Time recorded before is kept.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }

        PlasmaComponents3.Label {
            visible: tab.configRoot.excluded.length === 0
            text: i18n("No application is left out.")
        }

        Repeater {
            model: tab.configRoot.excluded

            delegate: RowLayout {
                id: excludedRow

                required property var modelData

                spacing: Kirigami.Units.smallSpacing
                Layout.fillWidth: true

                Kirigami.Icon {
                    source: excludedPicker.iconFor(excludedRow.modelData.key)
                    fallback: "application-x-executable"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                }

                PlasmaComponents3.Label {
                    text: excludedRow.modelData.name
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                PlasmaComponents3.Label {
                    visible: excludedRow.modelData.name !== excludedRow.modelData.key
                    text: excludedRow.modelData.key
                    opacity: 0.6
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "list-remove"
                    onClicked: tab.configRoot.cfg_excludedApps = Looks.removeExcluded(tab.configRoot.cfg_excludedApps, excludedRow.modelData.key)
                    PlasmaComponents3.ToolTip.text: i18n("Include this application again")
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                }
            }
        }

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Button {
                icon.name: excludedPicker.visible ? "dialog-close" : "list-add"
                text: excludedPicker.visible ? i18n("Close the list") : i18n("Exclude an application…")
                onClicked: {
                    excludedPicker.visible = !excludedPicker.visible;
                    if (excludedPicker.visible) {
                        excludedPicker.open();
                    }
                }
            }

            PlasmaComponents3.Button {
                visible: tab.configRoot.excluded.length > 0
                icon.name: "edit-clear-all"
                text: i18n("Include all again")
                onClicked: tab.configRoot.cfg_excludedApps = ""
            }
        }

        AppPicker {
            id: excludedPicker

            visible: false
            recent: tab.configRoot.knownApps
            selectedKey: ""
            Layout.fillWidth: true
            onPicked: app => {
                tab.configRoot.cfg_excludedApps = Looks.addExcluded(tab.configRoot.cfg_excludedApps, app);
                excludedPicker.visible = false;
            }
        }
    }

    FormRow {
        label: i18n("Always left out:")
        labelOnTop: true

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("These are windows of the desktop itself and not applications you use: the Plasma shell, the launcher (KRunner), the lock screen and the logout screen. They are never counted, and this list cannot be changed.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }

        Flow {
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true

            Repeater {
                model: Usage.IGNORED_APPS

                delegate: Rectangle {
                    id: ignoredChip

                    required property string modelData

                    implicitWidth: chipLabel.implicitWidth + Kirigami.Units.largeSpacing * 2
                    implicitHeight: chipLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)

                    PlasmaComponents3.Label {
                        id: chipLabel
                        anchors.centerIn: parent
                        text: ignoredChip.modelData
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                    }
                }
            }
        }
    }
}
