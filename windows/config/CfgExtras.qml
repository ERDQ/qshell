import QtQuick
import qs.data

// ---------------------------------------------------------------------
// CfgExtras
// Config > Extras: matugen (wallpaper colors), lock screen, clipboard list size.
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
    visible: rootWindow.cfgSub === "extras"

    // ---------------- left: matugen ----------------
    Column {
        width: 340
        spacing: 10

        Text {
            text: I18n.tr("MATUGEN")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            height: 18
        }

        // scheme type (matugen image --type)
        Grid {
            columns: 2
            columnSpacing: 8
            rowSpacing: 6
            Repeater {
                model: rootWindow.matugenSchemes
                delegate: Rectangle {
                    id: schCard
                    required property var modelData
                    width: 166
                    height: 34
                    radius: rootWindow.radiusM
                    property bool sel: rootWindow.matugen.matugenScheme === modelData.id
                    color: sel ? rootWindow.themeAccent : (schMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(150) } }
                    Text {
                        anchors.centerIn: parent
                        text: I18n.tr(schCard.modelData.label)
                        color: schCard.sel ? rootWindow.themeOnAccent : rootWindow.themeFg
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsBody
                        font.bold: schCard.sel
                    }
                    MouseArea {
                        id: schMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rootWindow.matugen.setMatugenScheme(schCard.modelData.id)
                    }
                }
            }
        }

        // palette that matugen produced for the current wallpaper
        Row {
            spacing: 8
            Repeater {
                model: ["primary", "secondary", "tertiary", "primary_container", "surface", "error"]
                delegate: Rectangle {
                    required property string modelData
                    width: 46
                    height: 30
                    radius: 9
                    color: rootWindow.matugen.mgColor(modelData, rootWindow.themeAccent.toString())
                    border.width: 1
                    border.color: rootWindow.themeBorder
                }
            }
        }

        CfgToggleRow {
            rootWindow: self.rootWindow
            label: "Render ~/.config/matugen/config.toml templates"
            checked: rootWindow.matugen.matugenTemplates
            onToggled: rootWindow.matugen.setMatugenTemplates(!rootWindow.matugen.matugenTemplates)
        }

        CfgButton {
            rootWindow: self.rootWindow
            width: 200
            label: "Re-extract from wallpaper"
            onClicked: rootWindow.matugen.rerunMatugen()
        }

        Text {
            width: 340
            wrapMode: Text.Wrap
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
            text: I18n.tr("The accent comes from matugen's primary color of the wallpaper you apply (Config > Auto decides what follows it). The scheme type changes how colorful the palette is. The palette is also saved in ~/.cache/qs_matugen.json. Templates only run when ~/.config/matugen/config.toml exists.")
        }
    }

    // ---------------- right: lock screen, keyboard, fetch, clipboard (scrolls: it is taller than the page) ----------------
    Flickable {
        id: extrasRightFlick
        width: 340
        height: self.height
        contentWidth: width
        contentHeight: extrasRightCol.height + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds

    Column {
        id: extrasRightCol
        width: 340
        spacing: 10

        CfgToggleRow {
            rootWindow: self.rootWindow
            label: "Laptop support (battery, power profile)"
            checked: rootWindow.laptop.enabled
            onToggled: { rootWindow.laptop.enabled = !rootWindow.laptop.enabled; rootWindow.saveSettings(); }
        }

        Text {
            text: I18n.tr("SCREENSAVER")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            height: 18
        }

        CfgToggleRow {
            rootWindow: self.rootWindow
            label: "Start the screensaver when idle"
            checked: rootWindow.screenLock.lockEnabled
            onToggled: { rootWindow.screenLock.lockEnabled = !rootWindow.screenLock.lockEnabled; rootWindow.saveSettings(); }
        }

        Repeater {
            model: rootWindow.lockMinModel
            delegate: hub.fxSliderComp
        }

        CfgToggleRow {
            rootWindow: self.rootWindow
            label: "Jump to an empty workspace while the screensaver runs"
            checked: rootWindow.screenLock.lockEmptyWs
            onToggled: { rootWindow.screenLock.lockEmptyWs = !rootWindow.screenLock.lockEmptyWs; rootWindow.saveSettings(); }
        }

        CfgToggleRow {
            rootWindow: self.rootWindow
            label: "Hide the windows behind the screensaver"
            checked: rootWindow.screenLock.lockHideWindows
            onToggled: { rootWindow.screenLock.lockHideWindows = !rootWindow.screenLock.lockHideWindows; rootWindow.saveSettings(); }
        }

        Repeater {
            model: rootWindow.lockLookModel
            delegate: hub.fxSliderComp
        }

        // the fetch logo (logo only, no info) under the lock screen clock; fetch has to be installed (control center > fetch tab)
        CfgToggleRow {
            rootWindow: self.rootWindow
            label: "Show the fetch logo under the screensaver clock"
            checked: rootWindow.fetch.lockFetchOn
            onToggled: { rootWindow.fetch.lockFetchOn = !rootWindow.fetch.lockFetchOn; rootWindow.saveSettings(); }
        }

        Repeater {
            model: rootWindow.lockFetchSizeModel
            delegate: hub.fxSliderComp
        }

        Repeater {
            model: rootWindow.fetchSizeModel
            delegate: hub.fxSliderComp
        }

        Repeater {
            model: rootWindow.fetchWidgetSizeModel
            delegate: hub.fxSliderComp
        }

        // >>> aula
        // Aula F75 Max keyboard backlight (needs the aula-rgb tool in ~/.local/bin and the 2.4G dongle). Off by default: it only adds the
        // two Keyboard pages to this window, the keyboard section in Auto and the keyboard battery in the Bluetooth page.
        CfgToggleRow {
            rootWindow: self.rootWindow
            label: "Aula F75 Max keyboard RGB (needs aula-rgb)"
            checked: rootWindow.aula.kbEnabled
            onToggled: { rootWindow.aula.kbEnabled = !rootWindow.aula.kbEnabled; rootWindow.saveSettings(); }
        }
        // <<< aula

        // colour of the fetch logos
        CfgFetchColor {
            rootWindow: self.rootWindow
            label: "fetch colour: control center tab  (Default = fetch's own colours)"
            value: rootWindow.fetch.fetchColCc
            onPicked: (v) => { rootWindow.fetch.fetchColCc = v; rootWindow.saveSettings(); }
        }
        CfgFetchColor {
            rootWindow: self.rootWindow
            label: "fetch colour: screensaver  (Default = accent, follows the wallpaper)"
            value: rootWindow.fetch.fetchColLock
            onPicked: (v) => { rootWindow.fetch.fetchColLock = v; rootWindow.saveSettings(); }
        }
        CfgFetchColor {
            rootWindow: self.rootWindow
            label: "fetch colour: desktop widget  (Default = accent, follows the wallpaper)"
            value: rootWindow.fetch.fetchColWidget
            onPicked: (v) => { rootWindow.fetch.fetchColWidget = v; rootWindow.saveSettings(); }
        }

        // shading of the fetch logos (fetch --shading-mode): one choice for the control center tab, the screensaver and the desktop widget
        CfgFetchShade {
            rootWindow: self.rootWindow
            label: "fetch shading (control center, screensaver and desktop widget)"
            value: rootWindow.fetch.fetchShadeCc
            onPicked: (v) => {
                rootWindow.fetch.fetchShadeCc = v;
                rootWindow.fetch.fetchShadeLock = v;
                rootWindow.fetch.fetchShadeWidget = v;
                rootWindow.saveSettings();
            }
        }

        // frame rate of the fetch logos (less = less CPU)
        CfgFetchFps {
            rootWindow: self.rootWindow
            label: "fetch max fps: desktop widget (always on screen)"
            value: rootWindow.fetch.fetchFpsWidget
            onPicked: (v) => { rootWindow.fetch.fetchFpsWidget = v; rootWindow.saveSettings(); }
        }
        CfgFetchFps {
            rootWindow: self.rootWindow
            label: "fetch max fps: control center tab"
            value: rootWindow.fetch.fetchFpsCc
            onPicked: (v) => { rootWindow.fetch.fetchFpsCc = v; rootWindow.saveSettings(); }
        }
        CfgFetchFps {
            rootWindow: self.rootWindow
            label: "fetch max fps: screensaver"
            value: rootWindow.fetch.fetchFpsLock
            onPicked: (v) => { rootWindow.fetch.fetchFpsLock = v; rootWindow.saveSettings(); }
        }

        Text {
            text: I18n.tr("Screensaver clock font (name of an installed font, then Enter)")
            color: rootWindow.themeFg
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Rectangle {
            width: parent.width
            height: 36
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg
            border.width: 1
            border.color: lockFontIn.activeFocus ? rootWindow.themeAccent : "transparent"
            TextInput {
                id: lockFontIn
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                color: rootWindow.themeFg
                font.pixelSize: rootWindow.fsBody
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                selectByMouse: true
                clip: true
                Component.onCompleted: text = rootWindow.screenLock.lockFont
                onEditingFinished: { rootWindow.screenLock.lockFont = text.trim(); rootWindow.saveSettings(); }
            }
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            readonly property string found: rootWindow.screenLock.lockFontResolve(rootWindow.screenLock.lockFont)
            readonly property var near: rootWindow.screenLock.lockFontMatches(rootWindow.screenLock.lockFont)
            text: found !== "" ? (I18n.tr("Installed: ") + found)
                : (I18n.fmt("Not installed - using %1 instead.", rootWindow.screenLock.lockFontEffective())
                   + (near.length > 0 ? "  " + I18n.tr("Did you mean: ") + near.join(", ") : ""))
            color: found !== "" ? rootWindow.themeMuted : rootWindow.themeAccent
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: [ { n: "Regular", w: 400 }, { n: "Medium", w: 500 }, { n: "DemiBold", w: 600 }, { n: "Bold", w: 700 }, { n: "ExtraBold", w: 800 }, { n: "Black", w: 900 } ]
                delegate: Rectangle {
                    required property var modelData
                    property bool on: rootWindow.screenLock.lockFontWeight === modelData.w
                    width: wText.implicitWidth + 22
                    height: 28
                    radius: rootWindow.radiusM
                    color: on ? rootWindow.themeAccent : (wMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    Text {
                        id: wText
                        anchors.centerIn: parent
                        text: parent.modelData.n
                        color: parent.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                        font.bold: parent.on
                    }
                    MouseArea {
                        id: wMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { rootWindow.screenLock.lockFontWeight = parent.modelData.w; rootWindow.saveSettings(); }
                    }
                }
            }
        }

        CfgToggleRow {
            rootWindow: self.rootWindow
            label: "Do not start the screensaver while sound or video is playing"
            checked: rootWindow.screenLock.lockMediaGuard
            onToggled: { rootWindow.screenLock.lockMediaGuard = !rootWindow.screenLock.lockMediaGuard; rootWindow.saveSettings(); }
        }

        CfgButton {
            rootWindow: self.rootWindow
            width: 200
            label: "Start screensaver now"
            onClicked: { rootWindow.configVisible = false; rootWindow.screenLock.lockStart(); }
        }

        Text {
            width: 340
            wrapMode: Text.Wrap
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
            text: I18n.tr("This is a screensaver, not a security lock: there is no password, a click, a tap or any key closes it. Apps that keep the screen awake and playing media (not the Navidrome music client) hold it back. Also: Power menu > Screensaver, or  echo LOCK > $XDG_RUNTIME_DIR/qs-shell/lock_fifo  (LOCK / UNLOCK / TOGGLE; SCREENSAVER works as an alias; it is the only FIFO that is read while it runs).")
        }

        Item { width: 340; height: 6 }

        Text {
            text: I18n.tr("CLIPBOARD")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            height: 18
        }

        Repeater {
            model: rootWindow.clipCountModel
            delegate: hub.fxSliderComp
        }

        CfgButton {
            rootWindow: self.rootWindow
            width: 200
            label: "Clear history (" + rootWindow.clipboard.clipHistory.length + ")"
            onClicked: rootWindow.clipboard.clearClipHistory()
        }

        Text {
            width: 340
            wrapMode: Text.Wrap
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
            text: I18n.tr("Type  clipboard  in the launcher (add a word to filter, e.g.  clipboard http). Enter copies the entry again. Text only, kept in memory.")
        }
    }
    }
}
