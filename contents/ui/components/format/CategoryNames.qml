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

import QtQml
import "../../look"
import "../../js/usage.js" as Usage

// Display names (translated), colors and icons of the app categories. The ids
// and colors live in usage.js; the names are here because that file is a
// .pragma library and has no access to i18n.
QtObject {
    readonly property var names: ({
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

    function label(id) {
        return names[id] !== undefined ? names[id] : names.other;
    }

    // The color the user chose (Appearance > Widget), or the default one
    function color(id) {
        return Look.categoryColor(id);
    }

    function icon(id) {
        return Usage.CATEGORY_ICONS[id] !== undefined ? Usage.CATEGORY_ICONS[id] : Usage.CATEGORY_ICONS.other;
    }
}
