import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgKbColors    (was CfgKbColors.qml)
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.cfgStrip.bottom
    anchors.topMargin: 10
    anchors.left: parent.left
    anchors.right: parent.right
    height: hub.cfgPagesArea.height - 12
    visible: rootWindow.cfgSub === "kbcolors"

    Item {
        id: kbcHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 26

        Text {
            id: kbcTitle
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("KEYBOARD COLOR")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            font.letterSpacing: (2) + rootWindow.fontSpacing
        }
        Text {
            anchors.left: kbcTitle.right
            anchors.leftMargin: 12
            anchors.right: kbcBat.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: (rootWindow.kbColorMode === 0 ? I18n.tr("Manual color")
                  : (rootWindow.kbColorMode === 1 ? I18n.tr("Following the theme") : I18n.tr("Following the wallpaper")) + "  \u00B7  " + I18n.tr("pick a color to switch to manual"))
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Rectangle {
            id: kbcBat
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: kbcBatText.implicitWidth + 20
            height: 22
            radius: 11
            color: rootWindow.themeAltBg
            Text {
                id: kbcBatText
                anchors.centerIn: parent
                text: I18n.tr("Battery  ") + (rootWindow.kbBattery >= 0 ? rootWindow.kbBattery + "%" : "\u2013")
                color: (rootWindow.kbBattery >= 0 && rootWindow.kbBattery <= 20) ? "#F38BA8" : rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    Grid {
        id: kbcGrid
        anchors.top: kbcHeader.bottom
        anchors.topMargin: 10
        anchors.horizontalCenter: parent.horizontalCenter
        columns: 25
        columnSpacing: 3
        rowSpacing: 2
        Repeater {
            model: rootWindow.kbPalette
            delegate: Rectangle {
                id: kbcSwatch
                width: 24
                height: 16
                radius: 5
                color: modelData
                property color colorVal: Qt.color(modelData)
                property bool sel: rootWindow.kbCurrentHex === modelData
                border.width: (sel || kbcMouse.containsMouse) ? 2 : 0
                border.color: rootWindow.themeFg
                Text {
                    anchors.centerIn: parent
                    visible: kbcSwatch.sel
                    text: "\u2713"
                    font.pixelSize: 11
                    font.bold: true
                    color: (kbcSwatch.colorVal.r * 0.299 + kbcSwatch.colorVal.g * 0.587 + kbcSwatch.colorVal.b * 0.114) > 0.55 ? "#11111B" : "#FFFFFF"
                }
                MouseArea {
                    id: kbcMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rootWindow.setKbManual(modelData)
                }
            }
        }
    }

    Item {
        anchors.top: kbcGrid.bottom
        anchors.topMargin: 14
        anchors.left: kbcGrid.left
        width: kbcGrid.width
        height: 36
        Rectangle {
            id: kbcCur
            anchors.left: parent.left
            width: 36
            height: 36
            radius: 10
            color: rootWindow.kbCurrentHex !== "" ? rootWindow.kbCurrentHex : rootWindow.themeBorder
            border.width: 1
            border.color: rootWindow.themeBorder
        }
        Column {
            anchors.left: kbcCur.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                text: I18n.tr("Current color  ") + (rootWindow.kbCurrentHex !== "" ? rootWindow.kbCurrentHex.toUpperCase() : I18n.tr("none yet"))
                color: rootWindow.themeFg
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
                font.bold: true
            }
            Text {
                text: I18n.tr("250 presets  ·  sent to the keyboard as a HEX / RGB value")
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
        }
    }
}
