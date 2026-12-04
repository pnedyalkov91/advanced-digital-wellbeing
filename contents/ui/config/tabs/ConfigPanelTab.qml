import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.iconthemes as KIconThemes
import ".."

// Appearance > Panel: the widget as it looks in the panel. In the system tray the tab
// is called "System Tray" and only the icon can be set; on the desktop none of it
// applies. Each section is turned off by its own flag, so the page can tell which.
ConfigGrid {
    id: tab

    // The icon can be chosen (a panel or the tray)
    property bool iconEditable: true
    // The label beside the icon can be set (a panel only)
    property bool labelEditable: true

    // The settings page (configAppearance) that owns the cfg_ values
    required property var configRoot

    KIconThemes.IconDialog {
        id: iconDialog
        onIconNameChanged: iconName => {
            if (iconName !== "") {
                tab.configRoot.cfg_panelIcon = iconName;
            }
        }
    }

    SectionHeader {
        title: i18n("Icon")
    }

    FormRow {
        enabled: tab.iconEditable
        label: i18n("Icon:")

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Button {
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
    }

    SectionHeader {
        title: i18n("Label")
        enabled: tab.labelEditable
    }

    FormRow {
        enabled: tab.labelEditable
        label: i18n("Today's total:")
        labelOnTop: true

        LabeledSwitch {
            text: checked ? i18n("Shown next to the icon") : i18n("Hidden")
            checked: tab.configRoot.cfg_showTotalInCompact
            onToggled: tab.configRoot.cfg_showTotalInCompact = checked
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            text: i18n("In a vertical panel, in the System Tray and on the desktop, only the icon is shown.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
    }
}
