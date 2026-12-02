import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// NavidromeTab    (was NavidromeTab.qml)
// ---------------------------------------------------------------------
Item {
    id: root

    required property var host
    required property var player

    signal releaseFocus()

    height: 270
    onVisibleChanged: if (!visible) { searchInput.focus = false; root.releaseFocus(); }

    readonly property color accent: host.themeAccent
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, 0.18)

    // ============================ LEFT: now playing ============================
    Rectangle {
        id: nowCard
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 230
        radius: root.host.radiusM
        color: root.host.themeAltBg

        ClippingRectangle {
            id: bigCover
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14
            width: 128
            height: 128
            radius: 14
            color: root.host.themeSurfaceHi

            Image {
                anchors.fill: parent
                source: root.host.ccVisible ? root.player.coverBig : ""     // released while the control center is closed
                visible: root.player.active && status === Image.Ready
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                sourceSize.width: 400
                sourceSize.height: 400
            }
            Text {
                anchors.centerIn: parent
                text: "\u266A"
                color: root.host.themeMuted
                font.pixelSize: 48
                visible: !root.player.active
            }
        }

        Text {
            id: nowTitle
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.top: bigCover.bottom
            anchors.topMargin: 8
            horizontalAlignment: Text.AlignHCenter
            text: root.player.current ? root.player.current.title : I18n.tr("Nothing playing")
            color: root.host.themeFg
            font.family: root.host.uiFont
            font.pixelSize: root.host.fsBody
            font.bold: true
            elide: Text.ElideRight
        }
        Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.top: nowTitle.bottom
            anchors.topMargin: 1
            horizontalAlignment: Text.AlignHCenter
            text: root.player.current ? root.player.current.artist : ""
            color: root.host.themeMuted
            font.family: root.host.uiFont
            font.pixelSize: root.host.fsSmall + 1
            elide: Text.ElideRight
        }

        // ---- seek bar ----
        Item {
            id: seekRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            y: 196
            height: 16

            Text {
                id: posLbl
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.player.fmt(root.player.pos)
                color: root.host.themeMuted
                font.family: root.host.uiFont
                font.pixelSize: root.host.fsSmall
            }
            Text {
                id: remLbl
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "-" + root.player.fmt(root.player.remainSec)
                color: root.host.themeMuted
                font.family: root.host.uiFont
                font.pixelSize: root.host.fsSmall
            }
            Rectangle {
                id: seekTrack
                anchors.left: posLbl.right
                anchors.leftMargin: 8
                anchors.right: remLbl.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                height: 4
                radius: 2
                color: root.accentSoft
                Rectangle {
                    width: parent.width * root.player.progress
                    height: parent.height
                    radius: 2
                    color: root.accent
                    Behavior on width { NumberAnimation { duration: root.host.ui(900); easing.type: Easing.Linear } }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.topMargin: -7
                    anchors.bottomMargin: -7
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => root.player.seekFrac(mouse.x / seekTrack.width)
                }
            }
        }

        // ---- transport buttons ----
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 220
            height: 38
            spacing: 10

            Item {
                width: 30; height: 38
                Rectangle {
                    anchors.centerIn: parent
                    width: 30; height: 30; radius: 15
                    color: rpMouse.containsMouse ? root.host.themeSurfaceHi : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: root.player.repeatMode === "one" ? "\uDB81\uDC58" : (root.player.repeatMode === "all" ? "\uDB81\uDC56" : "\uDB81\uDC57")
                        color: root.player.repeatMode === "off" ? root.host.themeMuted : root.accent
                        font.family: root.host.iconFont
                        font.pixelSize: 18
                    }
                    MouseArea {
                        id: rpMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.player.cycleRepeat()
                    }
                }
            }
            Item {
                width: 30; height: 38
                Rectangle {
                    anchors.centerIn: parent
                    width: 30; height: 30; radius: 15
                    color: pvMouse.containsMouse ? root.host.themeSurfaceHi : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "\uDB81\uDCAE"
                        color: root.accent
                        font.family: root.host.iconFont
                        font.pixelSize: 18
                    }
                    MouseArea {
                        id: pvMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.player.prev()
                    }
                }
            }
            Rectangle {
                width: 38; height: 38; radius: 19
                color: root.accent
                Text {
                    anchors.centerIn: parent
                    text: root.player.playing ? "\uDB80\uDFE4" : "\uDB81\uDC0A"
                    color: root.host.themeOnAccent
                    font.family: root.host.iconFont
                    font.pixelSize: 20
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.togglePause()
                }
            }
            Item {
                width: 30; height: 38
                Rectangle {
                    anchors.centerIn: parent
                    width: 30; height: 30; radius: 15
                    color: nxMouse.containsMouse ? root.host.themeSurfaceHi : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "\uDB81\uDCAD"
                        color: root.accent
                        font.family: root.host.iconFont
                        font.pixelSize: 18
                    }
                    MouseArea {
                        id: nxMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.player.next()
                    }
                }
            }
            Item { width: 30; height: 38 }
        }
    }

    // ============================ RIGHT: browse ============================
    Item {
        id: browse
        anchors.left: nowCard.right
        anchors.leftMargin: 14
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        // ---- search bar ----
        Item {
            id: searchRow
            anchors.left: parent.left
            anchors.right: parent.right
            height: 26

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 24
                radius: 8
                color: root.host.themeAltBg
                border.width: 1
                border.color: searchInput.activeFocus ? root.accent : "transparent"

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: searchInput.forceActiveFocus()
                }
                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.host.themeFg
                    font.family: root.host.uiFont
                    font.pixelSize: root.host.fsSmall + 1
                    selectByMouse: true
                    clip: true
                    onTextChanged: {
                        if (!activeFocus && text === "") return;
                        if (text.trim() === "") {
                            searchTimer.stop();
                            root.player.items = []; // Arama silindiğinde eski listeyi anında temizle
                            root.player.loadSection("folders");
                        } else {
                            searchTimer.restart();
                        }
                    }
                    Timer {
                        id: searchTimer
                        interval: 350
                        repeat: false
                        onTriggered: root.player.search(searchInput.text.trim())
                    }
                    Keys.onReturnPressed: { searchTimer.stop(); if (text.trim() !== "") root.player.search(text.trim()); root.releaseFocus(); }
                    Keys.onEscapePressed: { searchTimer.stop(); text = ""; root.player.items = []; root.player.loadSection("folders"); root.releaseFocus(); }
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: I18n.tr("Search…")
                        color: root.host.themeMuted
                        font.family: root.host.uiFont
                        font.pixelSize: root.host.fsSmall + 1
                        visible: searchInput.text === "" && !searchInput.activeFocus
                    }
                }
            }
        }

        // ---- header: back / title / play all ----
        Item {
            id: headRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: searchRow.bottom
            anchors.topMargin: 6
            height: 24

            Rectangle {
                id: backBtn
                visible: root.player.canBack
                width: visible ? 24 : 0
                height: 24
                radius: 8
                color: backMouse.containsMouse ? root.host.themeSurfaceHi : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "\uDB80\uDC4D"
                    color: root.accent
                    font.family: root.host.iconFont
                    font.pixelSize: 16
                }
                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.back()
                }
            }
            Text {
                anchors.left: backBtn.right
                anchors.leftMargin: root.player.canBack ? 6 : 2
                anchors.right: playAllBtn.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: root.player.title
                color: root.host.themeMuted
                font.family: root.host.uiFont
                font.pixelSize: root.host.fsSmall + 1
                font.bold: true
                elide: Text.ElideRight
            }
            Rectangle {
                id: playAllBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.player.itemsAreSongs
                width: visible ? playAllLbl.implicitWidth + 20 : 0
                height: 22
                radius: 8
                color: paMouse.containsMouse ? root.host.themeSurfaceHi : root.host.themeAltBg
                border.width: 1
                border.color: root.accent
                Text {
                    id: playAllLbl
                    anchors.centerIn: parent
                    text: I18n.tr("Play all")
                    color: root.accent
                    font.family: root.host.uiFont
                    font.pixelSize: root.host.fsSmall
                    font.bold: true
                }
                MouseArea {
                    id: paMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.playAll()
                }
            }
        }

        // ---- list ----
        ListView {
            id: list
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: headRow.bottom
            anchors.topMargin: 6
            anchors.bottom: parent.bottom
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.player.items
            spacing: 2

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool isCurrent: modelData.kind === "song" && root.player.current !== null && root.player.current.id === modelData.id
                width: list.width
                height: 40
                radius: 10
                color: rowMouse.containsMouse ? root.host.themeSurfaceHi : (isCurrent ? root.accentSoft : "transparent")

                ClippingRectangle {
                    id: thumb
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 7
                    color: root.host.themeAltBg
                    Image {
                        anchors.fill: parent
                        source: (root.host.ccVisible && row.modelData.cover !== "") ? root.player.coverUrl(row.modelData.cover, 80) : ""   // released while the control center is closed
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 80
                        sourceSize.height: 80
                        visible: status === Image.Ready
                    }
                    Text {
                        anchors.centerIn: parent
                        text: row.modelData.kind === "artist" ? "\uDB80\uDC4B" : "\u266A"
                        color: root.host.themeMuted
                        font.family: root.host.iconFont
                        font.pixelSize: 14
                        visible: row.modelData.cover === ""
                    }
                }

                Text {
                    id: durText
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.kind === "song" ? root.player.fmt(row.modelData.duration) : (row.modelData.kind === "artist" || row.modelData.kind === "album" ? "\u203A" : "")
                    color: root.host.themeMuted
                    font.family: root.host.uiFont
                    font.pixelSize: root.host.fsSmall
                }
                Column {
                    anchors.left: thumb.right
                    anchors.leftMargin: 9
                    anchors.right: durText.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        width: parent.width
                        text: row.modelData.title
                        color: row.isCurrent ? root.accent : root.host.themeFg
                        font.family: root.host.uiFont
                        font.pixelSize: root.host.fsBody - 1
                        font.bold: row.isCurrent
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: row.modelData.sub
                        color: root.host.themeMuted
                        font.family: root.host.uiFont
                        font.pixelSize: root.host.fsSmall - 1
                        elide: Text.ElideRight
                        visible: row.modelData.sub !== ""
                    }
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.openRow(row.index)
                }
            }

            Text {
                anchors.centerIn: parent
                width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: root.player.items.length === 0
                text: root.player.loading ? I18n.tr("Loading…") : (root.player.error !== "" ? root.player.error : I18n.tr("Nothing is here"))
                color: root.player.error !== "" && !root.player.loading ? "#f38ba8" : root.host.themeMuted
                font.family: root.host.uiFont
                font.pixelSize: root.host.fsBody
            }
        }
    }
}
