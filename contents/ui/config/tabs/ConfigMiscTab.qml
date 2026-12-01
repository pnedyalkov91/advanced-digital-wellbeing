import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Appearance > Misc: smaller things in the popup, and the order of its sections.
Kirigami.FormLayout {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    PlasmaComponents3.Switch {
        Kirigami.FormData.label: i18n("Popup header:")
        text: i18n("Say when counting is paused because the screen is locked")
        checked: tab.configRoot.cfg_showLockedHint
        onToggled: tab.configRoot.cfg_showLockedHint = checked
    }

    PlasmaComponents3.Switch {
        text: i18n("Show the button that rearranges the sections")
        checked: tab.configRoot.cfg_showEditButton
        onToggled: tab.configRoot.cfg_showEditButton = checked
    }

    Item {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Order of the sections")
    }

    PlasmaComponents3.Button {
        Kirigami.FormData.label: i18n("Dashboard:")
        text: i18n("Reset to the default order")
        icon.name: "edit-undo"
        enabled: tab.configRoot.cfg_dashboardLayout !== ""
        onClicked: tab.configRoot.cfg_dashboardLayout = ""
    }

    PlasmaComponents3.Button {
        Kirigami.FormData.label: i18n("Reports:")
        text: i18n("Reset to the default order")
        icon.name: "edit-undo"
        enabled: tab.configRoot.cfg_reportsLayout !== ""
        onClicked: tab.configRoot.cfg_reportsLayout = ""
    }
}
