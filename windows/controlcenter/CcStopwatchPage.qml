import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CcStopwatchPage    (was CcStopwatchPage.qml)
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.ccStrip.bottom
    anchors.topMargin: 12
    anchors.left: parent.left
    anchors.right: parent.right
    height: 270
    visible: rootWindow.ccPage === "sw"

    // ---- left: big time + controls ----
    Item {
        id: swLeft
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right

        Text {
            id: swTitle
            anchors.horizontalCenter: parent.horizontalCenter
            y: 22
            text: I18n.tr("TIMER")
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsSmall
            font.letterSpacing: (3) + rootWindow.fontSpacing
        }
        Text {
            id: swBig
            anchors.horizontalCenter: parent.horizontalCenter
            y: swTitle.y + swTitle.implicitHeight + 10
            text: rootWindow.stopwatch.format(rootWindow.stopwatch.elapsedMs)
            color: rootWindow.stopwatch.running ? rootWindow.themeAccent : rootWindow.themeFg
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: 56
            font.bold: true
            Behavior on color { ColorAnimation { duration: rootWindow.ui(150) } }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: swBig.y + swBig.implicitHeight + 22
            spacing: 10
            Repeater {
                model: [{ id: "toggle" }, { id: "reset" }]
                delegate: Rectangle {
                    id: swBtn
                    required property var modelData
                    property bool primary: modelData.id === "toggle"
                    property bool dim: (modelData.id === "reset" && rootWindow.stopwatch.elapsedMs === 0)
                    width: primary ? 124 : 92
                    height: 40
                    radius: 20
                    opacity: dim ? 0.4 : 1.0
                    color: primary ? (rootWindow.stopwatch.running ? "#F38BA8" : rootWindow.themeAccent)
                                   : (swBtnMouse.containsMouse && !dim ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                    Text {
                        anchors.centerIn: parent
                        text: modelData.id === "toggle" ? (rootWindow.stopwatch.running ? I18n.tr("Stop") : (rootWindow.stopwatch.elapsedMs > 0 ? I18n.tr("Resume") : I18n.tr("Start")))
                                                        : I18n.tr("Reset")
                        color: swBtn.primary ? (rootWindow.stopwatch.running ? "#11111B" : rootWindow.themeOnAccent) : rootWindow.themeFg
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsBody
                        font.bold: swBtn.primary
                    }
                    MouseArea {
                        id: swBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: swBtn.dim ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.id === "toggle") rootWindow.stopwatch.toggle();
                            else rootWindow.stopwatch.reset();
                        }
                    }
                }
            }
        }
    }
}
