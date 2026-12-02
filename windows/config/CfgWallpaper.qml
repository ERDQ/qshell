import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgWallpaper    (was CfgWallpaper.qml)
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
    visible: rootWindow.cfgSub === "wp"

    Column {
        id: wpLeft
        width: 340
        spacing: 14

        Item {
            id: wpRadRow
            width: parent.width
            height: 38
            Text {
                anchors.left: parent.left
                anchors.top: parent.top
                text: I18n.tr("Corner sharpness")
                color: rootWindow.themeFg
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
            Text {
                anchors.right: parent.right
                anchors.top: parent.top
                text: rootWindow.wpRadius === 0 ? I18n.tr("Sharp") : rootWindow.wpRadius + " px"
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
                font.bold: true
            }
            Rectangle {
                id: wpTrack
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                height: 8
                radius: 4
                color: Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.18)
                Rectangle {
                    width: parent.width * rootWindow.wpRadius / 60
                    height: parent.height
                    radius: 4
                    color: rootWindow.themeAccent
                }
            }
            MouseArea {
                anchors.fill: wpTrack
                anchors.topMargin: -8
                anchors.bottomMargin: -6
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function setFromPos(mx) {
                    var f = Math.max(0, Math.min(1, mx / wpTrack.width));
                    rootWindow.wpRadius = Math.round(f * 60);
                    rootWindow.saveSoon.restart();
                }
                onPressed: (mouse) => setFromPos(mouse.x)
                onPositionChanged: (mouse) => { if (pressed) setFromPos(mouse.x); }
            }
        }

        Row {
            spacing: 8
            Repeater {
                model: [{ n: "Sharp", r: 0 }, { n: "Slight", r: 8 }, { n: "Soft", r: 18 }, { n: "Round", r: 36 }]
                delegate: Rectangle {
                    property bool on: rootWindow.wpRadius === modelData.r
                    width: Math.floor((wpLeft.width - 24) / 4)
                    height: 34
                    radius: rootWindow.radiusM
                    color: on ? rootWindow.themeAccent : (wpPresetMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                    Text {
                        anchors.centerIn: parent
                        text: modelData.n
                        color: parent.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                        font.bold: parent.on
                    }
                    MouseArea {
                        id: wpPresetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { rootWindow.wpRadius = modelData.r; rootWindow.saveSettings(); }
                    }
                }
            }
        }

        Text {
            text: I18n.tr("Wallpaper transition (awww)  ·  ") + (rootWindow.wallpaper.wpFollowAnim ? I18n.tr("speed follows the animation speed") : I18n.tr("own speed"))
            color: rootWindow.themeFg
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Flow {
            width: wpLeft.width
            spacing: 6
            Repeater {
                model: rootWindow.wallpaper.wpTransitionTypes
                delegate: Rectangle {
                    required property string modelData
                    property bool on: rootWindow.wallpaper.wpTransition === modelData
                    width: trText.implicitWidth + 22
                    height: 28
                    radius: rootWindow.radiusM
                    color: on ? rootWindow.themeAccent : (trMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                    Text {
                        id: trText
                        anchors.centerIn: parent
                        text: parent.modelData.charAt(0).toUpperCase() + parent.modelData.slice(1)
                        color: parent.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                        font.bold: parent.on
                    }
                    MouseArea {
                        id: trMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { rootWindow.wallpaper.wpTransition = parent.modelData; rootWindow.saveSettings(); }
                    }
                }
            }
        }

        // follow the shell's animation speed (default) or use an own speed for the awww transition
        CfgToggleRow {
            rootWindow: self.rootWindow
            width: wpLeft.width
            label: "Follow the shell's animation speed"
            checked: rootWindow.wallpaper.wpFollowAnim
            onToggled: { rootWindow.wallpaper.wpFollowAnim = !rootWindow.wallpaper.wpFollowAnim; rootWindow.saveSettings(); }
        }
        Repeater {
            model: rootWindow.wpAnimModel
            delegate: hub.fxSliderComp
        }

        CfgVideoBackend { rootWindow: self.rootWindow }

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: I18n.tr("Folder: ") + rootWindow.wallpaperDir + I18n.tr("\nImages are drawn by awww. Shows jpg, png, webp, bmp and mp4 of that folder. Pick another folder (or ~/Downloads) with w/ in the launcher. Steam workshop: w/live\nWorkshop items are applied by the wallpaper app; gif previews are only shown here")
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
    }

    // ---- right: live preview ----
    Item {
        width: 340
        height: parent.height
        Item {
            id: wpPrev
            width: 150
            height: 200
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -90
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, -0.09, 0, 0.09 * wpPrev.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }
            Rectangle {
                anchors.fill: parent
                radius: Math.min(rootWindow.wpRadius, 60)
                color: Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.22)
                border.width: 3
                border.color: rootWindow.themeAccent
                Behavior on radius { NumberAnimation { duration: rootWindow.ui(120) } }
            }
        }

    }
}
