import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.data
import qs.widgets

// =========================================================================
//  Overlays.qml - full screen / picker windows (created in shell.qml as Overlays.<Name>):
//  the video wallpaper window, the wallpaper picker, the clipboard picker and the screensaver (lock screen).
//  Components in this file:
//   WallpaperWindow
//   WallpaperPicker
//   ClipboardPicker
//   LockScreen
// =========================================================================
QtObject {
    // namespace only: this file is never instantiated itself, its components are used as Overlays.<Name>

    // =========================================================================
    //  COMPONENTS OF THIS FILE (inline components, declared below)
    // =========================================================================
    // ---------------------------------------------------------------------
    // WallpaperWindow - mp4 (video) wallpaper window.
    // =====================================================================
    //  [28] VIDEO WALLPAPER WINDOW
    //       Image wallpapers are NOT drawn by Quickshell any more: awww (the renamed swww) does it, a tiny daemon with about
    //       2.5 MB of memory (Core.qml > Core13WallpaperPickerBackend: awwwSet, scripts/wallpaper-awww.sh). Before, a full screen Qt window held the
    //       decoded picture (and the previous one) in memory all the time.
    //       (With mpvpaper installed the video is played by that program instead, see Core.qml > Core13WallpaperPickerBackend; this window is then never created.)
    //       This window only exists while an mp4 wallpaper is applied and the built-in player is used: it shows the still frame first, then the video
    //       (VideoWallpaper.qml, loaded lazily so the shell still starts without Qt Multimedia). Otherwise it is not mapped at all.
    // =====================================================================
    // ---------------------------------------------------------------------
    component WallpaperWindow: Variants {
        id: vroot
        required property var rootWindow
        model: rootWindow.wallpaper.videoBuiltin ? rootWindow.screenModel : []     // no window at all unless the built-in player is in use
        delegate: Component {
            PanelWindow {
                id: wallWin
                required property var modelData
                screen: modelData
                visible: rootWindow.wallpaper.videoBuiltin
                WlrLayershell.namespace: "qs-wallpaper"
                WlrLayershell.layer: WlrLayershell.Background
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }
                color: "#000000"

                // the still frame of the video (until the video plays)
                Image {
                    anchors.fill: parent
                    source: rootWindow.wallpaper.wallpaperStill !== "" ? rootWindow.fileUrl(rootWindow.wallpaper.wallpaperStill) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(wallWin.width, wallWin.height)
                }

                Loader {
                    id: vidLoader
                    anchors.fill: parent
                    active: wallWin.visible
                    source: "VideoWallpaper.qml"
                    onStatusChanged: if (status === Loader.Error) rootWindow.wallpaper.videoWallpaperFailed()
                    onLoaded: {
                        item.source = Qt.binding(function() { return rootWindow.fileUrl(rootWindow.wallpaperImage); });
                        item.hold = Qt.binding(function() { return rootWindow.fullscreenActive || rootWindow.screenLock.lockActive || rootWindow.screenLock.lockUiUp; });
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // WallpaperPicker - Wallpaper picker overlay.
    // =====================================================================
    //  [29] WALLPAPER PICKER WINDOW
    //       Slanted strips in the center of the screen.
    // =====================================================================
    // ---------------------------------------------------------------------
    component WallpaperPicker: Variants {
        id: vroot
        required property var rootWindow
        // the picker windows exist only while the picker is open: closing it destroys them and frees their cards, textures and images
        model: rootWindow.wallpaperPickerVisible ? Quickshell.screens : []
        delegate: Component {
            PanelWindow {
                id: wpWin
                required property var modelData
                screen: modelData
                visible: rootWindow.wallpaperPickerVisible
                WlrLayershell.namespace: "qs-wallpaper-picker"
                WlrLayershell.layer: WlrLayershell.Overlay
                WlrLayershell.keyboardFocus: WlrLayershell.Exclusive
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }
                color: "transparent"

                readonly property real selW: Math.min(width * 0.44, 940)
                readonly property real cardH: Math.round(selW * 0.56)
                readonly property real sliceW: Math.round(cardH * 0.26)
                readonly property real skewK: 0.09

                // Dim the background; click the empty area to close
                Rectangle {
                    anchors.fill: parent
                    color: "#000000"
                    opacity: 0.55
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: rootWindow.wallpaperPickerVisible = false
                }

                Text {
                    anchors.centerIn: parent
                    visible: rootWindow.wpShown.length === 0
                    text: rootWindow.wallpaper.getWorkshopFoldersProc.running ? I18n.tr("Preparing previews…") : (rootWindow.wpSourceFilter === "Workshop" ? I18n.tr("No Steam workshop wallpapers found.\n(~/.local/share/Steam/steamapps/workshop/content/431960)") : I18n.tr("No wallpapers found.\nLooked in: ") + rootWindow.wallpaperDir + I18n.tr(", ~/Downloads and the Steam workshop"))
                    horizontalAlignment: Text.AlignHCenter
                    color: rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsTitle
                }

                // Scrolling is driven by a single continuous "pos" value: strip widths and
                // positions are computed from it, so there's no jumping / protrusion during transitions.
                Item {
                    id: wpList
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: wpWin.cardH + 40
                    focus: true

                    property int currentIndex: 0
                    property real pos: 0
                    readonly property int count: rootWindow.wpShown.length
                    readonly property real gap: 6
                    readonly property real stepA: (wpWin.selW + wpWin.sliceW) / 2 + gap

                    onCurrentIndexChanged: {
                        posAnim.stop();
                        posAnim.to = currentIndex;
                        posAnim.start();
                    }
                    NumberAnimation {
                        id: posAnim
                        target: wpList
                        property: "pos"
                        duration: rootWindow.ui(260)
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.7
                    }

                    function step(n) {
                        if (count === 0) return;
                        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + n));
                    }

                    function focusCurrent() {
                        forceActiveFocus();
                        var found = 0;
                        for (var i = 0; i < rootWindow.wpShown.length; i++) {
                            if (rootWindow.wpShown[i].folderPath === rootWindow.currentWallpaper) { found = i; break; }
                        }
                        currentIndex = found;
                        posAnim.stop();
                        pos = found;
                    }

                    function applySelected() {
                        if (rootWindow.wallpaperPickerVisible && rootWindow.wpShown.length > 0 && currentIndex >= 0 && currentIndex < rootWindow.wpShown.length) {
                            var picked = rootWindow.wpShown[currentIndex];
                            if (picked.source === "Workshop") {
                                rootWindow.wallpaper.applyWorkshopWallpaper(picked.folderPath);
                            } else {
                                rootWindow.currentWallpaper = picked.folderPath;
                                rootWindow.wallpaper.applyWallpaperFile(rootWindow.currentWallpaper, picked.previewPath);
                            }
                        }
                        rootWindow.wallpaperPickerVisible = false;
                    }

                    Connections {
                        target: wpWin
                        function onVisibleChanged() { if (wpWin.visible) Qt.callLater(wpList.focusCurrent); }
                    }
                    // the window is created already visible (see model above), so there is no visibleChanged to wait for
                    Component.onCompleted: Qt.callLater(wpList.focusCurrent)
                    Connections {
                        target: rootWindow
                        function onWpShownChanged() { if (wpWin.visible) Qt.callLater(wpList.focusCurrent); }
                    }

                    Keys.onRightPressed: step(1)
                    Keys.onLeftPressed: step(-1)
                    Keys.onReturnPressed: applySelected()
                    Keys.onEnterPressed: applySelected()
                    Keys.onEscapePressed: rootWindow.wallpaperPickerVisible = false

                    property real lastWheelMs: 0
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (e) => {
                            var now = Date.now();
                            if (now - wpList.lastWheelMs < 90) return;
                            wpList.lastWheelMs = now;
                            wpList.step((e.angleDelta.y > 0 || e.angleDelta.x > 0) ? -1 : 1);
                        }
                    }

                    Repeater {
                        model: rootWindow.wpShown
                        delegate: Item {
                            id: card
                            required property var modelData
                            required property int index

                            readonly property real d: index - wpList.pos
                            readonly property real ad: Math.abs(d)
                            readonly property real near: Math.max(0, 1 - ad)
                            readonly property real cx: (d < 0 ? -1 : 1) *
                                (ad <= 1 ? wpList.stepA * ad : wpList.stepA + (ad - 1) * (wpWin.sliceW + wpList.gap))

                            width: wpWin.sliceW + (wpWin.selW - wpWin.sliceW) * near
                            height: wpWin.cardH
                            x: wpList.width / 2 + cx - width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            z: near
                            visible: ad < 12 && x < wpList.width && x + width > 0

                            // Slanted (parallelogram) strip: x' = x - k*(y - h/2)
                            Item {
                                id: skewed
                                anchors.fill: parent
                                // Rendered into a texture first, then sheared with smooth filtering: without this the long slanted
                                // edges come out as a staircase of short vertical steps. The transparent padding keeps the quad's own
                                // edge out of the picture, so the content edge is the one that gets anti-aliased.
                                layer.enabled: true
                                layer.smooth: true
                                layer.sourceRect: Qt.rect(-2, -2, width + 4, height + 4)
                                transform: Matrix4x4 {
                                    matrix: Qt.matrix4x4(1, -wpWin.skewK, 0, wpWin.skewK * skewed.height / 2,
                                                         0, 1, 0, 0,
                                                         0, 0, 1, 0,
                                                         0, 0, 0, 1)
                                }

                                ClippingRectangle {
                                    anchors.fill: parent
                                    radius: rootWindow.wpRadius
                                    color: rootWindow.themeAltBg
                                    border.width: card.near > 0.5 ? 3 : 1
                                    border.color: card.near > 0.5 ? rootWindow.themeAccent : rootWindow.themeBorder
                                    contentInsideBorder: true

                                    Image {
                                        anchors.fill: parent
                                        visible: !card.modelData.isGif
                                        source: (wpWin.visible && !card.modelData.isGif && card.ad < 9 && card.modelData.previewPath) ? rootWindow.fileUrl(card.modelData.previewPath) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        smooth: true
                                        sourceSize.height: Math.round(wpWin.cardH)
                                        opacity: 0.55 + 0.45 * card.near
                                    }
                                    // gif previews: animated on the focused card, paused (first frame) on the others
                                    AnimatedImage {
                                        anchors.fill: parent
                                        visible: card.modelData.isGif
                                        source: (wpWin.visible && card.modelData.isGif && card.ad < 5 && card.modelData.previewPath) ? rootWindow.fileUrl(card.modelData.previewPath) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        smooth: true
                                        cache: false
                                        playing: card.near > 0.5
                                        opacity: 0.55 + 0.45 * card.near
                                    }
                                    // no preview available (e.g. mp4 without ffmpeg)
                                    Text {
                                        anchors.centerIn: parent
                                        visible: card.modelData.previewPath === ""
                                        text: card.modelData.isVideo ? "\u25B6" : "?"
                                        color: rootWindow.themeMuted
                                        font.pixelSize: 36
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    // First click brings it to the center, clicking the centered card applies it
                                    onClicked: {
                                        if (card.index === wpList.currentIndex) wpList.applySelected();
                                        else wpList.currentIndex = card.index;
                                    }
                                }
                            }

                            // Info chip on the focused card (kept outside the slanted layer so the text stays upright)
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.horizontalCenterOffset: -wpWin.skewK * (wpWin.cardH / 2 - 28)
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 14
                                visible: card.near > 0.6
                                opacity: Math.max(0, (card.near - 0.6) / 0.4)
                                width: Math.min(parent.width - 40, 440)
                                height: 28
                                radius: 14
                                color: Qt.rgba(0, 0, 0, 0.62)
                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 24
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: (card.modelData.isVideo ? "\u25B6 MP4  \u00B7  " : (card.modelData.isGif ? "GIF  \u00B7  " : "")) + card.modelData.title + "  \u00B7  " + card.modelData.source
                                    color: "#FFFFFF"
                                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                    font.pixelSize: rootWindow.fsSmall
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // ClipboardPicker - Clipboard history picker overlay.
    // =====================================================================
    //  [31] CLIPBOARD PICKER WINDOW
    //       History list with filter box.
    // =====================================================================
    // echo TOGGLE_CLIP > $XDG_RUNTIME_DIR/qs-shell/clip_fifo   -> type to filter, Up/Down + Enter (or click) copies the entry.
    // ---------------------------------------------------------------------
    component ClipboardPicker: Variants {
        id: vroot
        required property var rootWindow
        // the picker windows exist only while the picker is open (closing it destroys them)
        model: rootWindow.clipboard.clipVisible ? Quickshell.screens : []
        delegate: Component {
            PanelWindow {
                id: clipWin
                required property var modelData
                screen: modelData
                visible: rootWindow.clipboard.clipVisible && (rootWindow.clipboard.clipScreen === "" || rootWindow.clipboard.clipScreen === modelData.name)
                WlrLayershell.namespace: "qs-clipboard"
                WlrLayershell.layer: WlrLayershell.Overlay
                WlrLayershell.keyboardFocus: WlrLayershell.Exclusive
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }
                color: "transparent"

                property string q: ""
                readonly property var shown: {
                    var s = clipWin.q.trim().toLowerCase();
                    var h = rootWindow.clipboard.clipHistory;
                    if (s === "") return h;
                    return h.filter(function(t) { return t.toLowerCase().indexOf(s) >= 0; });
                }

                function pick() {
                    var i = Math.max(0, clipList.currentIndex);
                    if (i < clipWin.shown.length) rootWindow.clipboard.clipSelect(clipWin.shown[i]);
                }

                function openInit() {
                    clipSearch.text = "";
                    clipWin.q = "";
                    clipList.currentIndex = 0;
                    clipOpenAnim.restart();
                    Qt.callLater(function() { clipSearch.forceActiveFocus(); });
                }
                onVisibleChanged: { if (visible) openInit(); }
                // created already visible (see model above): no visibleChanged, so start here
                Component.onCompleted: { if (visible) openInit(); }

                // dim the screen; clicking outside the panel closes it
                Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.35 }
                MouseArea { anchors.fill: parent; onClicked: rootWindow.clipboard.clipVisible = false }

                ParallelAnimation {
                    id: clipOpenAnim
                    NumberAnimation { target: clipPanel; property: "opacity"; from: 0.0; to: 1.0; duration: rootWindow.ui(160); easing.type: Easing.OutCubic }
                    NumberAnimation { target: clipPanel; property: "scale"; from: 0.96; to: 1.0; duration: rootWindow.ui(160); easing.type: Easing.OutCubic }
                }

                Rectangle {
                    id: clipPanel
                    property real listH: Math.max(44, Math.min(clipWin.shown.length * 44, 396))
                    width: 560
                    height: 12 + 44 + 8 + listH + 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.round(parent.height * 0.12)
                    radius: rootWindow.radiusL
                    color: rootWindow.themeBg
                    border.width: 1
                    border.color: rootWindow.themeBorder
                    transformOrigin: Item.Top
                    Behavior on height { NumberAnimation { duration: rootWindow.ui(150); easing.type: Easing.OutCubic } }

                    MouseArea { anchors.fill: parent }       // clicks inside the panel must not close it

                    // ---- search row ----
                    Rectangle {
                        id: clipSearchBox
                        anchors.top: parent.top
                        anchors.topMargin: 12
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        height: 44
                        radius: rootWindow.radiusM
                        color: rootWindow.themeAltBg

                        Text {
                            id: clipClearBtn
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            visible: rootWindow.clipboard.clipHistory.length > 0
                            text: I18n.tr("Clear")
                            color: clipClearMouse.containsMouse ? rootWindow.themeAccent : rootWindow.themeMuted
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsSmall
                            MouseArea {
                                id: clipClearMouse
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: rootWindow.clipboard.clipHistory = []
                            }
                        }
                        Text {
                            id: clipCount
                            anchors.right: clipClearBtn.visible ? clipClearBtn.left : parent.right
                            anchors.rightMargin: clipClearBtn.visible ? 12 : 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: clipWin.shown.length + "/" + rootWindow.clipboard.clipMax
                            color: rootWindow.themeMuted
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsSmall
                        }
                        TextInput {
                            id: clipSearch
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.right: clipCount.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            height: 36
                            color: rootWindow.themeFg
                            font.pixelSize: rootWindow.fsTitle
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            verticalAlignment: TextInput.AlignVCenter
                            selectByMouse: true
                            clip: true
                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: I18n.tr("Search clipboard…")
                                color: rootWindow.themeMuted
                                font.pixelSize: rootWindow.fsTitle
                                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                visible: clipSearch.text === ""
                            }
                            onTextChanged: { clipWin.q = text; clipList.currentIndex = 0; }
                            Keys.onUpPressed: clipList.decrementCurrentIndex()
                            Keys.onDownPressed: clipList.incrementCurrentIndex()
                            Keys.onReturnPressed: clipWin.pick()
                            Keys.onEnterPressed: clipWin.pick()
                            Keys.onEscapePressed: rootWindow.clipboard.clipVisible = false
                        }
                    }

                    // ---- entries (newest first) ----
                    ListView {
                        id: clipList
                        anchors.top: clipSearchBox.bottom
                        anchors.topMargin: 8
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        height: clipPanel.listH
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        currentIndex: 0
                        model: clipWin.shown
                        onCurrentIndexChanged: { if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain); }

                        delegate: Rectangle {
                            id: clipRow
                            property string full: modelData
                            property bool cur: clipList.currentIndex === index
                            property string preview: {
                                var s = full.replace(/\t/g, " ").split("\n");
                                for (var i = 0; i < s.length; i++) {
                                    var t = s[i].trim();
                                    if (t !== "") return t.substring(0, 160);
                                }
                                return "";
                            }
                            property string meta: {
                                var n = full.split("\n").length;
                                return full.length + " chars" + (n > 1 ? "  ·  " + n + " lines" : "");
                            }
                            width: clipList.width
                            height: 44
                            radius: rootWindow.radiusM
                            color: cur ? Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.14) : "transparent"
                            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }

                            MouseArea {
                                id: clipRowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: clipList.currentIndex = index
                                onClicked: rootWindow.clipboard.clipSelect(clipRow.full)
                            }
                            Text {
                                id: clipIdx
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                text: index + 1
                                color: rootWindow.themeMuted
                                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                font.pixelSize: rootWindow.fsSmall
                            }
                            Column {
                                anchors.left: clipIdx.right
                                anchors.leftMargin: 6
                                anchors.right: clipDel.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    width: parent.width
                                    text: clipRow.preview !== "" ? clipRow.preview : I18n.tr("(whitespace)")
                                    color: clipRow.cur ? rootWindow.themeAccent : rootWindow.themeFg
                                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                    font.pixelSize: rootWindow.fsBody
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: clipRow.meta
                                    color: rootWindow.themeMuted
                                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                    font.pixelSize: rootWindow.fsSmall - 1
                                    elide: Text.ElideRight
                                }
                            }
                            // remove a single entry (handy after copying a password)
                            Text {
                                id: clipDel
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                visible: clipRowMouse.containsMouse || clipRow.cur
                                text: rootWindow.glyph(0xF0156)
                                color: clipDelMouse.containsMouse ? rootWindow.themeAccent : rootWindow.themeMuted
                                font.family: rootWindow.iconFont
                                font.pixelSize: 14
                                MouseArea {
                                    id: clipDelMouse
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: rootWindow.clipboard.clipRemove(clipRow.full)
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: clipList
                        visible: clipWin.shown.length === 0
                        text: rootWindow.clipboard.clipHistory.length === 0 ? I18n.tr("Clipboard history is empty") : I18n.tr("No matches")
                        color: rootWindow.themeMuted
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsBody
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // LockScreen - the shell's own lock screen (replaces hyprlock).
    // =====================================================================
    //  [40] LOCK SCREEN
    //       Covers every screen while rootWindow.screenLock.lockActive is true (state + idle timer + FIFO: Core.qml > Core17LockClipboard).
    //       No password: a click, a tap or any key opens it again.
    //
    //       Two windows per screen: a background window (layer Top: wallpaper + blur) and a foreground window (layer Overlay: the clock and
    //       ALL input). The island is raised to Overlay while the lock UI is up, so the REAL pill is drawn between them (Core17: lockPillUp).
    //       With a fullscreen window the background is on Overlay (it has to cover it) and the pill is below it.
    //
    //       The pill: it opens when the lock starts (if it was hidden); the lock waits for its opening animation + 70 ms, then the clock leaves
    //       the pill and the pill closes (and stays closed while locked). On unlocking the pill opens again (animation + 70 ms), the clock goes
    //       back in, the pill returns to its normal state. Unlocking BEFORE the clock has left the pill does not open it again.
    //
    //       Opening:  the clock comes first: it flies out of the pill and grows into the big one (OutBack easing; the pill's own clock hides
    //                 in that moment, instantly). Right after it has left (blurDelayMs) the wallpaper fades in and blurs: that animation takes
    //                 one second, slow and smooth.
    //       Windows:  Config > Extras "Hide the windows behind the lock screen" (lockHideWindows). On = the wallpaper covers them (above). Off =
    //                 no wallpaper at all: the windows stay visible, a veil darkens them and, with the glass blur on, the compositor blurs them
    //                 (background-effect region, the same one the pill uses; its strength is the compositor's, not the blur slider).
    //       Closing:  the clock goes first (it starts at once, while the pill is still opening, if the pill was hidden). When it has started
    //                 to shrink back into the pill, the blur goes away quickly but smoothly (it never holds the unlock back). The pill's clock
    //                 shows again (instantly) as the big clock arrives.
    //       The two clocks (the pill's font and the lock font) never show on top of each other: the font switches early in the flight, while
    //       the clock is still tiny and next to the pill (see `swap`), and the colour morphs on its own.
    //       Digit changes use the same roll animation as the pill clock (widgets/RollingClock.qml).
    //
    //       The big clock: the font is chosen in Config > Extras (name of an installed font + weight); the digits are rendered by Qt's own text
    //       renderer and filled with a gradient (matugen tertiary -> primary) by a small shader (gradtext.frag.qsb, must sit next to this file),
    //       with a soft shadow and an accent glow.
    // =====================================================================
    // ---------------------------------------------------------------------
    component LockScreen: Variants {
        id: vroot
        required property var rootWindow
        // the screensaver windows exist only from the moment of locking until the closing animation is over (lockUiUp): the rest of the
        // time nothing of it is in memory. lockNow() sets lockUiUp BEFORE lockActive, so the windows are there to play the opening animation.
        model: rootWindow.screenLock.lockUiUp ? rootWindow.screenModel : []
        delegate: Component {
            Scope {
                id: lk
                required property var modelData

                // ---- timeline values ----
                property real bgP: 0       // opacity of the lock background (only a short fade: it starts as the sharp desktop picture)
                property real blurP: 0     // 0 = wallpaper sharp, 1 = blurred (Config > Extras: blur) - this is the visible animation
                property real clockP: 0    // 0 = small, in the pill; 1 = big, in the middle (a little above 1 while it overshoots)

                // The windows are shown by hand (not by a binding on "locked or animating"): the background is on from the lock until the
                // closing animation has really finished; the clock window only while the clock is out of the pill.
                property bool bgShown: false      // background window
                property bool fgShown: false      // foreground window (input + clock)
                property bool clockShown: false   // the clock itself (out of the pill)

                // ---- geometry shared by the pill and the clock ----
                readonly property real sh: modelData.height
                readonly property real sc: rootWindow.uiScale                                      // island scale
                readonly property real pillH: Math.round(rootWindow.pillHeight * sc)
                readonly property real pillRestY: Math.round(6 * sc)                               // top margin of the island
                readonly property real bigPx: Math.round(sh * 0.27)                                // big clock font size
                readonly property real smallPx: rootWindow.fsTitle * sc                            // clock size inside the pill
                readonly property real ratio: bigPx / Math.max(1, smallPx)
                readonly property real grow: Math.pow(ratio, clockP)                               // 1 .. ratio (geometric: grows evenly)
                readonly property real clockScale: Math.pow(ratio, clockP - 1)                     // 1/ratio .. 1 (exactly 1 at rest: sharp digits)
                readonly property bool clockSettled: clockP === 1                                  // at rest: snap to whole pixels
                // The font switch (pill font -> lock font): early in the flight, fast, while the clock is still small. Before there was a long
                // cross-fade of the two fonts (and the lock font never went below 20 %): two fonts on top of each other.
                readonly property real swap: smooth(clockP, 0.16, 0.30)
                // A blur looks like it changes evenly only when its RADIUS changes exponentially (64 px -> 32 px hardly changes the picture, 6 px -> 0
                // makes it sharp at once). blurP runs evenly in time, the blur radius follows this curve: it no longer "disappears at once".
                readonly property real blurCurve: (Math.pow(64, blurP) - 1) / 63
                readonly property int blurDelayMs: rootWindow.screenLock.lockMs(120)                          // the blur starts this long after the clock has left
                // Font + colour morph: 0 = looks exactly like the pill's clock (UI font, accent colour), 1 = the lock clock (its own font,
                // gradient). It follows the flight (clockP) in its first part, so it runs the same way when opening and when closing.
                // (If both clocks use the same font the shapes are identical and it is a pure colour change.)
                // the fetch logo under the clock: it fades in (fast, linear) when the clock has (almost) arrived and fades out the same way as
                // soon as the unlock starts (lockActive goes false) - it does not vanish from one frame to the next
                readonly property bool fetchShow: rootWindow.screenLock.lockActive && clockP >= 0.9
                readonly property real mix: {
                    var p = Math.max(0, Math.min(1, clockP));
                    var t = Math.max(0, Math.min(1, (p - 0.04) / 0.66));
                    return t * t * (3 - 2 * t);
                }
                readonly property real clockY: (pillRestY + pillH / 2) + (sh / 2 - (pillRestY + pillH / 2)) * clockP

                // colour between a and b (t = 0 .. 1)
                function mixColor(a, b, t) {
                    return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
                }
                function smooth(p, a, b) { var t = Math.max(0, Math.min(1, (p - a) / (b - a))); return t * t * (3 - 2 * t); }

                // Font of the big clock: the installed font that was typed in Config > Extras (a clean sans when there is none)
                readonly property string clockFont: {
                    return rootWindow.screenLock.lockFontEffective();
                }

                // ================= opening =================
                // 1) the wallpaper fades in and blurs right after the clock has left the pill (blurDelayMs); the animation takes ONE SECOND
                ParallelAnimation {
                    id: openBg
                    NumberAnimation { target: lk; property: "bgP"; to: 1; duration: rootWindow.screenLock.lockMs(1000); easing.type: Easing.InOutCubic }
                    NumberAnimation { target: lk; property: "blurP"; to: 1; duration: rootWindow.screenLock.lockMs(1000); easing.type: Easing.InOutSine }
                }
                // 2) the clock leaves the pill (default easing OutBack: it goes a little past the middle and settles)
                SequentialAnimation {
                    id: openClock
                    NumberAnimation {
                        target: lk; property: "clockP"; to: 1; duration: rootWindow.screenLock.lockMs(720)
                        easing.type: Easing.OutBack; easing.overshoot: Math.min(1.5, Math.max(0.8, rootWindow.animOvershoot))
                    }
                }

                // ================= closing =================
                // the clock goes back into the pill, then the pill's clock shows again
                SequentialAnimation {
                    id: closeClock
                    // OutBack here too: the clock goes a little past the pill's middle (upwards) and settles into it. The overshoot is kept
                    // smaller than when opening so it does not leave the screen at the top.
                    NumberAnimation { target: lk; property: "clockP"; to: 0; duration: rootWindow.screenLock.lockMs(720); easing.type: Easing.OutBack; easing.overshoot: Math.min(0.8, Math.max(0.5, rootWindow.animOvershoot)) }
                    ScriptAction {
                        script: {
                            // The pill's clock shows FIRST and the lock's clock goes two frames later (handInTimer): for a moment both are
                            // there, at the same place with the same font, so nothing is seen. The other way round (lock clock off, pill clock
                            // on one frame later) left a frame with NO clock = the flicker when the clock settled into the pill.
                            rootWindow.screenLock.lockPillClockOff = false;
                            handInTimer.restart();
                        }
                    }
                }
                // the blur goes away quickly (but smoothly) and the picture fades out behind it. It starts when the CLOCK starts to go back
                // (closeClockTimer), and it is over long before the clock arrives, so it never makes the unlock wait.
                ParallelAnimation {
                    id: closeBg
                    NumberAnimation { target: lk; property: "blurP"; to: 0; duration: rootWindow.screenLock.lockMs(480); easing.type: Easing.InOutSine }
                    SequentialAnimation {
                        PauseAnimation { duration: rootWindow.screenLock.lockMs(300) }
                        NumberAnimation { target: lk; property: "bgP"; to: 0; duration: rootWindow.screenLock.lockMs(320); easing.type: Easing.InOutCubic }
                    }
                    // The full-screen background window goes as soon as its own animation is over; it does not stay mapped (empty) until the
                    // clock has landed. In a recording of the closing the whole screen got ~20 % darker for ~25 frames right after the
                    // background had faded out and before the windows went: a full-screen layer that is mapped but shows nothing.
                    onFinished: { lk.bgDone = true; if (!rootWindow.screenLock.lockActive) lk.bgShown = false; lk.maybeFinish(); }
                }
                // The clock goes back (it does not wait for the pill to be fully open: the flight takes longer than the pill's opening),
                // and the blur goes away together with it.
                Timer { id: closeClockTimer; repeat: false; onTriggered: { closeClock.restart(); closeBg.restart(); } }
                property bool bgDone: false
                property bool clockDone: false
                // everything is over: only now the windows go (a new lock stops the closing before that)
                function maybeFinish() {
                    if (!bgDone || !clockDone || rootWindow.screenLock.lockActive) return;
                    bgP = 0; blurP = 0; clockP = 0;
                    clockShown = false; fgShown = false; bgShown = false;
                    rootWindow.screenLock.lockUiUp = false;
                    rootWindow.screenLock.lockPillClockOff = false;
                    rootWindow.screenLock.lockPillForce = false;
                }

                // ---- opening is driven by this timer: the wallpaper picture has to be loaded, and the pill has to be open ----
                property int waited: 0
                property int sinceClock: 0          // ms since the clock left the pill (the blur waits blurDelayMs)
                property int pillWaitMs: 0
                property bool bgStarted: false
                property bool clockStarted: false
                Timer {
                    id: openTimer
                    interval: 15
                    repeat: true
                    onTriggered: {
                        lk.waited += interval;
                        // 1) the CLOCK first: when the pill is open (opening animation + 30 ms, 0 if it was already open); at least 150 ms: the
                        //    island has been raised to the Overlay layer and the clock layers have been rendered once (warm-up, see bigBox)
                        //    before the animation starts. It does not wait for the wallpaper picture any more.
                        if (!lk.clockStarted && lk.waited >= Math.max(150, lk.pillWaitMs)) {
                            lk.clockStarted = true;
                            rootWindow.screenLock.lockPillClockOff = true;   // the pill's clock hides first ...
                            handOutTimer.restart();                // ... and this clock shows a moment later (see below)
                            pillReleaseTimer.restart();
                        }
                        // 2) the blur: blurDelayMs after the clock has left (and when the wallpaper picture is loaded, at most 800 ms later)
                        if (lk.clockStarted && !lk.bgStarted) {
                            lk.sinceClock += interval;
                            var imgOk = wallImg.status !== Image.Loading;
                            if (lk.sinceClock >= lk.blurDelayMs && (imgOk || lk.sinceClock >= lk.blurDelayMs + 800)) {
                                lk.bgStarted = true;
                                openBg.restart();
                                openTimer.stop();
                            }
                        }
                    }
                }
                // one frame between the two clocks: never both at once (they are different fonts: it looked like two clocks on top of each other)
                Timer { id: handOutTimer; interval: 14; repeat: false; onTriggered: { lk.clockShown = true; openClock.restart(); } }
                Timer { id: handInTimer; interval: 34; repeat: false; onTriggered: { lk.clockShown = false; rootWindow.screenLock.lockPillForce = false; lk.clockDone = true; lk.maybeFinish(); } }
                // the pill closes a moment after the clock has left it
                Timer { id: pillReleaseTimer; interval: rootWindow.screenLock.lockMs(150); repeat: false; onTriggered: rootWindow.screenLock.lockPillForce = false }

                // The first moments after locking ignore input: the click / key that started the lock (Enter on the power menu,
                // a held key repeating, ...) must not open it again right away.
                property bool armed: false
                Timer { id: armTimer; interval: 700; repeat: false; onTriggered: lk.armed = true }
                // the foreground window is mapped a moment after the background one
                Timer { id: fgTimer; interval: 30; repeat: false; onTriggered: lk.fgShown = true }

                // the start of the opening animation (the lock has just been asked for)
                function beginOpen() {
                    closeBg.stop(); closeClock.stop(); closeClockTimer.stop(); handInTimer.stop();
                    lk.waited = 0; lk.sinceClock = 0; lk.bgStarted = false; lk.clockStarted = false;
                    // the pill was asked to open at this very moment (Core.qml: lockPillForce): wait for its animation + 30 ms,
                    // unless it is already fully open
                    lk.pillWaitMs = rootWindow.pillFrac >= 0.999 ? 0 : rootWindow.screenLock.lockPillOpenMs + 30;
                    lk.bgShown = true;                     // maps the background window (the picture starts loading)
                    fgTimer.restart();
                    armTimer.restart();
                    openTimer.restart();
                    content.forceActiveFocus();
                }

                Connections {
                    target: rootWindow.screenLock
                    function onLockActiveChanged() {
                        lk.armed = false;
                        if (rootWindow.screenLock.lockActive) {
                            lk.beginOpen();
                        } else {
                            openTimer.stop(); openBg.stop(); openClock.stop(); pillReleaseTimer.stop(); handOutTimer.stop();
                            armTimer.stop(); fgTimer.stop();
                            if (!lk.bgShown) return;
                            lk.bgDone = false;
                            if (lk.clockShown) {
                                // the clock is out: the pill opens, the clock goes back in. The clock does not wait for the pill to be
                                // open: its flight (720 ms) is longer than the pill's opening, so the pill is there when it arrives.
                                // The blur starts together with the clock (closeClockTimer).
                                lk.clockDone = false;
                                rootWindow.screenLock.lockPillForce = true;
                                var headStart = rootWindow.screenLock.lockMs(400);
                                closeClockTimer.interval = Math.max(1, rootWindow.pillFrac >= 0.999 ? 0 : rootWindow.screenLock.lockPillOpenMs - headStart);
                                closeClockTimer.restart();
                            } else {
                                // unlocked before the clock left the pill: nothing to take back, the pill is NOT opened again
                                lk.clockDone = true;
                                rootWindow.screenLock.lockPillForce = false;
                                closeBg.restart();
                            }
                        }
                    }
                }
                // a screen that is plugged in while locked: already in the final state
                Component.onCompleted: {
                    if (rootWindow.screenLock.lockActive && Date.now() - rootWindow.screenLock.lockStartMs < 2000) {
                        // the windows were just created for a lock that has just started (lockActive is already true): play the opening animation
                        armed = false;
                        beginOpen();
                    } else if (rootWindow.screenLock.lockActive) {
                        bgShown = true; fgShown = true; clockShown = true; clockStarted = true; bgStarted = true; bgP = 1; blurP = 1; clockP = 1;
                        rootWindow.screenLock.lockPillClockOff = true;
                        armTimer.start();
                    }
                }

                function unlock() {
                    if (armed && rootWindow.screenLock.lockActive) rootWindow.screenLock.lockStop();
                }

                SystemClock { id: sysClock; precision: SystemClock.Minutes }

                // ============================== 1) background window (below the island) ==============================
                PanelWindow {
                    id: bgWin
                    screen: lk.modelData
                    visible: lk.bgShown
                    WlrLayershell.namespace: "qs-lockscreen"
                    // Top: covers the windows; the island is raised above it. Overlay only with a fullscreen window (it has to cover that too).
                    WlrLayershell.layer: rootWindow.screenLock.lockBgOverlay ? WlrLayershell.Overlay : WlrLayershell.Top
                    WlrLayershell.keyboardFocus: WlrLayershell.None
                    exclusionMode: ExclusionMode.Ignore
                    anchors { top: true; bottom: true; left: true; right: true }
                    color: "transparent"

                    // windows visible behind the lock screen: the compositor blurs them (same mechanism as the pill's glass blur)
                    property var windowBlurReg: Region { item: bgRoot }
                    BackgroundEffect.blurRegion: (!rootWindow.screenLock.lockHideWindows && rootWindow.blurEnabled && rootWindow.screenLock.lockBlur > 0 && lk.blurP > 0.02) ? windowBlurReg : null

                    // The wallpaper: starts as the sharp picture that is on the desktop (nothing changes when it appears), then the
                    // blur grows (blurP). The picture is only loaded while the lock is up (no memory in between).
                    // With lockHideWindows off there is no wallpaper: only the veil below, and the compositor blurs the windows behind.
                    Item {
                        id: bgRoot
                        anchors.fill: parent
                        opacity: lk.bgP
                        clip: true
                        Rectangle { anchors.fill: parent; color: rootWindow.themeBg; visible: rootWindow.screenLock.lockHideWindows }
                        Image {
                            id: wallImg
                            anchors.fill: parent
                            visible: rootWindow.screenLock.lockHideWindows
                            source: (lk.bgShown && rootWindow.screenLock.lockHideWindows && rootWindow.screenLock.lockWallpaper !== "") ? rootWindow.fileUrl(rootWindow.screenLock.lockWallpaper) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                            sourceSize: Qt.size(bgWin.width, bgWin.height)
                            // a little larger while blurred, so the blurred edges are outside of the screen
                            scale: 1.0 + (rootWindow.screenLock.lockBlur / 100) * 0.04 * lk.blurP
                            layer.enabled: rootWindow.screenLock.lockBlur > 0
                            layer.effect: MultiEffect {
                                autoPaddingEnabled: false
                                blurEnabled: true
                                blurMax: 64
                                blur: rootWindow.screenLock.lockBlur / 100 * lk.blurCurve
                            }
                        }
                        // a light veil so the clock stays readable on bright wallpapers (grows with the blur); a bit darker when the
                        // windows stay visible behind it
                        Rectangle {
                            anchors.fill: parent
                            opacity: lk.blurP
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: rootWindow.screenLock.lockHideWindows ? "#22000000" : "#40000000" }
                                GradientStop { position: 1.0; color: rootWindow.screenLock.lockHideWindows ? "#38000000" : "#59000000" }
                            }
                        }
                    }
                }

                // ============================== 2) foreground window (above the island): input + clock ==============================
                PanelWindow {
                    id: clockWin
                    screen: lk.modelData
                    visible: lk.fgShown
                    WlrLayershell.namespace: "qs-lockclock"
                    WlrLayershell.layer: WlrLayershell.Overlay
                    WlrLayershell.keyboardFocus: rootWindow.screenLock.lockActive ? WlrLayershell.Exclusive : WlrLayershell.None
                    exclusionMode: ExclusionMode.Ignore
                    anchors { top: true; bottom: true; left: true; right: true }
                    color: "transparent"

                    Item {
                        id: content
                        anchors.fill: parent
                        focus: true
                        Keys.onPressed: (event) => { lk.unlock(); event.accepted = true; }
                        // click / tap anywhere opens it
                        MouseArea {
                            anchors.fill: parent
                            onPressed: lk.unlock()
                        }
                        TapHandler { onTapped: lk.unlock() }
                    }

                    // fetch logo (logo only, no system info) under the big clock. Runs only while the lock screen is up; it needs fetch
                    // (control center > fetch tab) and can be switched off in Config > Extras. A click on it unlocks like anywhere else.
                    FetchView {
                        id: lockFetch
                        rootWindow: vroot.rootWindow
                        fetchBin: rootWindow.fetch.fetchBinPath
                        shadeMode: rootWindow.fetch.fetchShadeOf(rootWindow.fetch.fetchShadeLock)
                        maxFps: rootWindow.fetch.fetchFpsLock
                        run: lk.fgShown && rootWindow.fetch.lockFetchOn && !fromWidget
                        visible: lk.fgShown && rootWindow.fetch.lockFetchOn
                        // 0 = where it starts, 1 = in its place. With OutBack (a little past its place, then settles). It starts where the
                        // desktop fetch widget is (same place, same logo size), if that widget is on the screen; otherwise below the screen. On
                        // unlocking it goes back the same way. It keeps running all the time, also while it moves.
                        property real slideP: lk.fetchShow ? 1 : 0
                        Behavior on slideP { NumberAnimation { id: fetchSlideAnim; duration: rootWindow.screenLock.lockMs(650); easing.type: Easing.OutBack; easing.overshoot: Math.min(1.5, Math.max(0.8, rootWindow.animOvershoot)) } }
                        readonly property real restY: Math.round(lk.sh / 2 + bigClock.height / 2 - lk.sh * 0.02)
                        readonly property real restX: Math.round((clockWin.width - width) / 2)

                        // ---- the desktop widget: where it is and how big its logo looks (same formulas as Desktop.qml > DesktopWidget) ----
                        // With a widget on this screen this view does not run its own fetch: it shows the widget's frames (mirrorOf), so it is the
                        // SAME logo that moves from the widget to here and back: no second process, no jump in the turning, nothing starts again.
                        readonly property var widgetView: rootWindow.fetch.fetchWidgetViews[lk.modelData.name] || null
                        readonly property bool fromWidget: rootWindow.fetch.lockFetchOn && rootWindow.widgets.widgetKept("fetch") && !rootWindow.widgets.widgetHidden("fetch") && widgetView !== null
                        mirrorOf: fromWidget ? widgetView : null
                        readonly property real wRatio: 14 / Math.max(1, fontPx)                  // the widget's text size (14 px) / this one
                        readonly property real wW: Math.round(width * wRatio)                    // the widget's width (forceCols x cell width)
                        readonly property real wH: forceRows * 17                                // the widget's height (forceRows x 17 px)
                        readonly property real wCx: Math.max(0, Math.min(Math.max(0, clockWin.width - wW), Math.round(clockWin.width / 2 + rootWindow.widgets.wcfg("fetch").dx - wW / 2))) + wW / 2
                        readonly property real wCy: Math.max(0, Math.min(Math.max(0, clockWin.height - wH), Math.round(clockWin.height / 2 + rootWindow.widgets.wcfg("fetch").dy - wH / 2))) + wH / 2
                        readonly property real startX: fromWidget ? wCx - width / 2 : restX
                        readonly property real startY: fromWidget ? wCy - height / 2 : clockWin.height + 24
                        // at the widget it looks exactly like the widget (same text size); in its place it gets the size of the lock setting
                        readonly property real startScale: fromWidget ? wRatio : 1
                        readonly property real restScale: fromWidget ? rootWindow.fetch.lockFetchSizePct / Math.max(1, rootWindow.fetch.fetchWidgetSizePct) : 1
                        // the lock's fetch is drawn instead of the widget until it is back in the widget's place
                        readonly property bool taken: lk.fetchShow || fetchSlideAnim.running || Math.abs(slideP) > 0.001
                        // The hand-over between this view and the widget lives in two different windows, and the compositor may show a change of
                        // one of them a frame or two before the other. So there must never be a moment where one is already gone and the other
                        // is not there yet (that was a visible flicker: the logo was missing for ~120 ms): the one that appears comes first,
                        // the one that goes follows 60 ms later. Both show the same frames at the same place, so the overlap is not seen.
                        property bool widgetHides: false                                         // the widget hides a moment AFTER this view has appeared
                        Timer { id: fetchHideHold; interval: 60; repeat: false; onTriggered: lockFetch.widgetHides = lockFetch.taken }
                        onTakenChanged: { if (taken) fetchHideHold.restart(); else { fetchHideHold.stop(); widgetHides = false; fetchShowHold.restart(); } }
                        Timer { id: fetchShowHold; interval: 60; repeat: false }                 // this view stays 60 ms after the widget is back
                        // what the widget has to do (published to the widget, see DesktopWidgetsInfo / fetchWidgetModes)
                        readonly property string widgetMode: !rootWindow.screenLock.lockUiUp ? "" : (!fromWidget ? "stop" : (widgetHides ? "taken" : "live"))
                        onWidgetModeChanged: rootWindow.fetch.setFetchWidgetMode(lk.modelData.name, widgetMode)
                        Component.onCompleted: rootWindow.fetch.setFetchWidgetMode(lk.modelData.name, widgetMode)
                        Component.onDestruction: if (typeof rootWindow.fetch.setFetchWidgetMode === "function") rootWindow.fetch.setFetchWidgetMode(lk.modelData.name, "")   // gone during a reload
                        noInfo: true
                        interactive: false
                        showHint: false
                        baseSize: 2.0
                        sizeMul: rootWindow.fetch.lockFetchSizePct / 100
                        // Default = the accent colour (follows the wallpaper); the logo is always painted in ONE colour here
                        fgColor: rootWindow.fetch.fetchColorOf(rootWindow.fetch.fetchColLock, rootWindow.themeAccent)
                        recolorLogo: true
                        fontPx: Math.max(9, Math.round(lk.sh * 0.0125))
                        cellH: fromWidget ? Math.round(fontPx * 17 / 14) : Math.round(fontPx * 1.2)     // like the widget when it shows the widget's frames
                        forceCols: 60
                        forceRows: 18
                        width: Math.round(forceCols * cellW)
                        height: forceRows * cellH
                        x: Math.round(restX + (1 - slideP) * (startX - restX))
                        y: Math.round(restY + (1 - slideP) * (startY - restY))
                        transformOrigin: Item.Center
                        scale: restScale + (startScale - restScale) * (1 - slideP)
                        // while the widget is still on the screen (not taken over yet) the widget is the one that is seen, this one only waits
                        opacity: (fromWidget && !taken && !fetchShowHold.running) ? 0 : 1
                    }

                    Item {
                        id: clockHost
                        x: Math.round(clockWin.width / 2)
                        y: lk.clockSettled ? Math.round(lk.clockY) : lk.clockY
                        width: 0
                        height: 0

                        // ======================= the big clock (new renderer) =======================
                        // Pipeline (one pass less than before, and NO mask effect):
                        //   1) RollingClock draws the digits in plain white with Qt's own text renderer (crisp, anti-aliased, hidden itself),
                        //   2) a tiny shader (gradtext.frag.qsb) multiplies that texture's ALPHA by a vertical gradient
                        //      (matugen tertiary -> primary): the edge keeps the text renderer's own smooth alpha, so nothing is jagged,
                        //   3) one layer adds the dark drop shadow, the outer layer the accent glow. `pad` leaves room for the blur.
                        // (RollingClock keeps one constant width - tabular digits - so these layers never change size.)
                        Item {
                            id: bigBox
                            readonly property int pad: Math.round(lk.sh * 0.09)
                            readonly property color cTop: rootWindow.matugen.mgColor("tertiary", rootWindow.themeAccent.toString())
                            readonly property color cBody: rootWindow.matugen.mgColor("primary", rootWindow.themeAccent.toString())
                            // whole-pixel size and position (anchors.centerIn gave half-pixel offsets = a blurry clock at rest)
                            width: Math.ceil(bigClock.width + 2 * pad)
                            height: Math.ceil(bigClock.height + 2 * pad)
                            x: -Math.round(width / 2)
                            y: -Math.round(height / 2)
                            scale: lk.clockScale
                            // Warm-up: the layers are rendered (at ~0 opacity, invisible) as soon as the window is mapped, so the shader and
                            // textures are ready BEFORE the animation starts (otherwise: a hitch on the first animation frame).
                            visible: lk.fgShown
                            opacity: lk.clockShown ? 1 : 0.003

                            // outer layer: glow in the accent color
                            Item {
                                id: glowLayer
                                anchors.fill: parent
                                layer.enabled: true
                                layer.smooth: true
                                layer.effect: MultiEffect {
                                    autoPaddingEnabled: false
                                    blurMax: 64
                                    shadowEnabled: rootWindow.screenLock.lockGlow > 0
                                    shadowColor: bigBox.cBody
                                    shadowOpacity: Math.min(1, rootWindow.screenLock.lockGlow / 100 * 0.9) * lk.mix
                                    shadowBlur: 1.0
                                    shadowScale: 1.0 + rootWindow.screenLock.lockGlow / 100 * 0.06
                                    shadowHorizontalOffset: 0
                                    shadowVerticalOffset: 0
                                }

                                // inner layer: soft dark drop shadow (it follows the alpha of the digits)
                                Item {
                                    id: shadowLayer
                                    anchors.fill: parent
                                    layer.enabled: true
                                    layer.smooth: true
                                    layer.effect: MultiEffect {
                                        autoPaddingEnabled: false
                                        blurMax: 64
                                        shadowEnabled: true
                                        shadowColor: "#000000"
                                        shadowOpacity: 0.30 * lk.mix
                                        shadowBlur: 1.0
                                        shadowHorizontalOffset: 0
                                        shadowVerticalOffset: Math.round(10 * lk.sh / 1080)
                                    }

                                    // 1) the digits: white, native text rendering. Not drawn themselves (hideSource below).
                                    RollingClock {
                                        id: bigClock
                                        rootWindow: vroot.rootWindow
                                        x: bigBox.pad
                                        y: bigBox.pad
                                        text: Qt.formatTime(sysClock.date, "HH:mm")
                                        px: Math.round(lk.bigPx)
                                        family: lk.clockFont
                                        weight: rootWindow.screenLock.lockFontWeight
                                        textColor: "#FFFFFF"
                                        nativeText: true          // real font outlines, not the distance-field texture (it made the big digits lumpy)
                                        letterSpacing: -Math.round(lk.sh * 0.002)
                                        rollMs: rootWindow.screenLock.lockMs(420)
                                    }
                                    ShaderEffectSource {
                                        id: digitSrc
                                        sourceItem: bigClock
                                        hideSource: true
                                        live: true
                                        smooth: true
                                        visible: false
                                        width: bigClock.width
                                        height: bigClock.height
                                    }

                                    // 2) gradient x digit alpha, in one shader pass
                                    ShaderEffect {
                                        id: gradFx
                                        x: bigClock.x
                                        y: bigClock.y
                                        width: bigClock.width
                                        height: bigClock.height
                                        property variant src: digitSrc
                                        // the colour morphs on its own (accent -> gradient, lk.mix), so when the font switches (lk.swap) the
                                        // digits already have the pill clock's colour: only the shape changes, nothing pops
                                        property color cTop: lk.mixColor(rootWindow.themeAccent, bigBox.cTop, lk.mix)
                                        property color cMid: lk.mixColor(rootWindow.themeAccent, Qt.lighter(bigBox.cBody, 1.25), lk.mix)
                                        property color cBottom: lk.mixColor(rootWindow.themeAccent, bigBox.cBody, lk.mix)
                                        property real midPos: 0.45
                                        // the lock font: only after the font switch. 0.004 and not 0: the shader is still rendered in the
                                        // warm-up (a scene graph node below 0.001 is skipped), but it is invisible. Before it was 0.2: a ghost
                                        // of the lock font on top of the pill's font at the start and at the end of the flight.
                                        opacity: Math.max(0.004, lk.swap)
                                        fragmentShader: Qt.resolvedUrl("../shaders/gradtext.frag.qsb")
                                    }

                                    // 3) the pill's clock: the SAME font, weight, colour and spacing as IslandWindow.qml > IslandClock (just drawn at the big
                                    //    size: at the start of the flight it is scaled down to exactly the size of the pill's clock, so the
                                    //    hand-over is invisible). It fades out while the lock clock fades in = the font / colour morph.
                                    // (a plain Text, not a RollingClock: no roll / clip / probe items that could end up with no size)
                                    Text {
                                        id: pillStyleClock
                                        text: rootWindow.currentTimeText
                                        font.family: rootWindow.uiFont
                                        font.weight: Font.Medium
                                        font.pixelSize: Math.round(lk.bigPx)
                                        renderType: Text.NativeRendering
                                        font.letterSpacing: rootWindow.fontSpacing * lk.ratio
                                        color: rootWindow.themeAccent
                                        x: bigClock.x + Math.round((bigClock.width - width) / 2)
                                        y: bigClock.y + Math.round((bigClock.height - height) / 2)
                                        opacity: 1 - lk.swap
                                        visible: lk.swap < 0.995
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
