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

// "Load more" under a list that shows its first rows: each click adds a page of rows,
// and once all are shown the same button says "Show less" and goes back to the first
// page. It is not visible when everything fits on the first page.
//
//   total:    how many rows there are
//   shown:    how many are shown now (set by the list from loadMore() / showLess())
//   pageSize: how many rows the first page and each "Load more" has
PlasmaComponents3.ToolButton {
    id: button

    property int total: 0
    property int shown: 0
    property int pageSize: 5

    readonly property bool hasMore: shown < total

    signal loadMore
    signal showLess

    visible: total > pageSize
    icon.name: hasMore ? "arrow-down" : "arrow-up"
    text: hasMore ? i18n("Load more") : i18n("Show less")
    Layout.alignment: Qt.AlignHCenter

    onClicked: hasMore ? loadMore() : showLess()
}
