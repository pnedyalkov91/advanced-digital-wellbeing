import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import ".."

// Appearance > Misc: smaller things in the popup, and the order of its sections.
ConfigGrid {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Popup header")
    }

    FormRow {
        label: i18n("Locked screen:")

        LabeledSwitch {
            text: checked ? i18n("Show a lock icon while counting is paused") : i18n("Hidden")
            checked: tab.configRoot.cfg_showLockedHint
            onToggled: tab.configRoot.cfg_showLockedHint = checked
        }
    }

    FormRow {
        label: i18n("Edit button:")

        LabeledSwitch {
            text: checked ? i18n("Shown") : i18n("Hidden")
            checked: tab.configRoot.cfg_showEditButton
            onToggled: tab.configRoot.cfg_showEditButton = checked
        }
    }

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
