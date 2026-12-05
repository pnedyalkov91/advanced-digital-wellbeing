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
import QtQuick.Controls
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "../../components/core"
import "../../js/looks.js" as Looks
import "../../js/usage.js" as Usage

// The colors of single applications, as one compact list: the applications the
// widget has seen, each with its icon, its name and a swatch. A click on a row opens
// a color dialog; an application without a color of its own is "Automatic" (it gets
// the next color of the palette in the order of use). The ones that have a color are
// listed first, and a search box narrows the list down.
//
// Nothing is written here: `value` is the saved text (see Looks.appColorMap) and the
// owner answers changed(text).
ColumnLayout {
    id: editor

    // [{ key, name }] the applications seen so far
    property var apps: []
    // What is saved: JSON { appKey: "#rrggbb" }, or empty
    property string value: ""
    // The color the dialog starts from for an application without one
    property color startColor: Kirigami.Theme.highlightColor

    signal changed(string value)

    readonly property var chosen: Looks.appColorMap(value)
    readonly property int chosenCount: Object.keys(chosen).length

    // Icons come from the installed applications (an application that was only seen in
    // the history, and is no longer installed, gets a generic one)
    readonly property var icons: {
        var map = {};
        for (var i = 0; i < catalog.apps.length; i++) {
            map[catalog.apps[i].key] = catalog.apps[i].icon;
        }
        return map;
    }

    // Every application seen, and every one that has a color; the colored first
    readonly property var rows: {
        var seen = {};
        var list = [];
        for (var i = 0; i < apps.length; i++) {
            if (apps[i] && apps[i].key && !seen[apps[i].key]) {
                seen[apps[i].key] = true;
                list.push({
                    key: apps[i].key,
                    name: apps[i].name || apps[i].key
                });
            }
        }
        for (var key in chosen) {
            if (!seen[key]) {
                seen[key] = true;
                list.push({
                    key: key,
                    name: key
                });
            }
        }
        var shown = Usage.filterApps(list, search.text);
        return shown.sort(function (a, b) {
            var ca = chosen[a.key] !== undefined ? 0 : 1;
            var cb = chosen[b.key] !== undefined ? 0 : 1;
            return ca !== cb ? ca - cb : a.name.localeCompare(b.name);
        });
    }

    function setColor(key, color) {
        editor.changed(Looks.setAppColorFor(editor.value, key, color));
    }

    function choose(key, name) {
        dialog.appKey = key;
        dialog.title = i18n("Color of %1", name);
        dialog.selectedColor = chosen[key] !== undefined ? chosen[key] : editor.startColor;
        dialog.open();
    }

    spacing: Kirigami.Units.smallSpacing

    InstalledApps {
        id: catalog
    }

    Component.onCompleted: catalog.load()

    // One dialog for all rows
    ColorDialog {
        id: dialog

        property string appKey: ""

        onAccepted: editor.setColor(appKey, selectedColor.toString())
    }

    RowLayout {
        spacing: Kirigami.Units.smallSpacing
        Layout.fillWidth: true

        PlasmaComponents3.TextField {
            id: search
            placeholderText: i18n("Search applications…")
            clearButtonShown: true
            Layout.fillWidth: true
        }

        PlasmaComponents3.Button {
            visible: editor.chosenCount > 0
            icon.name: "edit-undo"
            text: i18n("Reset all")
            onClicked: editor.changed("")
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Kirigami.Units.gridUnit * 12
        radius: Kirigami.Units.smallSpacing
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)

        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: 1
            clip: true
            model: editor.rows
            boundsBehavior: Flickable.StopAtBounds

            QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                id: scrollBar
            }

            delegate: PlasmaComponents3.ItemDelegate {
                id: row

                required property var modelData

                readonly property string own: editor.chosen[modelData.key] !== undefined ? editor.chosen[modelData.key] : ""

                width: list.width - (scrollBar.visible ? scrollBar.width : 0)
                topPadding: Kirigami.Units.smallSpacing / 2
                bottomPadding: Kirigami.Units.smallSpacing / 2
                onClicked: editor.choose(modelData.key, modelData.name)

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: editor.icons[row.modelData.key] !== undefined ? editor.icons[row.modelData.key] : "application-x-executable"
                        fallback: "application-x-executable"
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: Kirigami.Units.iconSizes.smallMedium
                    }

                    PlasmaComponents3.Label {
                        text: row.modelData.name
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    PlasmaComponents3.Label {
                        visible: row.own === ""
                        text: i18n("Automatic")
                        opacity: 0.6
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                    }

                    // The color of the application, or an empty frame for "Automatic"
                    Rectangle {
                        implicitWidth: Kirigami.Units.gridUnit * 1.5
                        implicitHeight: Kirigami.Units.gridUnit * 1.1
                        radius: 4
                        color: row.own !== "" ? row.own : "transparent"
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, row.own !== "" ? 0.3 : 0.25)
                    }

                    PlasmaComponents3.ToolButton {
                        // Keeps its place so the swatches stay in one column
                        opacity: row.own !== "" ? 1 : 0
                        enabled: row.own !== ""
                        icon.name: "edit-undo"
                        onClicked: editor.setColor(row.modelData.key, "")
                        PlasmaComponents3.ToolTip.text: i18n("Back to automatic")
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }
            }

            PlasmaComponents3.Label {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.largeSpacing * 2
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                opacity: 0.7
                visible: editor.rows.length === 0
                text: search.text !== "" ? i18n("No application matches “%1”.", search.text) : i18n("No application has been recorded yet. It is listed here once it has been used.")
            }
        }
    }
}
