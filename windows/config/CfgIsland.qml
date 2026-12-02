import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgIsland    (was CfgIsland.qml)
// Config > Island: size of the main pill, and the song change animation (speed + fade).
// ---------------------------------------------------------------------
Row {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.cfgStrip.bottom
    anchors.topMargin: 10
    anchors.left: parent.left
    anchors.right: parent.right
    height: hub.cfgPagesArea.height - 12
    spacing: 16
    visible: rootWindow.cfgSub === "island"

    // ---------------- left: main pill ----------------
    Column {
        width: 340
        spacing: 12

        Text {
            text: I18n.tr("MAIN PILL")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsBody
            font.bold: true
        }
        Repeater {
            model: rootWindow.islandPillModel
            delegate: hub.fxSliderComp
        }
        // live preview of the pill (real size)
        Item {
            width: 340
            height: 76
            Rectangle {
                anchors.centerIn: parent
                width: rootWindow.pillWidth
                height: rootWindow.pillHeight
                radius: height / 2
                color: rootWindow.themeBg
                border.width: 1
                border.color: rootWindow.themeBorder
                Text {
                    anchors.centerIn: parent
                    text: rootWindow.currentTimeText
                    color: rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsTitle
                    font.weight: Font.Medium
                }
            }
        }
        Row {
            spacing: 10
            Rectangle {
                width: 150
                height: 32
                radius: 10
                color: bmReset.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    anchors.centerIn: parent
                    text: I18n.tr("Reset size")
                    color: rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                }
                MouseArea {
                    id: bmReset
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.fxSet("pillw", 100); rootWindow.fxSet("pillh", 34); }
                }
            }
        }
        Text {
            width: 340
            wrapMode: Text.Wrap
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
            text: I18n.tr("Width and height of the small pill at the top of the screen. The expanded layouts, launcher and control center keep their own sizes.")
        }
    }

    // ---------------- right: song change animation ----------------
    Column {
        width: 340
        spacing: 12

        Text {
            text: I18n.tr("SONG CHANGE ANIMATION")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsBody
            font.bold: true
        }
        Repeater {
            model: rootWindow.trackAnimModel
            delegate: hub.fxSliderComp
        }
        Item {
            width: 340
            height: 26
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Fade while sliding")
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
                color: rootWindow.trackAnimFade ? rootWindow.themeAccent : rootWindow.themeAltBg
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    anchors.centerIn: parent
                    text: rootWindow.trackAnimFade ? I18n.tr("On") : I18n.tr("Off")
                    color: rootWindow.trackAnimFade ? rootWindow.themeOnAccent : rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: 11
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.trackAnimFade = !rootWindow.trackAnimFade; rootWindow.saveSettings(); }
                }
            }
        }
        Row {
            spacing: 10
            Rectangle {
                width: 165
                height: 32
                radius: 10
                color: bmPrev.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    anchors.centerIn: parent
                    text: "\u25C0  " + I18n.tr("Preview previous")
                    color: rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                }
                MouseArea {
                    id: bmPrev
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.previewTrackAnim(-1); }
                }
            }
            Rectangle {
                width: 165
                height: 32
                radius: 10
                color: bmNext.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    anchors.centerIn: parent
                    text: I18n.tr("Preview next") + "  \u25B6"
                    color: rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                }
                MouseArea {
                    id: bmNext
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.previewTrackAnim(1); }
                }
            }
        }
        Text {
            width: 340
            wrapMode: Text.Wrap
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
            text: I18n.tr("Applies to the expanded island and the desktop music widget. Next song: the new title slides in towards the right, previous song: towards the left. Open the expanded island (or the widget) and press a preview button to see it.")
        }
    }
}
