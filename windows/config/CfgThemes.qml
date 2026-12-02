import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgThemes    (was CfgThemes.qml)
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
    visible: rootWindow.cfgSub === "themes"

    Text {
        id: themesHint
        anchors.top: parent.top
        text: I18n.tr("Presets (background + accent). Picking a theme turns off wallpaper-based accent color.")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }

    Flickable {
        id: ccThemesFlick
        anchors.top: themesHint.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        contentHeight: themesGrid.height + 16
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Grid {
            id: themesGrid
            x: 8
            y: 8
            columns: 4
            columnSpacing: 10
            rowSpacing: 10
            Repeater {
                model: rootWindow.themePresets
                delegate: Rectangle {
                    id: themeCard
                    width: Math.floor((ccThemesFlick.width - 16 - 30) / 4)
                    height: 56
                    radius: rootWindow.radiusM
                    property bool sel: rootWindow.themeName === modelData.id
                    color: modelData.bg
                    border.width: sel ? 2 : 1
                    border.color: sel ? modelData.accent : (thMouse.containsMouse ? rootWindow.themeMuted : rootWindow.themeBorder)
                    scale: thMouse.containsMouse ? 1.04 : 1.0
                    Behavior on scale { NumberAnimation { duration: rootWindow.ui(150); easing.type: Easing.OutBack; easing.overshoot: 2.0 } }

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Text {
                            width: themeCard.width - 24 - (themeCard.sel ? 18 : 0)
                            elide: Text.ElideRight
                            text: modelData.name
                            color: modelData.accent
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsBody
                            font.bold: true
                        }
                        Row {
                            spacing: 5
                            Rectangle { width: 16; height: 16; radius: 8; color: modelData.accent }
                            Rectangle { width: 16; height: 16; radius: 8; color: Qt.lighter(modelData.bg, 1.9); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.15) }
                            Rectangle { width: 16; height: 16; radius: 8; color: Qt.darker(modelData.accent, 1.7) }
                        }
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: themeCard.sel
                        text: "✓"
                        color: modelData.accent
                        font.pixelSize: 18
                        font.bold: true
                    }
                    MouseArea {
                        id: thMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rootWindow.applyTheme(modelData)
                    }
                }
            }
        }
    }
}
