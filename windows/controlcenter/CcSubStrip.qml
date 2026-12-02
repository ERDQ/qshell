import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CcSubStrip    (was CcSubStrip.qml)
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.ccStrip.bottom
    anchors.topMargin: 10
    anchors.left: parent.left
    anchors.right: parent.right
    height: 26
    visible: rootWindow.ccHasSub

    Row {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Repeater {
            model: rootWindow.ccSubTabs
            delegate: Rectangle {
                property bool active: rootWindow.ccSubCur === modelData.id
                property bool kbFocus: rootWindow.ccFocusItem === subTabMouse       // keyboard focus ring
                height: 24
                width: subTabLabel.implicitWidth + 20
                radius: 8
                color: (active || kbFocus) ? rootWindow.themeSurfaceHi : (subTabMouse.containsMouse ? rootWindow.themeAltBg : "transparent")
                border.width: kbFocus ? 2 : 1
                border.color: (active || kbFocus) ? rootWindow.themeAccent : "transparent"
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    id: subTabLabel
                    anchors.centerIn: parent
                    text: I18n.tr(modelData.label)
                    color: parent.active ? rootWindow.themeAccent : rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: 11
                    font.bold: parent.active
                }
                MouseArea {
                    id: subTabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rootWindow.setCcSub(modelData.id)
                }
            }
        }
    }
}
