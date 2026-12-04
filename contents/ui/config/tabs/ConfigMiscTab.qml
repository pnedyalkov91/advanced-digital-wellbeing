import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import ".."

// Appearance > Misc: the order of the sections of the popup.
ConfigGrid {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Sections")
    }

    FormRow {
        label: i18n("Dashboard:")

        PlasmaComponents3.Button {
            text: i18n("Reset the sections to the default")
            icon.name: "edit-undo"
            enabled: tab.configRoot.cfg_dashboardLayout !== ""
            onClicked: tab.configRoot.cfg_dashboardLayout = ""
        }
    }

    FormRow {
        label: i18n("Reports:")

        PlasmaComponents3.Button {
            text: i18n("Reset the sections to the default")
            icon.name: "edit-undo"
            enabled: tab.configRoot.cfg_reportsLayout !== ""
            onClicked: tab.configRoot.cfg_reportsLayout = ""
        }
    }
}
