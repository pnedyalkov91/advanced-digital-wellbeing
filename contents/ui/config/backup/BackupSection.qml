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
import QtQuick.Dialogs
import QtCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import "../controls"
import "../../js/transfer.js" as Transfer
import "../../js/usage.js" as Usage

// Export and import of the widget's data as one JSON file (General > Backup), so
// the history, timers, goal and settings survive a reinstall.
//
// The usage records live in the widget's memory and are saved every few seconds,
// to the database (SqlBackend.qml; the widget and this dialog open the same one) or,
// where QtQuick.LocalStorage is missing, to the config. This page works through
// the place the widget says it uses (cfg.storageMode) and through the config for
// the signals between the two (Plasmoid.configuration; a write to it needs no Apply):
//   export  asks the widget to save (syncFlushRequest), reads the records and
//           writes the file
//   import  merges the file into the records that were read (see
//           Transfer.mergeHistory), writes the result back and asks the widget to
//           read it again (syncReloadRequest). Timers, the goal and the settings are
//           plain config values; the widget picks them up as it does from the dialog.
//   delete  writes empty records and asks the widget to read them again.
// The page's own cfg_ values are not used for any of it: the dialog writes those
// back when Apply is pressed, and an old copy of the usage records would replace
// the widget's.
ColumnLayout {
    id: section

    // The label column of the page's ConfigGrid, so the rows line up with the others
    readonly property real labelWidth: parent && parent.labelWidth !== undefined ? parent.labelWidth : Kirigami.Units.gridUnit * 10
    readonly property bool narrow: parent && parent.narrow !== undefined ? parent.narrow : false

    // Emitted after settings were imported, so the page shows the new values
    signal settingsImported

    readonly property var cfg: Plasmoid.configuration
    // Where the widget keeps the history: "database", "config", or "" before it said
    readonly property bool inDatabase: cfg !== undefined && cfg !== null && cfg.storageMode === "database"
    // The database, when the widget uses it and this dialog found the same one
    property var db: null
    readonly property bool available: cfg !== undefined && cfg !== null && (inDatabase ? db !== null : (cfg.storageMode === "config" && cfg.usageData !== undefined))

    // "idle", "working" (a file is being written or read) or "preview" (a file was
    // read and is waiting to be imported)
    property string stage: "idle"
    // What the chosen file holds (see Transfer.parseImport)
    property var pending: null
    property string pendingPath: ""

    Layout.fillWidth: true
    spacing: Kirigami.Units.largeSpacing

    // ── Helpers ────────────────────────────────────────────────

    function pathOf(url) {
        return decodeURIComponent(String(url).replace(/^file:\/\//, ""));
    }

    function today() {
        return Usage.dateKey(Date.now());
    }

    function showResult(type, text) {
        result.type = type;
        result.text = text;
        result.visible = true;
    }

    function daysText(n) {
        return i18np("%1 day", "%1 days", n);
    }

    function monthsText(n) {
        return i18np("%1 month", "%1 months", n);
    }

    // The widget saves its records (a change of this value is the request); `then`
    // runs a moment later, when it has had time to write them
    function afterFlush(then) {
        flushTimer.then = then;
        cfg.syncFlushRequest = (cfg.syncFlushRequest + 1) % 1000000;
        flushTimer.restart();
    }

    // The history as the widget has just saved it, or null when it cannot be read
    function readRecords() {
        if (inDatabase) {
            var stored = db !== null ? db.readAll() : null;
            return stored === null ? null : {
                archive: {},
                recent: stored.days,
                months: stored.months,
                categories: stored.categories
            };
        }
        return {
            archive: Usage.parseStored(cfg.usageArchive),
            recent: Usage.parseStored(cfg.usageData),
            months: Usage.parseStored(cfg.usageMonths),
            categories: Usage.parseStored(cfg.appCategories)
        };
    }

    // Saves the whole history { days, months, categories } where the widget keeps
    // it, and asks the widget to read it again. True when it was saved.
    function writeRecords(history) {
        if (inDatabase) {
            if (db === null || !db.replaceAll(history)) {
                return false;
            }
        } else {
            var parts = Usage.splitArchive(history.days, today());
            cfg.usageArchive = JSON.stringify(parts.archive);
            cfg.usageData = JSON.stringify(parts.recent);
            cfg.usageMonths = JSON.stringify(history.months);
            cfg.appCategories = JSON.stringify(history.categories);
        }
        cfg.syncReloadRequest = (cfg.syncReloadRequest + 1) % 1000000;
        return true;
    }

    function readFailure() {
        section.stage = "idle";
        showResult(Kirigami.MessageType.Error, i18n("The history could not be read."));
    }

    // ── Export ─────────────────────────────────────────────────

    function startExport(path) {
        section.stage = "working";
        result.visible = false;
        afterFlush(function () {
            var records = readRecords();
            if (records === null) {
                section.readFailure();
                return;
            }
            var data = Transfer.buildExport({
                archive: records.archive,
                recent: records.recent,
                months: records.months,
                categories: records.categories,
                timers: Usage.parseTimers(cfg.timers),
                goalSecs: cfg.screenGoalSecs,
                goalSchedule: cfg.screenGoalSchedule,
                settings: Transfer.settingsFromConfig(function (key) {
                    return cfg[key];
                }),
                exportedAt: new Date().toISOString()
            });
            section.exported = {
                path: path,
                days: Object.keys(data.usage.days).length,
                months: Object.keys(data.usage.months).length,
                timers: data.timers.length
            };
            io.write(path, JSON.stringify(data));
        });
    }

    property var exported: ({})

    // ── Import ─────────────────────────────────────────────────

    function startImport(path) {
        section.stage = "working";
        result.visible = false;
        section.pendingPath = path;
        io.read(path);
    }

    function importFailure(error) {
        switch (error) {
        case "notJson":
            return i18n("This is not a JSON file.");
        case "notOurs":
            return i18n("This file was not made by the export of this widget.");
        case "newer":
            return i18n("This file was made by a newer version of the widget. Update the widget to import it.");
        case "unreadable":
            return i18n("The file could not be read.");
        default:
            return i18n("The file could not be read as text.");
        }
    }

    // The months of the file that the history setting would remove again at once
    function expiredCount() {
        if (!pending || !historyCheck.checked) {
            return 0;
        }
        var months = settingsCheck.checked && pending.data.settings.retentionMonths !== undefined ? pending.data.settings.retentionMonths : cfg.retentionMonths;
        return Transfer.expiredMonths(pending.data, months, today());
    }

    function cancelImport() {
        section.pending = null;
        section.stage = "idle";
    }

    function applyImport() {
        var data = pending.data;
        var summary = [];
        var settingsDone = false;

        // Settings first: the history setting decides what the widget keeps of the history
        if (settingsCheck.checked) {
            for (var key in data.settings) {
                cfg[key] = data.settings[key];
            }
            settingsDone = true;
            summary.push(i18np("%1 setting", "%1 settings", Object.keys(data.settings).length));
        }

        // Timers and the goal: the widget adopts what is written to the config
        if (timersCheck.checked) {
            if (data.timers.length > 0) {
                var merged = Transfer.mergeTimers(Usage.parseTimers(cfg.timers), data.timers);
                cfg.timers = JSON.stringify(merged);
                summary.push(i18np("%1 timer", "%1 timers", data.timers.length));
            }
            if (data.goal !== null) {
                cfg.screenGoalSchedule = data.goal.schedule ? JSON.stringify(data.goal.schedule) : "";
                cfg.screenGoalSecs = data.goal.secs;
                summary.push(i18n("the screen goal"));
            }
        }

        var finish = function (historyText) {
            if (historyText !== "") {
                summary.unshift(historyText);
            }
            section.pending = null;
            section.stage = "idle";
            if (settingsDone) {
                section.settingsImported();
            }
            showResult(Kirigami.MessageType.Positive, summary.length > 0 ? i18n("Imported %1.", summary.join(", ")) : i18n("There was nothing to import."));
        };

        if (!historyCheck.checked) {
            finish("");
            return;
        }

        section.stage = "working";
        afterFlush(function () {
            var records = readRecords();
            if (records === null) {
                section.readFailure();
                return;
            }
            var local = {
                days: Object.assign({}, records.archive, records.recent),
                months: records.months,
                categories: records.categories
            };
            var day = today();
            var merged = Transfer.mergeHistory(local, data, day);
            if (!writeRecords(merged)) {
                section.stage = "idle";
                if (settingsDone) {
                    section.settingsImported();
                }
                showResult(Kirigami.MessageType.Error, i18n("The history could not be saved."));
                return;
            }
            var s = merged.stats;
            finish(i18n("usage history (%1 and %2 were new or more complete than what was here)", daysText(s.daysAdded + s.daysUpdated), monthsText(s.monthsAdded + s.monthsUpdated)));
        });
    }

    // ── Delete ─────────────────────────────────────────────────

    // Writes empty records and asks the widget to read them: it then starts over
    // (timers, the goal and the settings are not touched)
    function deleteHistory() {
        deleteMessage.visible = false;
        result.visible = false;
        if (writeRecords({ days: {}, months: {}, categories: {} })) {
            showResult(Kirigami.MessageType.Positive, i18n("The usage history was deleted."));
        } else {
            showResult(Kirigami.MessageType.Error, i18n("The history could not be deleted."));
        }
    }

    // ── Pieces ─────────────────────────────────────────────────

    // The database of the widget, when it keeps the history there. It is loaded
    // through a Loader because the Qt module behind it may not be installed; the
    // dialog only looks for the tables, it never creates them.
    Loader {
        id: dbLoader
        visible: false
        source: "../../components/core/SqlBackend.qml"
        onLoaded: section.db = item.open(false) ? item : null
    }

    FileTransfer {
        id: io

        onWriteFinished: (ok, error) => {
            section.stage = "idle";
            if (ok) {
                var e = section.exported;
                section.showResult(Kirigami.MessageType.Positive, i18n("Saved %1, %2 and %3 to %4.", section.daysText(e.days), section.monthsText(e.months), i18np("%1 timer", "%1 timers", e.timers), e.path));
            } else if (error === "size") {
                section.showResult(Kirigami.MessageType.Error, i18n("The file was not written completely. Is there enough space on the disk?"));
            } else {
                section.showResult(Kirigami.MessageType.Error, i18n("The file could not be written: %1", error));
            }
        }

        onReadFinished: (ok, text, error) => {
            if (!ok) {
                section.stage = "idle";
                section.showResult(Kirigami.MessageType.Error, section.importFailure(error));
                return;
            }
            var parsed = Transfer.parseImport(text);
            if (!parsed.ok) {
                section.stage = "idle";
                section.showResult(Kirigami.MessageType.Error, section.importFailure(parsed.error));
                return;
            }
            section.pending = parsed;
            // What is in the file is chosen; what is not is left alone
            historyCheck.checked = parsed.summary.days + parsed.summary.months > 0;
            timersCheck.checked = parsed.summary.timers > 0 || parsed.summary.goal;
            settingsCheck.checked = parsed.summary.settings > 0;
            section.stage = "preview";
        }
    }

    // The widget saves its records when asked (see afterFlush); a moment later
    // they are in the config
    Timer {
        id: flushTimer
        property var then: null
        interval: 200
        onTriggered: {
            var run = then;
            then = null;
            if (run) {
                run();
            }
        }
    }

    FileDialog {
        id: exportDialog
        title: i18n("Export to a JSON file")
        fileMode: FileDialog.SaveFile
        currentFolder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        currentFile: StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/digital-wellbeing-" + section.today() + ".json"
        nameFilters: [i18n("JSON files (*.json)"), i18n("All files (*)")]
        onAccepted: {
            var path = section.pathOf(selectedFile);
            if (!/\.json$/i.test(path)) {
                path += ".json";
            }
            section.startExport(path);
        }
    }

    FileDialog {
        id: importDialog
        title: i18n("Import from a JSON file")
        fileMode: FileDialog.OpenFile
        currentFolder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        nameFilters: [i18n("JSON files (*.json)"), i18n("All files (*)")]
        onAccepted: section.startImport(section.pathOf(selectedFile))
    }

    // ── What is shown ──────────────────────────────────────────

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: !section.available
        type: Kirigami.MessageType.Warning
        text: i18n("The settings of the widget cannot be reached from this dialog, so the history cannot be exported or imported here.")
    }

    FormRow {
        label: i18n("Export:")
        labelOnTop: true
        enabled: section.available && section.stage === "idle"

        PlasmaComponents3.Button {
            text: i18n("Export to a JSON file…")
            icon.name: "document-export"
            onClicked: exportDialog.open()
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("Saves the usage history, the timers, the screen goal and the settings (not the focus sessions). Keep the file somewhere safe, for example before you reinstall your system or to use the history on another computer.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    FormRow {
        label: i18n("Import:")
        labelOnTop: true
        enabled: section.available && section.stage === "idle"

        PlasmaComponents3.Button {
            text: i18n("Import from a JSON file…")
            icon.name: "document-import"
            onClicked: importDialog.open()
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("Adds a file made by the export. Days and months that are already here are kept when they hold more time, so nothing is counted twice and importing the same file again changes nothing.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    FormRow {
        label: i18n("Delete:")
        labelOnTop: true
        enabled: section.available && section.stage === "idle"

        PlasmaComponents3.Button {
            text: i18n("Delete all history…")
            icon.name: "edit-delete"
            onClicked: deleteMessage.visible = true
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("Deletes the recorded usage history from this computer. The timers, the screen goal and the settings are kept.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

    // Asked before anything is deleted; the close button cancels
    Kirigami.InlineMessage {
        id: deleteMessage
        Layout.fillWidth: true
        visible: false
        type: Kirigami.MessageType.Warning
        showCloseButton: true
        text: i18n("All recorded usage history will be deleted for good. Export it first if you want to keep a copy.")
        actions: [
            Kirigami.Action {
                text: i18n("Delete")
                icon.name: "edit-delete"
                onTriggered: section.deleteHistory()
            }
        ]
    }

    PlasmaComponents3.BusyIndicator {
        visible: section.stage === "working"
        running: visible
        Layout.alignment: Qt.AlignHCenter
    }

    // The file that was chosen, before anything is changed
    ColumnLayout {
        visible: section.stage === "preview" && section.pending !== null
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: true
            type: Kirigami.MessageType.Information
            text: section.pending ? i18n("Choose what to import from %1.", section.pendingPath) : ""
        }

        PlasmaComponents3.CheckBox {
            id: historyCheck
            enabled: section.pending !== null && section.pending.summary.days + section.pending.summary.months > 0
            text: {
                if (!section.pending || !enabled) {
                    return i18n("Usage history (none in the file)");
                }
                var s = section.pending.summary;
                return i18n("Usage history: %1 and %2, from %3 to %4", section.daysText(s.days), section.monthsText(s.months), s.first, s.last);
            }
        }

        PlasmaComponents3.CheckBox {
            id: timersCheck
            enabled: section.pending !== null && (section.pending.summary.timers > 0 || section.pending.summary.goal)
            text: {
                if (!section.pending || !enabled) {
                    return i18n("Timers and screen goal (none in the file)");
                }
                var s = section.pending.summary;
                return s.goal ? i18n("Timers and screen goal: %1 and the goal", i18np("%1 timer", "%1 timers", s.timers)) : i18n("Timers: %1", s.timers);
            }
        }

        PlasmaComponents3.CheckBox {
            id: settingsCheck
            enabled: section.pending !== null && section.pending.summary.settings > 0
            text: section.pending && enabled ? i18np("Settings: %1 value", "Settings: %1 values", section.pending.summary.settings) : i18n("Settings (none in the file)")
        }

        // The history setting would take part of it away again at once
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: section.expiredCount() > 0
            type: Kirigami.MessageType.Warning
            text: i18np("%1 month of this history is older than the history the widget keeps, and would be removed right away. Raise \"Keep history for\" first, or import the settings too if the file keeps it longer.", "%1 months of this history are older than the history the widget keeps, and would be removed right away. Raise \"Keep history for\" first, or import the settings too if the file keeps it longer.", section.expiredCount())
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: section.pending !== null && section.pending.summary.skipped > 0
            type: Kirigami.MessageType.Warning
            text: section.pending ? i18np("%1 entry in the file is not valid and will be left out.", "%1 entries in the file are not valid and will be left out.", section.pending.summary.skipped) : ""
        }

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Button {
                text: i18n("Import")
                icon.name: "document-import"
                enabled: historyCheck.checked || timersCheck.checked || settingsCheck.checked
                onClicked: section.applyImport()
            }

            PlasmaComponents3.Button {
                text: i18n("Cancel")
                icon.name: "dialog-cancel"
                onClicked: section.cancelImport()
            }
        }
    }

    // How the last export or import ended
    Kirigami.InlineMessage {
        id: result
        Layout.fillWidth: true
        visible: false
        showCloseButton: true
    }
}
