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
import org.kde.kirigami as Kirigami

// The widget's icon in the system tray. The tray decides how big its cells are (and so how big
// the icon is, in line with the icons beside it) and handles the click that opens
// the popup, so neither is done here. With size hints of its own (as the panel's
// compact view has) the icon came out bigger than the others.
Item {
    id: trayCompact

    property string iconName: "preferences-system-time"
    // Plasmoid.configuration and the FocusEngine, for the ring around the icon
    property var cfg: null
    property var focusEngine: null

    // Only a hint for the tray; it sets the real size
    implicitWidth: Kirigami.Units.iconSizes.smallMedium
    implicitHeight: Kirigami.Units.iconSizes.smallMedium

    // A HoverHandler takes no clicks, they go on to the tray
    HoverHandler {
        id: hover
    }

    FocusHalo {
        anchors.fill: parent
        engine: trayCompact.focusEngine
        iconName: trayCompact.iconName
        ringOn: !trayCompact.cfg || trayCompact.cfg.panelFocusRing !== false
        minutesOn: !!trayCompact.cfg && trayCompact.cfg.trayFocusMinutes === true
        hovered: hover.hovered
    }
}
