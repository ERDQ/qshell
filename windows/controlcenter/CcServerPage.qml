import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CcServerPage    (was CcServerPage.qml)
// ---------------------------------------------------------------------
Row {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.ccStrip.bottom
    anchors.topMargin: 12
    anchors.left: parent.left
    anchors.right: parent.right
    height: 270
    spacing: 16
    visible: rootWindow.ccPage === "server"

    // ---- left: server status + containers ----
    Column {
        id: srvLeft
        width: 440
        spacing: 8

        Rectangle {
            width: parent.width
            height: 58
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg
            Rectangle {
                id: srvDot
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                radius: 7
                color: rootWindow.srvState === "up" ? "#A6E3A1" : (rootWindow.srvState === "down" ? "#F38BA8" : rootWindow.themeMuted)
                Behavior on color { ColorAnimation { duration: rootWindow.ui(200) } }
            }
            Column {
                anchors.left: srvDot.right
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                    text: rootWindow.srvTarget.trim() === "local" ? I18n.tr("This machine") : I18n.tr("Server")
                    color: rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsBody
                    font.bold: true
                }
                Text {
                    text: rootWindow.srvTarget.trim() === "" ? I18n.tr("monitoring off") : (rootWindow.srvTarget.trim() === "local" ? I18n.tr("podman (local)") : rootWindow.srvHost)
                    color: rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                }
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: rootWindow.srvState === "up" ? (rootWindow.srvPing !== "" ? rootWindow.srvPing + " ms" : "online") : (rootWindow.srvState === "down" ? I18n.tr("OFFLINE") : "...")
                color: rootWindow.srvState === "up" ? "#A6E3A1" : (rootWindow.srvState === "down" ? "#F38BA8" : rootWindow.themeMuted)
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
                font.bold: true
            }
        }

        Item {
            width: parent.width
            height: 16
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Containers")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
                font.bold: true
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: rootWindow.srvContainers.length > 0 && rootWindow.srvError === ""
                text: rootWindow.srvRunning + "/" + rootWindow.srvContainers.length + I18n.tr(" running")
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
        }

        Rectangle {
            width: parent.width
            height: 140
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg
            clip: true
            // message: offline / error text / "No containers" / "Checking..."
            Text {
                anchors.centerIn: parent
                width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 6
                elide: Text.ElideRight
                visible: !rootWindow.srvShowList
                text: rootWindow.srvRawDisplay
                color: (rootWindow.srvError !== "" || rootWindow.srvState === "down") ? "#F38BA8" : rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall + 1
            }
            // container names only, red dot = not running
            Flickable {
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                visible: rootWindow.srvShowList
                contentWidth: width
                contentHeight: srvFlow.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                Flow {
                    id: srvFlow
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: rootWindow.srvContainers
                        delegate: Rectangle {
                            height: 28
                            width: chipRow.implicitWidth + 22
                            radius: 14
                            color: rootWindow.themeSurfaceHi
                            Row {
                                id: chipRow
                                anchors.centerIn: parent
                                spacing: 7
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: modelData.state === "running" ? "#A6E3A1" : (modelData.state === "paused" ? "#F9E2AF" : "#F38BA8")
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.name
                                    color: modelData.state === "running" ? rootWindow.themeFg : "#F38BA8"
                                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                    font.pixelSize: rootWindow.fsBody
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- right: server CPU mood + system update ----
    Column {
        id: srvRight
        width: 240
        spacing: 8

        Rectangle {
            width: parent.width
            height: 136
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: rootWindow.moodFaces[rootWindow.srvMoodLevel]
                color: rootWindow.moodColors[rootWindow.srvMoodLevel]
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 38
                font.bold: true
                Behavior on color { ColorAnimation { duration: rootWindow.ui(250) } }
            }
            Column {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 100
                spacing: 3
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: "CPU"
                    color: rootWindow.themeAccent
                    font.family: rootWindow.uiFont
                    font.pixelSize: rootWindow.fsSmall
                    font.bold: true
                    font.letterSpacing: (2) + rootWindow.fontSpacing
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: rootWindow.srvTemp >= 0 ? Math.round(rootWindow.srvTemp) + "°C" : "N/A"
                    color: rootWindow.srvTemp >= 80 ? "#F38BA8" : (rootWindow.srvTemp >= 65 ? "#F9E2AF" : rootWindow.themeFg)
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: 26
                    font.bold: true
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: (rootWindow.srvLoad >= 0 ? I18n.tr("load") + " " + rootWindow.srvLoad + "%" : I18n.tr("load N/A"))
                    color: rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall + 1
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: rootWindow.moodLabels[rootWindow.srvMoodLevel]
                    color: rootWindow.moodColors[rootWindow.srvMoodLevel]
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 126
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg

            Text {
                id: updTitle
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.top: parent.top
                anchors.topMargin: 14
                text: (rootWindow.srvTarget.trim() === "" || rootWindow.srvTarget.trim() === "local") ? I18n.tr("System update") : I18n.tr("Server update")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
                font.bold: true
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: updTitle.verticalCenter
                text: rootWindow.updRunProc.running ? I18n.tr("updating...") : (rootWindow.srvUpdates === -1 ? I18n.tr("checking...")
                      : (rootWindow.srvUpdates === -2 ? I18n.tr("no checkupdates")
                      : (rootWindow.srvUpdates === -3 ? I18n.tr("check failed")
                      : (rootWindow.srvUpdates === 0 ? I18n.tr("up to date") : rootWindow.srvUpdates + " " + I18n.tr("pending")))))
                color: rootWindow.srvUpdates > 0 ? "#F9E2AF" : rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall + 1
            }
            Row {
                id: updBtns
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.top: updTitle.bottom
                anchors.topMargin: 14
                spacing: 8
                Rectangle {
                    width: updBtns.width
                    height: 38
                    radius: rootWindow.radiusM
                    color: (rootWindow.updRunProc.running || rootWindow.updAfterCheck) ? rootWindow.themeMuted : (updRunMouse.containsMouse ? Qt.lighter(rootWindow.themeAccent, 1.12) : rootWindow.themeAccent)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                    Text {
                        anchors.centerIn: parent
                        text: rootWindow.updRunProc.running ? I18n.tr("Updating...") : (rootWindow.updAfterCheck ? I18n.tr("Checking...") : I18n.tr("Update now"))
                        color: rootWindow.themeOnAccent
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall + 1
                        font.bold: true
                    }
                    MouseArea {
                        id: updRunMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rootWindow.runSystemUpdate()
                    }
                }
            }
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                text: (rootWindow.srvTarget.trim() === "" || rootWindow.srvTarget.trim() === "local") ? I18n.tr("background update, no terminal") : I18n.tr("background update on ") + rootWindow.srvHost + I18n.tr(" (ssh)")
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall - 1
                elide: Text.ElideRight
            }
        }
    }
}
