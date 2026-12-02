import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgColors    (was CfgColors.qml)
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
    visible: rootWindow.cfgSub === "colors"

    onVisibleChanged: { if (visible) hexInput.text = rootWindow.bgHex; }
    Component.onCompleted: { if (visible) hexInput.text = rootWindow.bgHex; }
    Connections {
        target: rootWindow
        function onBgHexChanged() { if (!hexInput.activeFocus) hexInput.text = rootWindow.bgHex; }
    }

    Flickable {
      id: ccColorsFlick
      anchors.fill: parent
      contentHeight: ccColorsCol.height
      clip: true
      boundsBehavior: Flickable.StopAtBounds

    Column {
        id: ccColorsCol
        width: ccColorsFlick.width
        spacing: 12

        Text {
            text: I18n.tr("Island background color") + (rootWindow.bgAuto ? I18n.tr("  ·  automatic from wallpaper") : "")
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }

        Grid {
            columns: 12
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: rootWindow.bgPresets
                delegate: Rectangle {
                    id: swatch
                    width: 40
                    height: 40
                    radius: 20
                    property color colorVal: modelData
                    color: colorVal
                    border.width: rootWindow.bgHex === modelData ? 2 : 1
                    border.color: rootWindow.bgHex === modelData ? rootWindow.themeAccent : (swatchMouse.containsMouse ? rootWindow.themeMuted : rootWindow.themeBorder)
                    scale: swatchMouse.containsMouse ? 1.08 : 1.0
                    Behavior on scale { NumberAnimation { duration: rootWindow.ui(150); easing.type: Easing.OutBack; easing.overshoot: 3.0 } }
                    Behavior on border.color { ColorAnimation { duration: rootWindow.ui(120) } }

                    Text {
                        anchors.centerIn: parent
                        visible: rootWindow.bgHex === modelData
                        text: "✓"
                        font.pixelSize: 15
                        font.bold: true
                        color: (swatch.colorVal.r * 0.299 + swatch.colorVal.g * 0.587 + swatch.colorVal.b * 0.114) > 0.55 ? "#11111B" : "#FFFFFF"
                    }

                    MouseArea {
                        id: swatchMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            rootWindow.bgAuto = false;
                            rootWindow.bgHex = modelData;
                            rootWindow.themeName = "";
                            hexInput.text = modelData;
                            rootWindow.saveSettings();
                        }
                    }
                }
            }
        }

        Row {
            spacing: 12
            Rectangle {
                width: 220
                height: 36
                radius: 10
                color: rootWindow.themeAltBg
                border.width: 1
                border.color: !hexInput.hexValid ? "#F38BA8" : (hexInput.activeFocus ? rootWindow.themeAccent : "transparent")

                Text {
                    id: hexLabel
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "HEX"
                    color: rootWindow.themeMuted
                    font.pixelSize: rootWindow.fsSmall + 1
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: hexInput.forceActiveFocus()
                }
                TextInput {
                    id: hexInput
                    anchors.left: hexLabel.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    color: rootWindow.themeFg
                    font.pixelSize: rootWindow.fsBody
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    maximumLength: 7
                    selectByMouse: true
                    clip: true

                    property bool hexValid: /^#?[0-9A-Fa-f]{6}$/.test(text)

                    onActiveFocusChanged: if (activeFocus) selectAll()
                    onTextChanged: {
                        var c = text.replace(/^#/, "");
                        if (!/^[0-9A-Fa-f]{6}$/.test(c)) return;
                        var n = "#" + c.toLowerCase();
                        if (n !== rootWindow.bgHex) {
                            rootWindow.bgAuto = false;
                            rootWindow.bgHex = n;
                            rootWindow.themeName = "";
                            rootWindow.saveSettings();
                        }
                    }
                    Keys.onReturnPressed: hub.ccContent.forceActiveFocus()
                    Keys.onEscapePressed: hub.ccContent.forceActiveFocus()
                }
            }
            Rectangle {
                width: 36
                height: 36
                radius: 18
                color: rootWindow.bgHex
                border.width: 1
                border.color: rootWindow.themeBorder
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Selected: ") + rootWindow.bgHex
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
        }

        // ---- Accent color ----
        Text {
            text: I18n.tr("Accent color") + (rootWindow.accentAuto ? I18n.tr("  ·  automatic from wallpaper") : (rootWindow.themeName !== "" ? I18n.tr("  ·  theme") : I18n.tr("  ·  manually selected")))
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }

        Grid {
            columns: 12
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: rootWindow.accentPresets
                delegate: Rectangle {
                    id: accSwatch
                    width: 40
                    height: 40
                    radius: 20
                    property color colorVal: modelData
                    property bool sel: !rootWindow.accentAuto && rootWindow.themeName === "" && rootWindow.accentHex === modelData
                    color: colorVal
                    border.width: sel ? 2 : 1
                    border.color: sel ? rootWindow.themeFg : (accSwMouse.containsMouse ? rootWindow.themeMuted : rootWindow.themeBorder)
                    scale: accSwMouse.containsMouse ? 1.08 : 1.0
                    Behavior on scale { NumberAnimation { duration: rootWindow.ui(150); easing.type: Easing.OutBack; easing.overshoot: 3.0 } }
                    Text {
                        anchors.centerIn: parent
                        visible: accSwatch.sel
                        text: "✓"
                        font.pixelSize: 15
                        font.bold: true
                        color: (accSwatch.colorVal.r * 0.299 + accSwatch.colorVal.g * 0.587 + accSwatch.colorVal.b * 0.114) > 0.55 ? "#11111B" : "#FFFFFF"
                    }
                    MouseArea {
                        id: accSwMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { rootWindow.setManualAccent(modelData); accHexInput.text = modelData; }
                    }
                }
            }
        }

        Row {
            spacing: 12
            Rectangle {
                width: 220
                height: 36
                radius: 10
                color: rootWindow.themeAltBg
                border.width: 1
                border.color: !accHexInput.hexValid ? "#F38BA8" : (accHexInput.activeFocus ? rootWindow.themeAccent : "transparent")

                Text {
                    id: accHexLabel
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "HEX"
                    color: rootWindow.themeMuted
                    font.pixelSize: rootWindow.fsSmall + 1
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: accHexInput.forceActiveFocus()
                }
                TextInput {
                    id: accHexInput
                    anchors.left: accHexLabel.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    color: rootWindow.themeFg
                    font.pixelSize: rootWindow.fsBody
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    maximumLength: 7
                    selectByMouse: true
                    clip: true

                    property bool hexValid: /^#?[0-9A-Fa-f]{6}$/.test(text)

                    onActiveFocusChanged: if (activeFocus) selectAll()
                    // Only react to what the user types: programmatic updates (wallpaper accent, themes)
                    // must not switch the accent to "manual".
                    onTextChanged: {
                        if (!activeFocus) return;
                        var c = text.replace(/^#/, "");
                        if (!/^[0-9A-Fa-f]{6}$/.test(c)) return;
                        var n = "#" + c.toLowerCase();
                        if (rootWindow.accentAuto || rootWindow.themeName !== "" || n !== rootWindow.accentHex)
                            rootWindow.setManualAccent(n);
                    }
                    Keys.onReturnPressed: hub.ccContent.forceActiveFocus()
                    Keys.onEscapePressed: hub.ccContent.forceActiveFocus()
                }
                // keep the field in sync with the real accent (auto / theme / swatch), unless the user is typing
                Connections {
                    target: rootWindow
                    function onThemeAccentChanged() {
                        if (!accHexInput.activeFocus) accHexInput.text = rootWindow.themeAccent.toString();
                    }
                }
                Component.onCompleted: accHexInput.text = rootWindow.themeAccent.toString()
            }
            Rectangle {
                width: 36
                height: 36
                radius: 18
                color: rootWindow.themeAccent
                border.width: 1
                border.color: rootWindow.themeBorder
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Selected: ") + rootWindow.themeAccent.toString()
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
        }
    }
    }
}
