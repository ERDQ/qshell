import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data
import qs.widgets

// =========================================================================
//  Desktop.qml - desktop widgets and the visuals they share with other windows.
//  Used as Desktop.<Name>:  DesktopWidgetsInfo / DesktopWidgetsGauges (the two widget layers, created in shell.qml),
//  FetchView (3D logo: control center, screensaver, widget), RollingClock, ShadowRings.
//  Components in this file:
//   ShadowRings
//   RollingClock
//   FetchView
//   DesktopWidget
//   NavidromeWidget
//   DesktopWidgetsInfo
//   DesktopWidgetsGauges
// =========================================================================
QtObject {
    // namespace only: this file is never instantiated itself, its components are used as Desktop.<Name>

    // ---------------------------------------------------------------------
    // DesktopWidget    (was DesktopWidget.qml)
    // Reusable desktop widget window. Put it in the same folder as shell.qml.
    //
    //  - Fixed mode  : a small window just big enough for the widget (and its right-click menu).
    //  - Movable mode: the window temporarily covers the whole screen so the widget can be dragged
    //                  anywhere. While you drag, the grab area grows to the whole window, so a fast
    //                  pointer can never "outrun" the widget. Outside the widget, input still passes through.
    //  - Right click : small menu -> Movable / Fixed / Reset position / Hide
    //
    // Position, hidden state: stored by the host (shell.qml).
    // ---------------------------------------------------------------------
    component DesktopWidget: PanelWindow {
        id: win

        required property var modelData
        property var host                      // rootWindow in shell.qml
        property string widgetId: ""
        property string layerNs: "qs-widget-" + widgetId

        // Everything declared inside <DesktopWidget> { ... } in shell.qml becomes the widget content
        default property alias content: holder.data

        readonly property var cfg: host ? host.wcfg(widgetId) : ({ dx: 0, dy: 0, movable: false })
        readonly property bool movable: cfg.movable === true
        readonly property real sw: modelData.width
        readonly property real sh: modelData.height
        readonly property int cw: Math.max(1, Math.ceil(holder.childrenRect.width))
        readonly property int ch: Math.max(1, Math.ceil(holder.childrenRect.height))
        readonly property int posLeft: Math.max(0, Math.min(Math.max(0, sw - cw), Math.round(sw / 2 + cfg.dx - cw / 2)))
        readonly property int posTop: Math.max(0, Math.min(Math.max(0, sh - ch), Math.round(sh / 2 + cfg.dy - ch / 2)))

        // the menu needs room even when the widget itself is smaller than the menu
        readonly property int menuW: 150
        readonly property int menuH: 4 * 28 + 12
        readonly property int winW: Math.max(cw, menuW)
        readonly property int winH: Math.max(ch, menuH)
        // area the menu may use (inside this window and inside the screen)
        readonly property real boundW: movable ? sw : Math.min(winW, sw - posLeft)
        readonly property real boundH: movable ? sh : Math.min(winH, sh - posTop)

        screen: modelData
        visible: !(host && host.widgetHidden(widgetId))
        WlrLayershell.namespace: win.layerNs
        WlrLayershell.layer: WlrLayershell.Bottom
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        anchors { top: true; left: true; right: win.movable; bottom: win.movable }
        margins { left: win.movable ? 0 : win.posLeft; top: win.movable ? 0 : win.posTop }
        implicitWidth: win.winW
        implicitHeight: win.winH

        // input region: the widget (the whole window while dragging) + the menu while it is open
        mask: Region {
            regions: [
                Region { item: area },
                Region {
                    x: menu.x
                    y: menu.y
                    width: menu.visible ? menu.width : 0
                    height: menu.visible ? menu.height : 0
                }
            ]
        }

        // ---- Movable <-> Fixed: the window is re-configured by the compositor, which looks glitchy.
        //      Hide the content for a moment while that happens, then fade it back in. ----
        property bool switching: false
        onMovableChanged: { switching = true; switchTimer.restart(); menuOpen = false; }
        Timer { id: switchTimer; interval: 140; repeat: false; onTriggered: win.switching = false }

        // ---- context menu state ----
        property bool menuOpen: false
        property real menuX: 0
        property real menuY: 0

        function openMenu(x, y) {
            menuX = x;
            menuY = y;
            menuOpen = true;
            menuCloseTimer.stop();
        }

        function menuAction(id) {
            menuOpen = false;
            if (id === "movable") host.setWidgetMovable(widgetId, true);
            else if (id === "fixed") host.setWidgetMovable(widgetId, false);
            else if (id === "reset") host.resetWidget(widgetId);
            else if (id === "hide") host.setWidgetHidden(widgetId, true);
        }

        // ---- the widget itself ----
        Item {
            id: holder
            // fixed mode: content sits ABOVE the drag/menu area so buttons inside a widget are clickable
            // movable mode: content is disabled so the whole widget can be dragged.
            z: 1
            enabled: !win.movable
            x: win.movable ? win.posLeft : 0
            y: win.movable ? win.posTop : 0
            width: childrenRect.width
            height: childrenRect.height
            opacity: win.switching ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: win.switching ? 0 : 160; easing.type: Easing.OutCubic } }
        }

        // frame while the widget can be moved
        Rectangle {
            visible: win.movable
            x: holder.x - 8
            y: holder.y - 8
            width: holder.width + 16
            height: holder.height + 16
            radius: 20
            color: "transparent"
            border.width: 2
            border.color: host ? host.themeAccent : "#ffffff"
            opacity: win.switching ? 0 : 0.85
            Behavior on opacity { NumberAnimation { duration: win.switching ? 0 : 160 } }
        }

        // closes the menu shortly after the pointer leaves
        Item {
            id: frame
            anchors.fill: parent
            HoverHandler {
                onHoveredChanged: {
                    if (!hovered && win.menuOpen) menuCloseTimer.restart();
                    else menuCloseTimer.stop();
                }
            }
        }
        Timer { id: menuCloseTimer; interval: 900; repeat: false; onTriggered: win.menuOpen = false }

        MouseArea {
            id: area
            // while dragging, cover the whole window: the pointer can't leave the grab area
            x: dragging ? 0 : holder.x
            y: dragging ? 0 : holder.y
            width: dragging ? win.width : holder.width
            height: dragging ? win.height : holder.height
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: win.movable ? Qt.SizeAllCursor : Qt.ArrowCursor

            property bool dragging: false
            property real gx: 0          // press position, in window coordinates
            property real gy: 0
            property real startLeft: 0   // widget position at press
            property real startTop: 0

            onPressed: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    // opens on press (not on release), so it also works with a slightly moving pointer
                    win.openMenu(mouse.x, mouse.y);
                    return;
                }
                if (win.menuOpen) win.menuOpen = false;
                if (win.movable) {
                    gx = holder.x + mouse.x;
                    gy = holder.y + mouse.y;
                    startLeft = win.posLeft;
                    startTop = win.posTop;
                    dragging = true;
                }
            }
            onPositionChanged: (mouse) => {
                if (!dragging) return;
                // dragging: this area starts at (0,0), so mouse.x / mouse.y are window coordinates
                var nl = Math.max(0, Math.min(win.sw - win.cw, startLeft + mouse.x - gx));
                var nt = Math.max(0, Math.min(win.sh - win.ch, startTop + mouse.y - gy));
                win.host.setWidgetPos(win.widgetId,
                                      Math.round(nl + win.cw / 2 - win.sw / 2),
                                      Math.round(nt + win.ch / 2 - win.sh / 2), false);
            }
            onReleased: { if (dragging) { dragging = false; win.host.saveSettings(); } }
            onCanceled: { if (dragging) { dragging = false; win.host.saveSettings(); } }
        }

        // ---- small right-click menu (kept inside the window / screen) ----
        Rectangle {
            id: menu
            visible: win.menuOpen
            z: 10
            width: win.menuW
            height: win.menuH
            x: Math.max(0, Math.min(win.boundW - width, holder.x + win.menuX))
            y: Math.max(0, Math.min(win.boundH - height, holder.y + win.menuY))
            radius: host ? host.radiusM : 12
            color: host ? host.themeBg : "#000000"
            border.width: 1
            border.color: host ? host.themeBorder : "#444444"

            Column {
                anchors.fill: parent
                anchors.margins: 6
                Repeater {
                    model: [
                        { id: "movable", label: "Movable" },
                        { id: "fixed",   label: "Fixed" },
                        { id: "reset",   label: "Reset position" },
                        { id: "hide",    label: "Hide" }
                    ]
                    delegate: Rectangle {
                        id: menuRow
                        required property var modelData
                        width: parent.width
                        height: 28
                        radius: 8
                        property bool sel: (modelData.id === "movable" && win.movable) || (modelData.id === "fixed" && !win.movable)
                        color: sel ? host.themeAccent : (rowMouse.containsMouse ? host.themeSurfaceHi : "transparent")
                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.tr(modelData.label)
                            color: menuRow.sel ? host.themeOnAccent : host.themeFg
                            font.family: host.uiFont
                            font.pixelSize: host.fsSmall + 1
                            font.bold: menuRow.sel
                        }
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.menuAction(modelData.id)
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // NavidromeWidget    (was NavidromeWidget.qml)
    // Content of the "music" desktop widget (cover, title/artist, elapsed / remaining time).
    // Used inside DesktopWidget { widgetId: "music" } in shell.qml. Click the cover = play / pause.
    // ---------------------------------------------------------------------
    component NavidromeWidget: Item {
        id: root

        required property var host       // rootWindow in shell.qml
        required property var player     // the Navidrome { } instance

        width: 380
        height: 104

        // ---- song change animation (Config > Island: speed and fade) ----
        // next song: cover and text slide in towards the RIGHT, previous song: towards the LEFT.
        property real trackFx: 1
        readonly property int tdir: root.host.trackDir
        readonly property real fadeMul: root.host.trackAnimFade ? (0.1 + 0.9 * trackFx) : 1.0
        Connections {
            target: root.host
            function onTrackChangeSeqChanged() { if (root.host.animEnabled) trackAnim.restart(); }
        }
        NumberAnimation { id: trackAnim; target: root; property: "trackFx"; from: 0; to: 1; duration: root.host.trackAnimMs; easing.type: Easing.OutCubic }

        Rectangle {
            anchors.fill: parent
            radius: root.host.radiusL
            color: Qt.rgba(root.host.themeBg.r, root.host.themeBg.g, root.host.themeBg.b, 0.62)
            border.width: 1
            border.color: root.host.themeBorder
            opacity: root.player.active ? 1.0 : 0.6
            Behavior on opacity { NumberAnimation { duration: 300 } }
        }

        // ---- cover ----
        ClippingRectangle {
            id: coverBox
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 76
            height: 76
            radius: 14
            color: root.host.themeAltBg
            transformOrigin: Item.Center
            scale: 0.86 + 0.14 * root.trackFx
            opacity: root.fadeMul
            transform: Translate { x: -root.tdir * 18 * (1 - root.trackFx) }

            Image {
                anchors.fill: parent
                source: root.player.coverSmall
                visible: root.player.active && status === Image.Ready
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                sourceSize.width: 200
                sourceSize.height: 200
            }
            Text {
                anchors.centerIn: parent
                text: "\u266A"
                color: root.host.themeMuted
                font.pixelSize: 30
                visible: !root.player.active
            }
            // pause overlay
            Rectangle {
                anchors.fill: parent
                color: "#99000000"
                visible: root.player.active && root.player.paused
                Text {
                    anchors.centerIn: parent
                    text: "\u23F8"
                    color: "#ffffff"
                    font.pixelSize: 26
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.player.active
                cursorShape: Qt.PointingHandCursor
                onClicked: root.player.togglePause()
            }
        }

        // ---- text + time ----
        Item {
            anchors.left: coverBox.right
            anchors.leftMargin: 14
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            height: 76
            opacity: root.fadeMul
            transform: Translate { x: -root.tdir * 42 * (1 - root.trackFx) }

            Text {
                id: titleText
                anchors.left: parent.left
                anchors.right: parent.right
                y: 4
                text: root.player.current ? root.player.current.title : I18n.tr("Navidrome")
                color: root.host.themeFg
                font.family: root.host.uiFont
                font.pixelSize: 15
                font.bold: true
                elide: Text.ElideRight
            }
            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: titleText.bottom
                anchors.topMargin: 2
                text: root.player.current ? root.player.current.artist : I18n.tr("Nothing playing")
                color: root.host.themeMuted
                font.family: root.host.uiFont
                font.pixelSize: 12
                elide: Text.ElideRight
            }

            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                height: 14

                Text {
                    id: elapsedText
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.player.fmt(root.player.pos)
                    color: root.host.themeMuted
                    font.family: root.host.uiFont
                    font.pixelSize: root.host.fsSmall
                }
                Text {
                    id: remainText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "-" + root.player.fmt(root.player.remainSec)
                    color: root.host.themeMuted
                    font.family: root.host.uiFont
                    font.pixelSize: root.host.fsSmall
                }
                Rectangle {
                    anchors.left: elapsedText.right
                    anchors.leftMargin: 8
                    anchors.right: remainText.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 4
                    radius: 2
                    color: Qt.rgba(root.host.themeAccent.r, root.host.themeAccent.g, root.host.themeAccent.b, 0.18)
                    Rectangle {
                        width: parent.width * root.player.progress
                        height: parent.height
                        radius: 2
                        color: root.host.themeAccent
                        Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.Linear } }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // DesktopWidgetsInfo - Desktop widgets: date, clock, music and the other text widgets.    (was DesktopWidgetsInfo.qml)
    // ---------------------------------------------------------------------
    component DesktopWidgetsInfo: Scope {
        id: vroot
        required property var rootWindow

        // =====================================================================
        //  [34] DESKTOP WIDGETS
        //       Day / date, clock, cava visualizer, the Navidrome now-playing widget and the CPU / RAM / GPU gauges.
        // =====================================================================
        // Both widgets use Desktop.qml > DesktopWidget (same folder). Right click a widget -> Movable / Fixed / Reset position.
        // Day name + date (the big text)
        Variants {
            model: rootWindow.widgetKept("day") ? rootWindow.screenModel : []
            delegate: Component {
                DesktopWidget {
                    host: rootWindow
                    widgetId: "day"
                    layerNs: "desktop-day-widget"
                    Item {
                        width: Math.max(dayLabel.implicitWidth, dayDate.implicitWidth) + 48
                        height: dayLabel.implicitHeight + dayDate.implicitHeight + 6 + 32
                        Text {
                            id: dayLabel
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 16
                            text: rootWindow.dayText
                            font.family: "Anurati"
                            font.pixelSize: 75
                            color: rootWindow.themeAccent
                            font.letterSpacing: 27
                        }
                        Text {
                            id: dayDate
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: dayLabel.bottom
                            anchors.topMargin: 6
                            text: rootWindow.fullDateText
                            font.family: rootWindow.uiFont
                            font.pixelSize: 14
                            font.letterSpacing: (8) + rootWindow.fontSpacing
                            color: rootWindow.themeMuted
                        }
                    }
                }
            }
        }

        // Clock
        Variants {
            model: rootWindow.widgetKept("clock") ? rootWindow.screenModel : []
            delegate: Component {
                DesktopWidget {
                    host: rootWindow
                    widgetId: "clock"
                    Rectangle {
                        width: clockCol.implicitWidth + 72
                        height: clockCol.implicitHeight + 44
                        radius: rootWindow.radiusL
                        color: "transparent"
                        Column {
                            id: clockCol
                            anchors.centerIn: parent
                            spacing: 0
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: rootWindow.currentTimeText
                                color: rootWindow.themeAccent
                                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                font.pixelSize: 64
                                font.bold: true
                            }
                        }
                    }
                }
            }
        }

        // Audio visualizer, cava style: bars grow up from a baseline and only the tips are softly rounded.
        // cava itself only runs while a player reports "Playing".
        Variants {
            model: rootWindow.widgetKept("cava") ? rootWindow.screenModel : []
            delegate: Component {
                DesktopWidget {
                    host: rootWindow
                    widgetId: "cava"
                    Item {
                        id: cavaBox
                        readonly property int barW: 8
                        readonly property int barGap: 3
                        width: rootWindow.cava.count * (barW + barGap) - barGap + 24
                        height: 160
                        opacity: rootWindow.cava.wanted ? 1.0 : 0.3
                        Behavior on opacity { NumberAnimation { duration: 400 } }

                        Repeater {
                            model: rootWindow.cava.count
                            delegate: Item {
                                required property int index
                                property real lvl: (rootWindow.cava.bars.length > index ? rootWindow.cava.bars[index] : 0) / 100
                                width: cavaBox.barW
                                height: Math.max(2, Math.round(lvl * 150))
                                x: 12 + index * (cavaBox.barW + cavaBox.barGap)
                                y: cavaBox.height - 6 - height
                                clip: true                       // cuts off the rounded bottom corners, so only the tip stays round
                                Behavior on height { NumberAnimation { duration: 60; easing.type: Easing.OutQuad } }
                                Rectangle {
                                    width: parent.width
                                    height: parent.height + 4
                                    radius: 3
                                    color: rootWindow.themeAccent
                                }
                            }
                        }
                    }
                }
            }
        }

        // fetch logo as a desktop widget: ONLY the spinning distro logo (no system info), nothing behind it (transparent). Hidden until it is
        // switched on in Configuration > Widgets; needs fetch (control center > fetch tab). Drag the logo = rotate it, right click = the usual menu.
        // Size: Config > Extras > "fetch desktop widget logo size".
        Variants {
            model: rootWindow.widgetKept("fetch") ? rootWindow.screenModel : []
            delegate: Component {
                DesktopWidget {
                    id: fetchWin
                    host: rootWindow
                    widgetId: "fetch"
                    FetchView {
                        id: fetchWidgetView
                        rootWindow: vroot.rootWindow
                        fetchBin: rootWindow.fetch.fetchBinPath
                        shadeMode: rootWindow.fetch.fetchShadeOf(rootWindow.fetch.fetchShadeWidget)
                        maxFps: rootWindow.fetch.fetchFpsWidget
                        // What the lock screen does with this widget (see fetchWidgetModes in Core17): the lock screen shows THIS fetch's frames
                        // and moves them from the widget's place to its own place and back ("taken": hidden here, but it keeps running, the
                        // process is never stopped or started again). Without a widget to take over ("stop") it is stopped while the lock covers it.
                        readonly property string lockMode: rootWindow.fetch.fetchWidgetModes[fetchWin.modelData.name] || ""
                        opacity: lockMode === "taken" ? 0 : 1
                        Component.onCompleted: rootWindow.fetch.registerFetchWidget(fetchWin.modelData.name, fetchWidgetView)
                        Component.onDestruction: if (typeof rootWindow.fetch.registerFetchWidget === "function") rootWindow.fetch.registerFetchWidget(fetchWin.modelData.name, null)   // gone during a reload
                        // not drawn (and not worth the CPU) while the lock screen or a fullscreen window covers the desktop
                        run: !rootWindow.widgetHidden("fetch") && !rootWindow.fullscreenActive && lockMode !== "stop"
                        noInfo: true
                        interactive: false
                        showHint: false
                        baseSize: 2.0
                        sizeMul: rootWindow.fetch.fetchWidgetSizePct / 100
                        // Default = the accent colour (follows the wallpaper); the logo is always painted in ONE colour here
                        fgColor: rootWindow.fetch.fetchColorOf(rootWindow.fetch.fetchColWidget, rootWindow.themeAccent)
                        recolorLogo: true
                        fontPx: 14
                        cellH: 17
                        forceCols: 60
                        forceRows: 18
                        width: Math.round(forceCols * cellW)
                        height: forceRows * cellH
                    }
                }
            }
        }

        // Navidrome now playing (cover, title, elapsed / remaining). Click the cover = play / pause.
        Variants {
            model: (rootWindow.widgetKept("music") && rootWindow.navidrome) ? rootWindow.screenModel : []     // Navidrome only exists in Server mode
            delegate: Component {
                DesktopWidget {
                    host: rootWindow
                    widgetId: "music"
                    NavidromeWidget { host: rootWindow; player: rootWindow.navidrome }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // DesktopWidgetsGauges - Desktop widgets: CPU / RAM / GPU gauges.    (was DesktopWidgetsGauges.qml)
    // ---------------------------------------------------------------------
    component DesktopWidgetsGauges: Scope {
        id: vroot
        required property var rootWindow

        // CPU / RAM / GPU: the System tab as three separate desktop widgets (no card behind them), each one movable on its own.
        // They share one layout (sysGaugeComp); every widget just tells it which statistic to show.
        Component {
            id: sysGaugeComp
                Item {
                    id: sysCard
                    width: 200
                    height: 248

                    property string kind: "cpu"
                    property bool hasData: kind !== "gpu" || rootWindow.sysStats.gpuUsage >= 0
                    property real val: kind === "cpu" ? rootWindow.sysStats.cpuUsage
                                     : kind === "ram" ? rootWindow.sysStats.ramUsage
                                     : Math.max(0, rootWindow.sysStats.gpuUsage)
                    property real temp: kind === "cpu" ? rootWindow.sysStats.cpuTemp
                                      : kind === "gpu" ? rootWindow.sysStats.gpuTemp : -1
                    function tempColor(t) {
                        if (t >= 80) return "#F38BA8";
                        if (t >= 65) return "#F9E2AF";
                        return rootWindow.themeFg;
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 6

                        // header: label + extra info
                        Item {
                            width: parent.width
                            height: 16
                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: sysCard.kind === "cpu" ? "CPU" : (sysCard.kind === "ram" ? "RAM" : "GPU")
                                color: rootWindow.themeAccent
                                font.family: rootWindow.uiFont
                                font.pixelSize: rootWindow.fsBody
                                font.bold: true
                                font.letterSpacing: (2) + rootWindow.fontSpacing
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                color: rootWindow.themeMuted
                                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                font.pixelSize: rootWindow.fsSmall
                                text: sysCard.kind === "cpu" ? (rootWindow.sysStats.cpuThreads > 0 ? rootWindow.sysStats.cpuThreads + I18n.tr(" threads") : "")
                                    : sysCard.kind === "ram" ? (rootWindow.sysStats.ramTotalGb > 0 ? rootWindow.sysStats.ramTotalGb.toFixed(1) + " GB" : "")
                                    : rootWindow.sysStats.gpuVendor
                            }
                        }

                        // model name (max 2 lines)
                        Text {
                            width: parent.width
                            height: 30
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            color: rootWindow.themeFg
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsSmall
                            text: sysCard.kind === "cpu" ? (rootWindow.sysStats.cpuModel !== "" ? rootWindow.sysStats.cpuModel : I18n.tr("Processor"))
                                : sysCard.kind === "ram" ? I18n.tr("System memory")
                                : (rootWindow.sysStats.gpuModel !== "" ? rootWindow.sysStats.gpuModel : I18n.tr("Graphics card"))
                        }

                        // circular gauge
                        Item {
                            width: parent.width
                            height: 132

                            Canvas {
                                id: gauge
                                anchors.centerIn: parent
                                width: 132
                                height: 132
                                property real v: sysCard.hasData ? sysCard.val : 0
                                Behavior on v { NumberAnimation { duration: rootWindow.ui(450); easing.type: Easing.OutCubic } }
                                property color ringColor: rootWindow.themeAccent
                                property color trackColor: rootWindow.themeSurfaceHi
                                onVChanged: requestPaint()
                                onRingColorChanged: requestPaint()
                                onTrackColorChanged: requestPaint()
                                onVisibleChanged: if (visible) requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.reset();
                                    var cx = width / 2, cy = height / 2, r = width / 2 - 9;
                                    ctx.lineWidth = 10;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = trackColor;
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                    ctx.stroke();
                                    if (v > 0.5) {
                                        ctx.strokeStyle = ringColor;
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(v, 100) / 100);
                                        ctx.stroke();
                                    }
                                }
                            }
                            Column {
                                anchors.centerIn: parent
                                spacing: 0
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: sysCard.hasData ? Math.round(sysCard.val) + "%" : "N/A"
                                    color: rootWindow.themeFg
                                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                    font.pixelSize: 28
                                    font.bold: true
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "usage"
                                    color: rootWindow.themeMuted
                                    font.family: rootWindow.uiFont
                                    font.pixelSize: 10
                                    font.letterSpacing: (1) + rootWindow.fontSpacing
                                }
                            }
                        }

                        // two stat boxes
                        Row {
                            width: parent.width
                            height: 40
                            spacing: 8
                            Repeater {
                                model: [0, 1]
                                delegate: Rectangle {
                                    width: Math.floor((parent.width - 8) / 2)
                                    height: 40
                                    radius: rootWindow.radiusM
                                    color: "transparent"
                                    property bool first: modelData === 0
                                    // label (small) and value (bold)
                                    property string lbl: sysCard.kind === "ram" ? (first ? "USED" : "FREE")
                                                       : (first ? "TEMP" : (sysCard.kind === "cpu" ? "CLOCK" : "VRAM"))
                                    property string txt: {
                                        if (sysCard.kind === "ram")
                                            return first ? rootWindow.sysStats.ramUsedGb.toFixed(1) + " GB"
                                                         : Math.max(0, rootWindow.sysStats.ramTotalGb - rootWindow.sysStats.ramUsedGb).toFixed(1) + " GB";
                                        if (first)
                                            return sysCard.temp >= 0 ? Math.round(sysCard.temp) + "°C" : "N/A";
                                        if (sysCard.kind === "cpu")
                                            return rootWindow.sysStats.cpuFreqGhz > 0 ? rootWindow.sysStats.cpuFreqGhz.toFixed(1) + " GHz" : "N/A";
                                        return rootWindow.sysStats.gpuVramTotalGb > 0
                                            ? rootWindow.sysStats.gpuVramUsedGb.toFixed(1) + "/" + rootWindow.sysStats.gpuVramTotalGb.toFixed(0) + " GB" : "N/A";
                                    }
                                    Column {
                                        anchors.centerIn: parent
                                        width: parent.width - 12
                                        spacing: 1
                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: lbl
                                            color: rootWindow.themeMuted
                                            font.family: rootWindow.uiFont
                                            font.pixelSize: 9
                                            font.letterSpacing: (1) + rootWindow.fontSpacing
                                        }
                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: txt
                                            color: (first && sysCard.kind !== "ram" && sysCard.temp >= 0) ? sysCard.tempColor(sysCard.temp) : rootWindow.themeFg
                                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                            font.pixelSize: 13
                                            font.bold: true
                                            fontSizeMode: Text.Fit
                                            minimumPixelSize: 9
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
        }

        Variants {
            model: rootWindow.widgetKept("cpu") ? rootWindow.screenModel : []
            delegate: Component {
                DesktopWidget {
                    host: rootWindow
                    widgetId: "cpu"
                    Loader {
                        width: 200
                        height: 248
                        sourceComponent: sysGaugeComp
                        onLoaded: item.kind = "cpu"
                    }
                }
            }
        }

        Variants {
            model: rootWindow.widgetKept("ram") ? rootWindow.screenModel : []
            delegate: Component {
                DesktopWidget {
                    host: rootWindow
                    widgetId: "ram"
                    Loader {
                        width: 200
                        height: 248
                        sourceComponent: sysGaugeComp
                        onLoaded: item.kind = "ram"
                    }
                }
            }
        }

        Variants {
            model: rootWindow.widgetKept("gpu") ? rootWindow.screenModel : []
            delegate: Component {
                DesktopWidget {
                    host: rootWindow
                    widgetId: "gpu"
                    Loader {
                        width: 200
                        height: 248
                        sourceComponent: sysGaugeComp
                        onLoaded: item.kind = "gpu"
                    }
                }
            }
        }
    }
}
