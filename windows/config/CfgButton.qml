import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgButton    (was CfgButton.qml)
// ---------------------------------------------------------------------
Rectangle {
    id: self
    required property var rootWindow
    property string label: ""
    signal clicked()

    width: 160
    height: 32
    radius: 10
    color: btnMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
    Text {
        anchors.centerIn: parent
        text: I18n.tr(self.label)
        color: rootWindow.themeFg
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
    MouseArea {
        id: btnMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: self.clicked()
    }
}
