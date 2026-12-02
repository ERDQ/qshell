import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications

// ---------------------------------------------------------------------
// CfgHeader    (was CfgHeader.qml)
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub

    anchors.left: hub.cfgSide.right
    anchors.right: parent.right
    anchors.top: parent.top
    height: 64

    Text {
        anchors.left: parent.left
        anchors.leftMargin: 28
        anchors.verticalCenter: parent.verticalCenter
        text: hub.ccContent.curLabel
        color: rootWindow.themeAccent
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.bold: true
        font.pixelSize: 20
    }
    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        height: 30
        radius: 9
        color: closeMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
        Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
        Text {
            anchors.centerIn: parent
            text: "\u2715"
            color: rootWindow.themeFg
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: 13
        }
        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rootWindow.configVisible = false
        }
    }
}
