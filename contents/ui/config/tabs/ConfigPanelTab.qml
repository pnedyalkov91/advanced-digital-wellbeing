import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.iconthemes as KIconThemes

// Appearance > Panel: the widget as it looks in the panel.
Kirigami.FormLayout {
    id: tab

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    KIconThemes.IconDialog {
        id: iconDialog
        onIconNameChanged: iconName => {
            if (iconName !== "") {
                tab.configRoot.cfg_panelIcon = iconName
            }
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Icon:")
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Button {
            id: iconButton
            implicitWidth: Kirigami.Units.iconSizes.large + Kirigami.Units.largeSpacing * 2
            implicitHeight: implicitWidth
            icon.name: tab.configRoot.cfg_panelIcon
            icon.width: Kirigami.Units.iconSizes.large
            icon.height: Kirigami.Units.iconSizes.large
            display: QQC2.AbstractButton.IconOnly
            onClicked: iconDialog.open()
            PlasmaComponents3.ToolTip.text: i18n("Choose an icon")
            PlasmaComponents3.ToolTip.visible: hovered
            PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
        }

        PlasmaComponents3.Button {
            text: i18n("Default")
            icon.name: "edit-undo"
            enabled: tab.configRoot.cfg_panelIcon !== tab.configRoot.cfg_panelIconDefault
            onClicked: tab.configRoot.cfg_panelIcon = tab.configRoot.cfg_panelIconDefault
        }
    }

    PlasmaComponents3.Switch {
        Kirigami.FormData.label: i18n("Show:")
        text: i18n("Today's total next to the icon")
        checked: tab.configRoot.cfg_showTotalInCompact
        onToggled: tab.configRoot.cfg_showTotalInCompact = checked
    }

    PlasmaComponents3.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 24
        wrapMode: Text.WordWrap
        text: i18n("In a vertical panel, and on the desktop, only the icon is shown.")
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        opacity: 0.75
    }
}
