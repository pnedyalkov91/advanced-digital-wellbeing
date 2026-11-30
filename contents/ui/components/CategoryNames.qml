import QtQml
import "../js/usage.js" as Usage

// Display names (translated), colours and icons of the app categories. The ids
// and colours live in usage.js; the names are here because that file is a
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

    function color(id) {
        return Usage.CATEGORY_COLORS[id] !== undefined ? Usage.CATEGORY_COLORS[id] : Usage.CATEGORY_COLORS.other;
    }

    function icon(id) {
        return Usage.CATEGORY_ICONS[id] !== undefined ? Usage.CATEGORY_ICONS[id] : Usage.CATEGORY_ICONS.other;
    }
}
