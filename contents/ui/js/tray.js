.pragma library

// Is this containment the one of the system tray? The applets of the tray live in
// the tray's own, embedded containment: of the type "custom embedded"
// (Plasma::Types::CustomEmbeddedContainment, 129), where a panel or the desktop has
// another type. Its plugin is org.kde.plasma.systemtray; that is checked as well,
// in case the type is reported differently. Anything missing counts as "not the tray".
//
// The widget (main.qml) and its settings dialog both use this, so they agree.
var CUSTOM_EMBEDDED_CONTAINMENT = 129
var SYSTEM_TRAY_PLUGIN = "org.kde.plasma.systemtray"

function isSystemTray(containment) {
    if (!containment) {
        return false
    }
    return containment.containmentType === CUSTOM_EMBEDDED_CONTAINMENT
            || containment.pluginName === SYSTEM_TRAY_PLUGIN
}
