import QtQuick
import qs.data

// ---------------------------------------------------------------------
// CcMainPage
// ---------------------------------------------------------------------
Row {
    id: self
    required property var rootWindow
    required property var hub

    visible: rootWindow.ccPage === "main"
    anchors.top: hub.ccStrip.bottom
    anchors.topMargin: 12
    anchors.left: parent.left
    anchors.right: parent.right
    height: 270
    spacing: 16

    // =============== LEFT COLUMN ===============
    Column {
        id: ccLeft
        width: 340
        spacing: 12

        Grid {
            columns: 3
            spacing: 8
            Repeater {
                model: rootWindow.ccTileModel
                delegate: Rectangle {
                    id: tile
                    width: Math.floor((ccLeft.width - 16) / 3)
                    height: 60
                    radius: rootWindow.radiusM
                    property bool on: rootWindow.tiles.tileOn(modelData.id)
                    color: on ? rootWindow.themeAccent : (tileMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(150) } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text {
                            width: tile.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            text: rootWindow.tiles.tileIcon(modelData.id)
                            color: tile.on ? rootWindow.themeOnAccent : rootWindow.themeAccent
                            font.pixelSize: 17
                            font.family: rootWindow.iconFont
                        }
                        Text {
                            width: tile.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            text: rootWindow.tiles.tileLabel(modelData)
                            color: tile.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                            font.pixelSize: 10
                            font.bold: true
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            elide: Text.ElideRight
                        }
                        Text {
                            width: tile.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            text: rootWindow.tiles.tileSub(modelData.id)
                            color: tile.on ? rootWindow.themeOnAccent : rootWindow.themeMuted
                            opacity: tile.on ? 0.75 : 1.0
                            font.pixelSize: 9
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            elide: Text.ElideRight
                        }
                    }
                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        function kbAlt() { rootWindow.tiles.tileAlt(modelData.id); }        // Shift+Enter (windows/controlcenter/CcKeyboard.qml)
                        onClicked: (mouse) => {
                            if (mouse && mouse.button === Qt.RightButton) rootWindow.tiles.tileAlt(modelData.id);
                            else rootWindow.tiles.tileTap(modelData.id);
                        }
                    }
                }
            }
        }

        // ---- Volume + Brightness (icon inside the bar) ----
        Column {
            width: parent.width
            spacing: 8
            Repeater {
                model: ["volume", "brightness"]
                delegate: Rectangle {
                    id: sliderRow
                    width: ccLeft.width
                    height: 30
                    radius: 15
                    color: rootWindow.themeAltBg
                    clip: true
                    property bool isVol: modelData === "volume"
                    property int val: isVol ? rootWindow.volume.volumeValue : (parseInt(rootWindow.backlight.brightnessText) || 0)
                    property bool muted: isVol && rootWindow.volume.volumeMuted
                    property real fillW: width * val / 100

                    Rectangle {
                        width: sliderRow.fillW
                        height: parent.height
                        radius: 15
                        color: sliderRow.muted ? rootWindow.themeMuted : rootWindow.themeAccent
                        Behavior on width {
                            enabled: !sliderMouse.dragging
                            NumberAnimation { duration: rootWindow.ui(150); easing.type: Easing.OutCubic }
                        }
                    }
                    Text {
                        id: sliderIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 11
                        anchors.verticalCenter: parent.verticalCenter
                        text: sliderRow.isVol ? rootWindow.volume.volumeIcon() : "󰃠"
                        color: sliderRow.fillW > 34 ? rootWindow.themeOnAccent : rootWindow.themeAccent
                        font.pixelSize: 16
                        font.family: rootWindow.iconFont
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "%" + sliderRow.val
                        color: sliderRow.val > 92 ? rootWindow.themeOnAccent : rootWindow.themeFg
                        font.pixelSize: rootWindow.fsSmall + 1
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    }
                    // icon: pressing the volume icon mutes
                    MouseArea {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 34
                        enabled: sliderRow.isVol
                        cursorShape: sliderRow.isVol ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: rootWindow.volume.toggleMute()
                    }
                    MouseArea {
                        id: sliderMouse
                        anchors.left: parent.left
                        anchors.leftMargin: 34
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true
                        property bool dragging: false
                        // keyboard: Left / Right change the value (windows/controlcenter/CcKeyboard.qml)
                        function kbStep(d) { if (sliderRow.isVol) rootWindow.volume.changeVolume(d); else rootWindow.backlight.changeBrightness(d); }

                        function setFromPos(mx) {
                            var pct = (mx + 34) / sliderRow.width * 100;
                            if (sliderRow.isVol) rootWindow.volume.setVolume(pct);
                            else rootWindow.backlight.setBrightness(pct);
                        }
                        onPressed: (mouse) => { dragging = true; rootWindow.volume.sliderDragging = true; setFromPos(mouse.x); }
                        onPositionChanged: (mouse) => { if (dragging) setFromPos(mouse.x); }
                        onReleased: { dragging = false; rootWindow.volume.sliderDragging = false; }
                        onCanceled: { dragging = false; rootWindow.volume.sliderDragging = false; }
                        onWheel: (wheel) => {
                            var d = wheel.angleDelta.y > 0 ? 5 : -5;
                            if (sliderRow.isVol) rootWindow.volume.changeVolume(d);
                            else rootWindow.backlight.changeBrightness(d);
                        }
                    }
                }
            }
        }

        // ---- bottom row: lock / power ----
        Row {
            spacing: 8
            Repeater {
                model: [{ id: "lock", icon: "󰌾", label: "Screensaver" }, { id: "power", icon: "󰐥", label: "Power" }, { id: "rec", icon: "", label: "Record" }]
                delegate: Rectangle {
                    property bool footRec: modelData.id === "rec" && (rootWindow.recorder.active || rootWindow.recorder.stopping)
                    width: Math.floor((ccLeft.width - 16) / 3)
                    height: 38
                    radius: rootWindow.radiusM
                    color: footRec ? "#F38BA8" : (footMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Text { text: modelData.id === "rec" ? ((rootWindow.recorder.active || rootWindow.recorder.stopping) ? rootWindow.glyph(0xF04DB) : rootWindow.glyph(0xF044A)) : modelData.icon; color: footRec ? "#11111B" : (modelData.id === "rec" ? "#F38BA8" : rootWindow.themeAccent); font.family: rootWindow.iconFont; font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.id === "rec" ? rootWindow.recorder.label() : I18n.tr(modelData.label); color: footRec ? "#11111B" : rootWindow.themeFg; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall + 1; font.bold: footRec; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: footMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.id === "lock") { rootWindow.ccVisible = false; rootWindow.tiles.lockScreen(); }
                            else if (modelData.id === "power") { rootWindow.powerVisible = true; rootWindow.ccVisible = false; }
                            else rootWindow.recorder.toggle();
                        }
                    }
                }
            }
        }
    }

    // =============== RIGHT COLUMN ===============
    Column {
        id: ccRight
        width: 340
        spacing: 12

        // ---- notification header ----
        Item {
            width: parent.width
            height: 20
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Notifications") + (rootWindow.notifications.history.length > 0 ? "  " + rootWindow.notifications.history.length : "")
                color: rootWindow.themeAccent
                font.pixelSize: rootWindow.fsBody
                font.bold: true
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: rootWindow.notifications.history.length > 0
                text: I18n.tr("Clear")
                color: clearMouse.containsMouse ? rootWindow.themeAccent : rootWindow.themeMuted
                font.pixelSize: rootWindow.fsSmall
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rootWindow.notifications.clear()
                }
            }
        }

        // ---- notification list ----
        Item {
            width: parent.width
            height: 176

            Text {
                anchors.centerIn: parent
                visible: rootWindow.notifications.history.length === 0
                text: I18n.tr("No notifications")
                color: rootWindow.themeMuted
                font.pixelSize: rootWindow.fsBody
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            }

            ListView {
                anchors.fill: parent
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: rootWindow.notifications.history
                delegate: Rectangle {
                    width: ccRight.width
                    height: 44
                    radius: rootWindow.radiusM
                    color: rowMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rootWindow.notifDetail = modelData
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 22
                        radius: 2
                        color: modelData.crit ? "#F38BA8" : rootWindow.themeAccent
                    }
                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 20
                        anchors.right: parent.right
                        anchors.rightMargin: 34
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            width: parent.width
                            text: modelData.summary
                            color: rootWindow.themeFg
                            font.pixelSize: rootWindow.fsBody - 1
                            font.bold: true
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: modelData.app + "  " + modelData.time + (modelData.body !== "" ? "  ·  " + modelData.body : "")
                            color: rootWindow.themeMuted
                            font.pixelSize: rootWindow.fsSmall - 1
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            elide: Text.ElideRight
                        }
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰅖"
                        color: closeMouse.containsMouse ? rootWindow.themeAccent : rootWindow.themeMuted
                        font.pixelSize: 14
                        font.family: rootWindow.iconFont
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: rootWindow.notifications.remove(modelData.id)
                        }
                    }
                }
            }
        }

        // ---- random phrase (managed in the "Phrases" tab) ----
        Rectangle {
            id: phraseBox
            width: parent.width
            height: 50
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg

            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: 26
                radius: 2
                color: rootWindow.themeAccent
            }
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: rootWindow.phraseBook.ccPhrase !== "" ? rootWindow.phraseBook.ccPhrase : I18n.tr("Add your own phrases in the Phrases tab")
                color: rootWindow.phraseBook.ccPhrase !== "" ? rootWindow.themeFg : rootWindow.themeMuted
                font.pixelSize: rootWindow.fsBody
                font.italic: rootWindow.phraseBook.ccPhrase !== ""
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
    }
}
