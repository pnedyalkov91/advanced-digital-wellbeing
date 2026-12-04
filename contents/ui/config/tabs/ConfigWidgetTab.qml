import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import ".."

// Appearance > Widget: the popup.
ConfigGrid {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    SectionHeader {
        title: i18n("Content")
    }

    FormRow {
        label: i18n("Default tab:")

        PlasmaComponents3.ComboBox {
            readonly property var tabs: [
                {
                    key: "dashboard",
                    text: i18n("Dashboard")
                },
                {
                    key: "reports",
                    text: i18n("Reports")
                }
            ]
            model: tabs
            textRole: "text"
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 12
            currentIndex: Math.max(0, tabs.findIndex(t => t.key === tab.configRoot.cfg_defaultTab))
            onActivated: index => tab.configRoot.cfg_defaultTab = tabs[index].key
        }
    }

    FormRow {
        label: i18n("Applications first shown:")

        PlasmaComponents3.SpinBox {
            from: 1
            to: 10
            value: tab.configRoot.cfg_topAppsCount
            onValueModified: tab.configRoot.cfg_topAppsCount = value
        }
    }

    SectionHeader {
        title: i18n("Size")
    }

    FormRow {
        label: i18n("Width:")

        PlasmaComponents3.SpinBox {
            from: 26
            to: 60
            value: tab.configRoot.cfg_popupWidth
            onValueModified: tab.configRoot.cfg_popupWidth = value
        }
    }

    FormRow {
        label: i18n("Height:")
        labelOnTop: true

        PlasmaComponents3.SpinBox {
            from: 30
            to: 60
            value: tab.configRoot.cfg_popupHeight
            onValueModified: tab.configRoot.cfg_popupHeight = value
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("The size is in grid units (about the height of a line of text). The popup is never larger than the screen allows.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }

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

    FormRow {
        label: i18n("Configure button:")
        labelOnTop: true

        LabeledSwitch {
            text: checked ? i18n("Shown") : i18n("Hidden")
            checked: tab.configRoot.cfg_showConfigureButton
            onToggled: tab.configRoot.cfg_showConfigureButton = checked
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("Opens these settings from the popup. In the System Tray the tray's own settings button is used instead.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }
}
