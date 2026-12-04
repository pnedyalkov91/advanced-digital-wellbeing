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
        label: i18n("Default tabg:")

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
        title: i18n("Desktop")
    }

    FormRow {
        label: i18n("Background:")
        labelOnTop: true

        PlasmaComponents3.ComboBox {
            id: backgroundBox

            readonly property var modes: [
                {
                    key: "plasma",
                    text: i18n("Plasma's background")
                },
                {
                    key: "translucent",
                    text: i18n("Translucent")
                },
                {
                    key: "transparent",
                    text: i18n("Transparent")
                }
            ]
            model: modes
            textRole: "text"
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 12
            currentIndex: Math.max(0, modes.findIndex(m => m.key === tab.configRoot.cfg_desktopBackground))
            onActivated: index => tab.configRoot.cfg_desktopBackground = modes[index].key
        }

        RowLayout {
            visible: tab.configRoot.cfg_desktopBackground === "translucent"
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: i18n("Opacity:")
            }

            PlasmaComponents3.Slider {
                id: opacitySlider
                from: 5
                to: 95
                stepSize: 5
                value: tab.configRoot.cfg_desktopBackgroundOpacity
                onMoved: tab.configRoot.cfg_desktopBackgroundOpacity = Math.round(value / 5) * 5
                Layout.preferredWidth: Kirigami.Units.gridUnit * 10
            }

            PlasmaComponents3.Label {
                text: i18n("%1%", Math.round(opacitySlider.value))
                Layout.minimumWidth: Kirigami.Units.gridUnit * 2
            }
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("Only used when the widget is placed on the desktop. With Plasma's background it can also be switched off with \"Show Background\" in edit mode, or from the right-click menu. Text is drawn in the theme's colours, so on a bright wallpaper a transparent widget can be hard to read.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }
}
