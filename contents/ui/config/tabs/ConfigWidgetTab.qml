import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Appearance > Widget: the popup.
Kirigami.FormLayout {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    PlasmaComponents3.ComboBox {
        Kirigami.FormData.label: i18n("Open on:")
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
        currentIndex: Math.max(0, tabs.findIndex(t => t.key === tab.configRoot.cfg_defaultTab))
        onActivated: index => tab.configRoot.cfg_defaultTab = tabs[index].key
    }

    PlasmaComponents3.Switch {
        Kirigami.FormData.label: i18n("Donut chart:")
        text: i18n("Show the total and the donut chart on the Dashboard and in Reports")
        checked: tab.configRoot.cfg_showHero
        onToggled: tab.configRoot.cfg_showHero = checked
    }

    PlasmaComponents3.SpinBox {
        Kirigami.FormData.label: i18n("Applications on the Dashboard:")
        from: 1
        to: 10
        value: tab.configRoot.cfg_topAppsCount
        onValueModified: tab.configRoot.cfg_topAppsCount = value
    }

    Item {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Size")
    }

    PlasmaComponents3.SpinBox {
        Kirigami.FormData.label: i18n("Width:")
        from: 26
        to: 60
        value: tab.configRoot.cfg_popupWidth
        onValueModified: tab.configRoot.cfg_popupWidth = value
    }

    PlasmaComponents3.SpinBox {
        Kirigami.FormData.label: i18n("Height:")
        from: 30
        to: 60
        value: tab.configRoot.cfg_popupHeight
        onValueModified: tab.configRoot.cfg_popupHeight = value
    }

    PlasmaComponents3.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 24
        wrapMode: Text.WordWrap
        text: i18n("The size is in grid units (about the height of a line of text). The popup is never larger than the screen allows.")
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.75
    }
}
