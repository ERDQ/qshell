import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgAuto    (was CfgAuto.qml)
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
    visible: rootWindow.cfgSub === "auto"

    // ---- left: what follows the wallpaper ----
    Column {
        width: 340
        spacing: 10

        Text {
            text: I18n.tr("WALLPAPER COLORS")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            font.letterSpacing: (2) + rootWindow.fontSpacing
        }

        Grid {
            columns: 2
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: rootWindow.colorModes
                delegate: Rectangle {
                    id: modeCard
                    width: 166
                    height: 54
                    radius: rootWindow.radiusM
                    property bool sel: rootWindow.colorMode === index
                    color: sel ? rootWindow.themeAccent : (modeMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(150) } }
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 20
                        spacing: 3
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: I18n.tr(modelData.t)
                            color: modeCard.sel ? rootWindow.themeOnAccent : rootWindow.themeFg
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsBody
                            font.bold: true
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: I18n.tr(modelData.s)
                            color: modeCard.sel ? rootWindow.themeOnAccent : rootWindow.themeMuted
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsSmall
                        }
                    }
                    MouseArea {
                        id: modeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rootWindow.setColorMode(index)
                    }
                }
            }
        }

        // >>> aula
        // ---- Aula F75 Max keyboard: where its color comes from (only when Config > Extras > keyboard is on) ----
        Column {
            visible: rootWindow.kbEnabled
            width: parent.width
            spacing: 10
            Text {
                text: I18n.tr("KEYBOARD COLORS")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont
                font.pixelSize: rootWindow.fsBody
                font.bold: true
                font.letterSpacing: (2) + rootWindow.fontSpacing
            }
            Row {
                spacing: 8
                Repeater {
                    model: rootWindow.kbColorModes
                    delegate: Rectangle {
                        id: kbAutoCard
                        width: 108
                        height: 38
                        radius: rootWindow.radiusM
                        property bool sel: rootWindow.kbColorMode === index
                        color: sel ? rootWindow.themeAccent : (kbAutoMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                        Behavior on color { ColorAnimation { duration: rootWindow.ui(150) } }
                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: I18n.tr(modelData.t)
                            color: kbAutoCard.sel ? rootWindow.themeOnAccent : rootWindow.themeFg
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsSmall
                            font.bold: true
                        }
                        MouseArea {
                            id: kbAutoMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: rootWindow.setKbColorMode(index)
                        }
                    }
                }
            }

            Text {
                width: 340
                wrapMode: Text.Wrap
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
                text: rootWindow.wpColor === ""
                      ? I18n.tr("No wallpaper color yet. Apply a wallpaper in the picker.")
                      : I18n.tr("Taken from the wallpaper you apply in the picker. Picking by hand turns it back to manual.")
            }
        }
        // <<< aula
    }

    // ---- right: background tint + preview ----
    Column {
        width: 340
        spacing: 8

        Text {
            text: I18n.tr("BACKGROUND TINT")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            font.letterSpacing: (2) + rootWindow.fontSpacing
            height: 26
            verticalAlignment: Text.AlignVCenter
        }

        Repeater {
            model: rootWindow.fxBgModel
            delegate: hub.fxSliderComp
        }

        Rectangle {
            width: 340
            height: 92
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg
            Row {
                anchors.centerIn: parent
                spacing: 34
                Column {
                    spacing: 6
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40
                        height: 40
                        radius: 20
                        color: rootWindow.wpColor !== "" ? rootWindow.wpColor : rootWindow.themeBorder
                        border.width: 1
                        border.color: rootWindow.themeBorder
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.tr("Wallpaper")
                        color: rootWindow.themeMuted
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                    }
                }
                Column {
                    spacing: 6
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40
                        height: 40
                        radius: 20
                        color: rootWindow.themeAccent
                        border.width: 1
                        border.color: rootWindow.themeBorder
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.tr("Accent")
                        color: rootWindow.themeMuted
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                    }
                }
                Column {
                    spacing: 6
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40
                        height: 40
                        radius: 20
                        color: rootWindow.themeBg
                        border.width: 1
                        border.color: rootWindow.themeBorder
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.tr("Background")
                        color: rootWindow.themeMuted
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                    }
                }
            }
        }

        Rectangle {
            width: 340
            height: 34
            radius: rootWindow.radiusM
            property bool on: rootWindow.borderSync
            color: on ? rootWindow.themeAccent : (borderSyncMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
            Text {
                anchors.centerIn: parent
                text: I18n.tr("Window borders follow the color: ") + (parent.on ? I18n.tr("On") : I18n.tr("Off"))
                color: parent.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
                font.bold: parent.on
            }
            MouseArea {
                id: borderSyncMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: rootWindow.setBorderSync(!rootWindow.borderSync)
            }
        }
    }
}
