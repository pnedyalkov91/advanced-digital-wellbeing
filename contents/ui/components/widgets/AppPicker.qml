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
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "../core"
import "../../js/usage.js" as Usage

// Picks the application a timer is for: every installed application (searchable),
// the ones only seen in the history, and a Browse button for a launcher or a
// program that is not listed. Built inline, because a dialog would fight with the
// popup; only the file chooser of Browse is a window of its own.
//
// Emits picked({ key, name }); the owner decides what to do with it.
ColumnLayout {
    id: picker

    // [{ key, name }] seen in the history, shown next to the installed ones
    property var recent: []
    // Key of the application now chosen
    property string selectedKey: ""

    // True while the file chooser is open, so the owner can keep the popup open
    readonly property bool browsing: fileDialog.visible
    // What the last Browse chose: { key, name, matched }, or null
    property var browsed: null

    // What Browse chose, in words: whether it is an installed application, and the
    // name its windows are recorded under. Empty when the choice came from the list.
    readonly property string browsedText: browsed === null || browsed.key !== selectedKey ? "" : browsed.matched ? i18n("Found the installed application %1.", browsed.name) : browsed.launcher === true ? i18n("Windows of this application are recorded as “%1”.", browsed.key) : i18n("Not an installed application: it is recognised by its window name “%1”.", browsed.key)

    signal picked(var app)

    readonly property alias catalog: catalog
    readonly property var entries: Usage.mergeApps(catalog.apps, recent)
    readonly property var shown: Usage.filterApps(entries, searchField.text)

    function iconFor(key) {
        for (var i = 0; i < entries.length; i++) {
            if (entries[i].key === key) {
                return entries[i].icon;
            }
        }
        return "";
    }

    function open() {
        catalog.load();
        searchField.text = "";
        searchField.forceActiveFocus();
        // Show the application now chosen, if it is further down
        Qt.callLater(function () {
            var i = picker.shown.findIndex(a => a.key === picker.selectedKey);
            if (i >= 0) {
                list.positionViewAtIndex(i, ListView.Center);
            }
        });
    }

    // A program file or a .desktop file chosen by hand
    function chosen(path) {
        if (/\.desktop$/i.test(path)) {
            desktopSource.connectSource(Usage.desktopFileCommand(path));
            return;
        }
        done(Usage.appFromProgram(path, catalog.apps));
    }

    function done(app) {
        browsed = app;
        picked({
            key: app.key,
            name: app.name
        });
    }

    spacing: Kirigami.Units.smallSpacing

    InstalledApps {
        id: catalog
    }

    PlasmaComponents3.TextField {
        id: searchField
        placeholderText: i18n("Search applications…")
        clearButtonShown: true
        Layout.fillWidth: true
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Kirigami.Units.gridUnit * 11
        radius: Kirigami.Units.smallSpacing
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)

        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: 1
            clip: true
            model: picker.shown
            currentIndex: -1
            boundsBehavior: Flickable.StopAtBounds

            QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                id: scrollBar
            }

            delegate: PlasmaComponents3.ItemDelegate {
                id: row

                required property var modelData

                width: list.width - (scrollBar.visible ? scrollBar.width : 0)
                highlighted: modelData.key === picker.selectedKey
                onClicked: picker.picked({
                    key: modelData.key,
                    name: modelData.name
                })

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: row.modelData.icon
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: Kirigami.Units.iconSizes.smallMedium
                        fallback: "application-x-executable"
                    }

                    PlasmaComponents3.Label {
                        text: row.modelData.name
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    PlasmaComponents3.Label {
                        visible: !row.modelData.installed
                        text: i18n("used before")
                        opacity: 0.6
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                    }
                }
            }

            PlasmaComponents3.Label {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.largeSpacing * 2
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                opacity: 0.7
                visible: picker.shown.length === 0
                text: catalog.loading ? i18n("Looking for installed applications…") : searchField.text !== "" ? i18n("No application matches “%1”.", searchField.text) : i18n("No applications found.")
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Button {
            icon.name: "document-open"
            text: i18n("Browse…")
            onClicked: fileDialog.open()
        }

        PlasmaComponents3.Label {
            text: i18n("Not in the list? Pick its launcher (.desktop file) or the program itself.")
            wrapMode: Text.WordWrap
            opacity: 0.75
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            Layout.fillWidth: true
        }
    }

    FileDialog {
        id: fileDialog
        title: i18n("Choose an application")
        currentFolder: "file:///usr/bin"
        fileMode: FileDialog.OpenFile
        nameFilters: [i18n("All files (*)"), i18n("Launchers (*.desktop)")]
        onAccepted: {
            var path = decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""));
            picker.chosen(path);
        }
    }

    // Reads the name and icon of a launcher chosen by hand
    P5Support.DataSource {
        id: desktopSource
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            var found = Usage.parseInstalledApps(data["stdout"] || "");
            if (found.length > 0) {
                picker.done({
                    key: found[0].key,
                    name: found[0].name,
                    matched: false,
                    launcher: true
                });
            }
        }
    }
}
