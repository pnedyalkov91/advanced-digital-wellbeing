import QtQuick
import org.kde.plasma.configuration

// The pages are in ui/config/ (Plasma looks for the sources in ui/)
ConfigModel {
    ConfigCategory {
        name: i18n("General")
        icon: "configure"
        source: "config/configGeneral.qml"
    }
    ConfigCategory {
        name: i18n("Appearance")
        icon: "preferences-desktop-theme"
        source: "config/configAppearance.qml"
    }
    ConfigCategory {
        name: i18n("Notifications")
        icon: "preferences-desktop-notification"
        source: "config/configNotifications.qml"
    }
    ConfigCategory {
        name: i18n("Timers")
        icon: "chronometer"
        source: "config/configTimers.qml"
    }
}
