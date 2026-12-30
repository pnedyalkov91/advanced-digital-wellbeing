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
import "../../components/format"
import "../../js/notifications.js" as Notify

// Edits the title and text of one notification message. A field left empty uses
// the default (shown greyed out), so the default keeps following the language.
// Under the fields is a preview with example values, and buttons to show it as a
// notification and to go back to the default.
ColumnLayout {
    id: editor

    // The settings page that owns cfg_notificationTexts (Notifications)
    required property var settings
    // Which message (see NotificationTexts.kinds)
    required property string messageKey
    // Example values for the preview
    property var sample: ({})
    // Off while the notifications are off: the message is shown but cannot be changed
    property bool editable: true
    signal testRequested

    readonly property var texts: Notify.parseTexts(settings.cfg_notificationTexts)
    readonly property string ownTitle: Notify.custom(texts, messageKey, "title")
    readonly property string ownText: Notify.custom(texts, messageKey, "text")
    readonly property bool customized: ownTitle !== "" || ownText !== ""

    NotificationTexts {
        id: messages
    }

    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents3.TextField {
        id: titleField
        placeholderText: messages.defaults[editor.messageKey].title
        text: editor.ownTitle
        readOnly: !editor.editable
        opacity: readOnly ? 0.6 : 1
        Layout.fillWidth: true
        onTextEdited: editor.settings.cfg_notificationTexts = Notify.withText(editor.texts, editor.messageKey, "title", text)
    }

    PlasmaComponents3.TextField {
        id: textField
        placeholderText: messages.defaults[editor.messageKey].text
        text: editor.ownText
        readOnly: !editor.editable
        opacity: readOnly ? 0.6 : 1
        Layout.fillWidth: true
        onTextEdited: editor.settings.cfg_notificationTexts = Notify.withText(editor.texts, editor.messageKey, "text", text)
    }

    RowLayout {
        spacing: Kirigami.Units.smallSpacing
        Layout.fillWidth: true

        // What it will look like
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true

            PlasmaComponents3.Label {
                readonly property var message: messages.resolve(editor.settings.cfg_notificationTexts, editor.messageKey)
                text: Notify.fill(message.title, editor.sample)
                font.bold: true
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                readonly property var message: messages.resolve(editor.settings.cfg_notificationTexts, editor.messageKey)
                text: Notify.fill(message.text, editor.sample)
                wrapMode: Text.WordWrap
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.8
                Layout.fillWidth: true
            }
        }

        PlasmaComponents3.Button {
            objectName: editor.messageKey + "MessageTest"
            text: i18n("Test")
            icon.name: "media-playback-start"
            enabled: editor.editable
            onClicked: editor.testRequested()
            PlasmaComponents3.ToolTip.text: i18n("Show this message as a notification, with the example values")
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
        }

        PlasmaComponents3.Button {
            text: i18n("Default")
            icon.name: "edit-undo"
            enabled: editor.editable && editor.customized
            onClicked: editor.settings.cfg_notificationTexts = Notify.without(editor.texts, editor.messageKey)
            PlasmaComponents3.ToolTip.text: i18n("Go back to the default title and text")
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }
}
