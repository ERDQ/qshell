import QtQuick
import qs.data

// ---------------------------------------------------------------------
// CcServerPage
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
                color: rootWindow.server.srvState === "up" ? "#A6E3A1" : (rootWindow.server.srvState === "down" ? "#F38BA8" : rootWindow.themeMuted)
                Behavior on color { ColorAnimation { duration: rootWindow.ui(200) } }
            }
            Column {
                anchors.left: srvDot.right
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                    text: rootWindow.server.srvTarget.trim() === "local" ? I18n.tr("This machine") : I18n.tr("Server")
                    color: rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsBody
                    font.bold: true
                }
                Text {
                    text: rootWindow.server.srvTarget.trim() === "" ? I18n.tr("monitoring off") : (rootWindow.server.srvTarget.trim() === "local" ? I18n.tr("podman (local)") : rootWindow.server.srvHost)
                    color: rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                }
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: rootWindow.server.srvState === "up" ? (rootWindow.server.srvPing !== "" ? rootWindow.server.srvPing + " ms" : "online") : (rootWindow.server.srvState === "down" ? I18n.tr("OFFLINE") : "...")
                color: rootWindow.server.srvState === "up" ? "#A6E3A1" : (rootWindow.server.srvState === "down" ? "#F38BA8" : rootWindow.themeMuted)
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
                visible: rootWindow.server.srvContainers.length > 0 && rootWindow.server.srvError === ""
                text: rootWindow.server.srvRunning + "/" + rootWindow.server.srvContainers.length + I18n.tr(" running")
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
                visible: !rootWindow.server.srvShowList
                text: rootWindow.server.srvRawDisplay
                color: (rootWindow.server.srvError !== "" || rootWindow.server.srvState === "down") ? "#F38BA8" : rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall + 1
            }
            // container names only, red dot = not running
            Flickable {
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                visible: rootWindow.server.srvShowList
                contentWidth: width
                contentHeight: srvFlow.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                Flow {
                    id: srvFlow
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: rootWindow.server.srvContainers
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
                text: rootWindow.moodFaces[rootWindow.server.srvMoodLevel]
                color: rootWindow.moodColors[rootWindow.server.srvMoodLevel]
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
                    text: rootWindow.server.srvTemp >= 0 ? Math.round(rootWindow.server.srvTemp) + "°C" : "N/A"
                    color: rootWindow.server.srvTemp >= 80 ? "#F38BA8" : (rootWindow.server.srvTemp >= 65 ? "#F9E2AF" : rootWindow.themeFg)
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: 26
                    font.bold: true
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: (rootWindow.server.srvLoad >= 0 ? I18n.tr("load") + " " + rootWindow.server.srvLoad + "%" : I18n.tr("load N/A"))
                    color: rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall + 1
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: rootWindow.moodLabels[rootWindow.server.srvMoodLevel]
                    color: rootWindow.moodColors[rootWindow.server.srvMoodLevel]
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
                text: (rootWindow.server.srvTarget.trim() === "" || rootWindow.server.srvTarget.trim() === "local") ? I18n.tr("System update") : I18n.tr("Server update")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
                font.bold: true
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: updTitle.verticalCenter
                text: rootWindow.server.updRunProc.running ? I18n.tr("updating...") : (rootWindow.server.srvUpdates === -1 ? I18n.tr("checking...")
                      : (rootWindow.server.srvUpdates === -2 ? I18n.tr("no checkupdates")
                      : (rootWindow.server.srvUpdates === -3 ? I18n.tr("check failed")
                      : (rootWindow.server.srvUpdates === 0 ? I18n.tr("up to date") : rootWindow.server.srvUpdates + " " + I18n.tr("pending")))))
                color: rootWindow.server.srvUpdates > 0 ? "#F9E2AF" : rootWindow.themeMuted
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
                    color: (rootWindow.server.updRunProc.running || rootWindow.server.updAfterCheck) ? rootWindow.themeMuted : (updRunMouse.containsMouse ? Qt.lighter(rootWindow.themeAccent, 1.12) : rootWindow.themeAccent)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                    Text {
                        anchors.centerIn: parent
                        text: rootWindow.server.updRunProc.running ? I18n.tr("Updating...") : (rootWindow.server.updAfterCheck ? I18n.tr("Checking...") : I18n.tr("Update now"))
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
                        onClicked: rootWindow.server.runSystemUpdate()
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
                text: (rootWindow.server.srvTarget.trim() === "" || rootWindow.server.srvTarget.trim() === "local") ? I18n.tr("background update, no terminal") : I18n.tr("background update on ") + rootWindow.server.srvHost + I18n.tr(" (ssh)")
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall - 1
                elide: Text.ElideRight
            }
        }
    }
}
