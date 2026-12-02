import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// =========================================================================
//  COMPONENTS OF THIS FILE (inline components, declared below)
// =========================================================================
// ---------------------------------------------------------------------
// CfgToggleRow    (was CfgToggleRow.qml)
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    property string label: ""
    property bool checked: false
    signal toggled()

    width: 340
    height: 26

    Text {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: I18n.tr(self.label)
        color: rootWindow.themeFg
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
    Rectangle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 54
        height: 22
        radius: 11
        color: self.checked ? rootWindow.themeAccent : rootWindow.themeAltBg
        Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
        Text {
            anchors.centerIn: parent
            text: self.checked ? I18n.tr("On") : I18n.tr("Off")
            color: self.checked ? rootWindow.themeOnAccent : rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: 11
            font.bold: true
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: self.toggled()
        }
    }
}
