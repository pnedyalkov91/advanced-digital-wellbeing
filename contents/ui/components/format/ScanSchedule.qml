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

// "Last scan: … · Next scan: …" of KDE PIM
QtObject {
    function when(ms) {
        return new Date(ms).toLocaleString(Qt.locale(), Locale.ShortFormat);
    }

    // `last` in ms (0: never), `minutes` between two timed scans (0: none), `error` why
    // the last one failed ("": it did not)
    function text(last, minutes, error) {
        var lastText = last > 0 ? when(last) : i18n("not yet");
        if (last > 0 && error !== "") {
            lastText = i18n("%1 (failed)", lastText);
        }
        var nextText;
        if (minutes <= 0) {
            nextText = i18n("not scheduled");
        } else if (last <= 0 || last + minutes * 60000 <= Date.now()) {
            nextText = i18n("in a moment");
        } else {
            nextText = when(last + minutes * 60000);
        }
        return i18n("Last scan: %1 · Next scan: %2", lastText, nextText);
    }
}
