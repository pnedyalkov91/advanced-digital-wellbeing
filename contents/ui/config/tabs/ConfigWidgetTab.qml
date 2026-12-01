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
        label: i18n("Open on:")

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
        label: i18n("Donut chart:")

        LabeledSwitch {
            text: checked ? i18n("Show the total and the donut chart on the Dashboard and in Reports") : i18n("Hidden")
            checked: tab.configRoot.cfg_showHero
            onToggled: tab.configRoot.cfg_showHero = checked
        }
    }

    FormRow {
        label: i18n("Applications on the Dashboard:")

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
}
