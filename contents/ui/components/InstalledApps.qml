import QtQuick
import org.kde.plasma.plasma5support as P5Support
import "../js/usage.js" as Usage

// The applications installed on this computer, found from their .desktop files
// in the user's, the system's and the Flatpak and Snap folders (see
// Usage.installedAppsCommand). The list is read once, when it is first needed,
// by one shell command; it is not recorded anywhere.
//
// Used by the application picker of the timer editor, on the popup and on the
// settings page alike, so it has no dependency on the store.
Item {
    id: installed
    visible: false

    // [{ key, name, icon, exec }] sorted by name
    property var apps: []
    property bool loading: false
    property bool loaded: false

    function load() {
        if (loaded || loading) {
            return;
        }
        loading = true;
        scan.connectSource(Usage.installedAppsCommand());
    }

    // For picking up a launcher that was installed while the editor was open
    function reload() {
        loaded = false;
        load();
    }

    P5Support.DataSource {
        id: scan
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            installed.apps = Usage.parseInstalledApps(data["stdout"] || "");
            installed.loading = false;
            installed.loaded = true;
        }
    }
}
