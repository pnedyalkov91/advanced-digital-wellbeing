import QtQuick

// The icon of an application, as its launcher (.desktop file) names it.
//
// Usage is recorded under a normalized id ("org.kde.dolphin" -> "dolphin"), which is
// only sometimes the name of an icon, and a theme that has no icon of that name shows
// nothing. The launcher's Icon= line is what the application menu uses, so the icon
// is taken from there; the installed applications are read once (see InstalledApps),
// the first time load() is called. Until then, and for an application without a
// launcher, iconFor() gives the id itself, as before.
Item {
    id: catalog
    visible: false

    // key -> icon (a theme name or a file:// URL)
    readonly property var map: {
        var out = {};
        var list = installed.apps;
        for (var i = 0; i < list.length; i++) {
            out[list[i].key] = list[i].icon;
        }
        return out;
    }

    function load() {
        installed.load();
    }

    function iconFor(key) {
        return Object.prototype.hasOwnProperty.call(map, key) ? map[key] : key;
    }

    InstalledApps {
        id: installed
    }
}
