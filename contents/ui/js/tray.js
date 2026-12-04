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

// Where the widget is placed: "tray" (the system tray), "panel" (a horizontal or
// vertical panel) or "desktop" (anything else: a desktop or another free-standing
// containment). `formFactor` is Plasmoid.formFactor: Planar 0, MediaCenter 1,
// Horizontal 2, Vertical 3.
var FORM_FACTOR_HORIZONTAL = 2
var FORM_FACTOR_VERTICAL = 3

function placement(containment, formFactor) {
    if (isSystemTray(containment)) {
        return "tray"
    }
    if (formFactor === FORM_FACTOR_HORIZONTAL || formFactor === FORM_FACTOR_VERTICAL) {
        return "panel"
    }
    return "desktop"
}
