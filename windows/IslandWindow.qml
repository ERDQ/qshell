import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.data
import qs.widgets
import qs.windows.controlcenter

// =========================================================================
//  IslandWindow.qml - the Dynamic Island: this file is the window, the parts below it are inline components
//  that used to be files of their own. The control center (all tabs) is ControlCenter.qml.
//  Components in this file:
//   IslandClock
//   IslandMedia
//   IslandToast
//   IslandToastStack
//   IslandOsd
//   IslandPanelTransient
//   IslandLauncher
//   IslandPower
// =========================================================================
// IslandWindow.qml - Dynamic island window: pill, toasts, OSD, launcher, control center and power menu.
// =====================================================================
//  [30] DYNAMIC ISLAND
//       The main window: top bar, toasts, OSD, launcher, control center (all tabs) and the power menu.
//       Deeper sections are marked inside (LAUNCHER, CONTROL CENTER, each TAB, POWER MENU).
// =====================================================================
Variants {
    id: vroot
    required property var rootWindow
    model: Quickshell.screens
    delegate: Component {
        PanelWindow {
            id: islandWindow
            QtObject {
                id: hubObj
                property alias ccContent: ccContent
                property alias islandBar: islandBar
                property alias islandTopBar: islandTopBar
                property alias islandWindow: islandWindow
                property var ccStrip: null
            }
            required property var modelData
            screen: modelData
            visible: true
            WlrLayershell.namespace: "qs-dynamic-island"
            // Overlay while showing notification / OSD: also visible above fullscreen windows
            // (also Overlay while the lock UI is up, so the real pill is drawn above the lock screen's background)
            WlrLayershell.layer: (rootWindow.transientWanted || rootWindow.transientHold || rootWindow.screenLock.lockPillUp) ? WlrLayershell.Overlay : WlrLayershell.Top
            // Fixed mode reserves 46 px at the top of the screen;
            // hidden mode reserves nothing (the island just overlays windows).
            readonly property int islandReserve: 46
            // UI scale (default 1.0 = original size)
            readonly property real sc: rootWindow.uiScale
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: rootWindow.autoHideIsland ? 0 : Math.round(islandReserve * sc)   // reserve nothing in hidden mode (windows don't shift)
            WlrLayershell.keyboardFocus: (rootWindow.launcherVisible || rootWindow.ccVisible || rootWindow.powerVisible) ? WlrLayershell.Exclusive : WlrLayershell.None
            anchors { top: true; left: true; right: true }

            implicitHeight: Math.round(520 * sc)
            color: "transparent"
            // the island takes no input while the lock UI is up (empty region): clicks go to the lock screen
            property var inputReg: Region { item: islandBar; Region { item: hoverZone } Region { item: toastStackCol } Region { item: underCard } }
            property var noInputReg: Region {}
            mask: rootWindow.screenLock.lockUiUp ? noInputReg : inputReg

            // hyprglass glass behind the island (toggle: Config > Effects > Glass). There is no compositor blur any more: this region only
            // tells hyprglass WHERE the glass goes (its layer rule uses mask_mode = "region", manage_blur replaces Hyprland's own blur with
            // the "glass" preset; see hypr/qs-hyprglass.lua). Set to null = no glass.
            // If Quickshell is older than 0.3.0 and the config fails to load, delete this one line.   // BLUR-REQUIRES-QS-0.3
            // An empty region (island hidden above the screen) would be treated as "the whole window",
            // so the request is removed completely while the island is off screen.
            // (also off as soon as the pill is told to hide, so a leftover region can never keep the blur on)
            // The blur stays on while the pill is still sliding out (slideFrac), otherwise it lost its blur at the moment it was told to hide
            // and looked flat and see-through on its way up. It still switches off once the pill is (almost) off the screen.
            readonly property bool blurActive: rootWindow.blurEnabled && !rootWindow.gameMode.active && (islandBar.shown || islandBar.slideFrac > 0.02) && (islandBar.y + islandBar.height * sc) > 8
            // The notification cards below the island (stacked toasts, and the card under an open panel) get glass too.
            property var blurReg: Region {
                item: islandBar; radius: Math.round(islandBar.radius * islandWindow.sc)
                Region { item: toastStackCol.card0; radius: Math.round(rootWindow.radiusL * islandWindow.sc) }
                Region { item: toastStackCol.card1; radius: Math.round(rootWindow.radiusL * islandWindow.sc) }
                Region { item: toastStackCol.card2; radius: Math.round(rootWindow.radiusL * islandWindow.sc) }
                Region { item: underCard.blurItem; radius: Math.round((underCard.blurItem ? underCard.blurItem.radius : 0) * islandWindow.sc) }
            }
            BackgroundEffect.blurRegion: blurActive ? blurReg : null

            // Invisible trigger region at the very top of the screen (in hidden mode the island slides in from here)
            Item {
                id: hoverZone
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(200 * islandWindow.sc)
                // In hidden mode while the island is invisible, only a thin 3 px strip (doesn't clash with window buttons);
                // expands to 46 px on hover so the island doesn't vanish while it slides in.
                height: (rootWindow.autoHideIsland && !islandBar.barHovered && !islandBar.desktopEmpty) ? 3 : Math.round(46 * islandWindow.sc)
                HoverHandler { id: zoneHover }
            }

            // Soft drop shadow behind the island: stacked rings outside the bar with a smooth gaussian-like falloff (nothing is drawn under the bar,
            // so it doesn't darken the glass). Plain rectangles = very cheap compared with a blur shader.
            Item {
                id: islandShadow
                x: islandBar.x
                y: islandBar.y
                width: islandBar.width
                height: islandBar.height
                transformOrigin: Item.Top
                scale: islandWindow.sc
                // visible for as long as the pill is on its way (also while it slides out), not only while it is "shown"
                opacity: ((islandBar.shown || islandBar.slideFrac > 0.02) && rootWindow.shadowEnabled && !rootWindow.gameMode.active) ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: rootWindow.ui(180); easing.type: Easing.OutCubic } }
                ShadowRings { anchors.fill: parent; host: rootWindow; cornerRadius: islandBar.radius }
            }

            // ---------- STACKED TOASTS: older notifications hang below the island as small cards ----------
            IslandToastStack {
                id: toastStackCol
                rootWindow: vroot.rootWindow
                hub: hubObj
            }

            // ---------- toast / OSD while a panel (launcher, control center, power menu) is open: a card BELOW the open window ----------
            IslandPanelTransient {
                id: underCard
                rootWindow: vroot.rootWindow
                hub: hubObj
            }

            Rectangle {
                id: islandBar
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                transformOrigin: Item.Top
                scale: islandWindow.sc

                property bool barHovered: islandMouseArea.containsMouse || zoneHover.hovered
                // The expanded layout opens only on a click / shortcut (in fixed AND in hidden mode), never on hover.
                // It waits until the pill is really on screen (rootWindow.expandReady)
                property bool showExpanded: rootWindow.islandExpandedByShortcut && rootWindow.expandReady
                // Auto-hide mode: the island stays visible as long as no window comes close to it; it hides as soon as one
                // reaches the island's zone (and still slides in on hover).
                readonly property bool desktopEmpty: rootWindow.autoHideIsland && !rootWindow.islandHoverOnly && rootWindow.winTrack.winCountsKnown
                                                     && rootWindow.winTrack.winCounts[islandWindow.modelData.name] === 0
                readonly property bool emptyOnly: desktopEmpty && !barHovered && !rootWindow.islandExpandedByShortcut && !rootWindow.anyPanel
                                                  && !rootWindow.panelHold && !rootWindow.transientHold && !rootWindow.transientWanted && !rootWindow.expandHold
                // lockPillHidden: the pill is closed while the screen is locked; lockPillForce: it is open for the lock screen's clock
                // (when the lock starts, until the clock has left it - and when it is unlocked, until the clock is back in)
                property bool shown: !rootWindow.screenLock.lockPillHidden
                                     && (!rootWindow.autoHideIsland || desktopEmpty || barHovered || rootWindow.islandExpandedByShortcut
                                         || rootWindow.screenLock.lockPillForce || rootWindow.screenLock.lockToastWait
                                         || rootWindow.anyPanel || rootWindow.panelHold || rootWindow.transientHold || rootWindow.transientWanted || rootWindow.expandHold)

                // hidden position = based on the pill height (same value slideFrac uses), never on the current animated height
                anchors.topMargin: shown ? Math.round(6 * islandWindow.sc) : -(rootWindow.pillHeight * islandWindow.sc + 36)
                Behavior on anchors.topMargin {
                    SequentialAnimation {
                        // the pill shows up 100 ms late, but hides right away
                        PauseAnimation { duration: (islandBar.shown && rootWindow.slideMs > 0) ? 100 : 0 }
                        // when the pill only comes because the desktop is empty it slides in with at least 100 ms
                        NumberAnimation { duration: (rootWindow.slideMs > 0 && islandBar.shown && islandBar.emptyOnly) ? Math.max(rootWindow.slideMs, 100) : rootWindow.slideMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot }
                    }
                }

                // 0 = island hidden above the screen, 1 = fully slid in. Reported to the root, which uses it so that menus,
                // toasts, the volume OSD and the expanded layout start only once the pill is there (and not at all later
                // than needed when it is already there, e.g. because the cursor is on it).
                readonly property real slideFrac: {
                    var hid = -(rootWindow.pillHeight * islandWindow.sc + 36);
                    var shw = Math.round(6 * islandWindow.sc);
                    return Math.max(0, Math.min(1, (anchors.topMargin - hid) / (shw - hid)));
                }
                onSlideFracChanged: rootWindow.reportPill(islandWindow.modelData.name, slideFrac)
                property string pillScreen: ""      // kept: modelData is already gone while the window is destroyed
                Component.onCompleted: { pillScreen = islandWindow.modelData.name; rootWindow.reportPill(pillScreen, slideFrac); }
                Component.onDestruction: if (typeof rootWindow.forgetPill === "function") rootWindow.forgetPill(pillScreen)

                // 0..1 value for the expanded layout (clock glides to the left, fonts grow)
                property real expandT: state === "expanded" ? 1.0 : 0.0
                Behavior on expandT { NumberAnimation { duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot } }

                // size of the small idle pill (Config > Island). The idle state below uses `explicit: true` like the launcher state
                // (a live binding would stay alive after the state ends), so changes are followed by hand while the pill is idle.
                property int idleWidth: rootWindow.pillWidth
                property int idleHeight: rootWindow.pillHeight
                onIdleWidthChanged: { if (state === "idle") width = idleWidth; }
                onIdleHeightChanged: { if (state === "idle") { height = idleHeight; radius = Math.round(idleHeight / 2); } }

                // Typing is blocked until the open animation is really done: the timer lock, or (within the guard window)
                // the island has not reached its launcher width (560) yet.
                readonly property bool launcherTypingBlocked: rootWindow.launcher.launcherInputLocked
                    || (rootWindow.launcher.launcherGuard && rootWindow.launcherVisible && (state !== "launcher" || Math.abs(width - 560) > 6))

                readonly property int launcherHeightLive: {
                    var extra = 0;
                    var q = rootWindow.launcher.launcherQuery;
                    if (rootWindow.launcherMode === "calc" || rootWindow.launcherMode === "ddg" || rootWindow.launcherMode === "cmd" || rootWindow.launcherMode === "kill") {
                        extra = 44;
                    } else if (rootWindow.launcherMode === "dir") {
                        var ft = q.substring(q.lastIndexOf("/") + 1).toLowerCase();
                        var fd = rootWindow.launcherItems.filter(function(i) { return i.toLowerCase().includes(ft); });
                        extra = Math.min(fd.length * 36, 308);
                    } else {
                        extra = Math.min(rootWindow.launcher.launcherResults.length * 44, 308);
                    }
                    return 44 + (extra > 0 ? 8 + extra : 0);
                }
                // Height of the launcher content: follows the result list (animated while the launcher is open, instantly otherwise).
                property int launcherContentHeight: launcherHeightLive
                Behavior on launcherContentHeight { enabled: islandBar.state === "launcher"; NumberAnimation { duration: rootWindow.ui(150); easing.type: Easing.OutCubic } }
                // While the launcher is open the island follows it. The "launcher" state below uses `explicit: true` (its height is
                // read ONCE when the state starts, it is not a live binding): a live binding in a PropertyChanges stays alive after the
                // state has ended, so every change of launcherContentHeight (clearing the typed text, reopening) moved the island's height
                // even while it was a small pill, which is what made it turn into a tall narrow bar. Changes are followed by hand here instead.
                onLauncherContentHeightChanged: { if (state === "launcher") height = launcherContentHeight + 56; }

                color: (rootWindow.blurEnabled && !rootWindow.gameMode.active) ? Qt.rgba(rootWindow.themeBg.r, rootWindow.themeBg.g, rootWindow.themeBg.b, rootWindow.glassOpacity / 100) : rootWindow.themeBg
                border.width: 0
                clip: true

                states: [
                    State {
                        name: "launcher"
                        when: rootWindow.launcherVisible && rootWindow.panelOpen
                        PropertyChanges { target: islandBar; explicit: true; width: 560; height: islandBar.launcherContentHeight + 56; radius: rootWindow.radiusL }
                    },
                    State {
                        name: "cc"
                        when: rootWindow.ccVisible && rootWindow.panelOpen
                        PropertyChanges { target: islandBar; width: 728; height: rootWindow.ccHasSub ? 406 : 370; radius: rootWindow.radiusL }
                    },
                    State {
                        name: "power"
                        when: rootWindow.powerVisible && rootWindow.panelOpen
                        PropertyChanges { target: islandBar; width: 440; height: 148; radius: rootWindow.radiusL }
                    },
                    State {
                        name: "toast"
                        when: rootWindow.showToast
                        PropertyChanges { target: islandBar; width: 400; height: 76; radius: rootWindow.radiusL }
                    },
                    State {
                        name: "osd"
                        when: rootWindow.showOsd
                        PropertyChanges { target: islandBar; width: 300; height: 44; radius: 22 }
                    },
                    State {
                        name: "expanded"
                        when: islandBar.showExpanded
                        PropertyChanges { target: islandBar; width: 640; height: 112; radius: 30 }
                    },
                    State {
                        name: "idle"
                        when: true
                        PropertyChanges { target: islandBar; explicit: true; width: islandBar.idleWidth; height: islandBar.idleHeight; radius: Math.round(islandBar.idleHeight / 2) }
                    }
                ]

                // smooth height change when switching between Configuration and the other tabs
                Behavior on height { enabled: islandBar.state === "cc"; NumberAnimation { duration: rootWindow.ui(180); easing.type: Easing.OutCubic } }

                transitions: [
                    // The island gets SMALLER (to a lower-rank state): the old content first gets its short time to leave, then the island shrinks,
                    // so the shrinking edge never cuts the content off.
                    Transition {
                        from: "osd,expanded,toast,power,launcher,cc"; to: "idle"
                        SequentialAnimation {
                            PauseAnimation { duration: rootWindow.fxOutMs }
                            NumberAnimation { properties: "width,height,radius"; duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot }
                        }
                    },
                    Transition {
                        from: "expanded,toast,power,launcher,cc"; to: "osd"
                        SequentialAnimation {
                            PauseAnimation { duration: rootWindow.fxOutMs }
                            NumberAnimation { properties: "width,height,radius"; duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot }
                        }
                    },
                    Transition {
                        from: "toast,power,launcher,cc"; to: "expanded"
                        SequentialAnimation {
                            PauseAnimation { duration: rootWindow.fxOutMs }
                            NumberAnimation { properties: "width,height,radius"; duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot }
                        }
                    },
                    Transition {
                        from: "power,launcher,cc"; to: "toast"
                        SequentialAnimation {
                            PauseAnimation { duration: rootWindow.fxOutMs }
                            NumberAnimation { properties: "width,height,radius"; duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot }
                        }
                    },
                    Transition {
                        from: "launcher,cc"; to: "power"
                        SequentialAnimation {
                            PauseAnimation { duration: rootWindow.fxOutMs }
                            NumberAnimation { properties: "width,height,radius"; duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot }
                        }
                    },
                    Transition {
                        from: "cc"; to: "launcher"
                        SequentialAnimation {
                            PauseAnimation { duration: rootWindow.fxOutMs }
                            NumberAnimation { properties: "width,height,radius"; duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot }
                        }
                    },
                    // everything else (the island grows, or sideways in size): morph straight away
                    Transition {
                        NumberAnimation { properties: "width,height,radius"; duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot }
                    }
                ]

                // =================================================================
                //  CONTENT CHOREOGRAPHY
                //  The content of every island state (expanded layout, toast, OSD, launcher, control center, power menu) is driven by ONE
                //  progress value (0..1) that follows the island's CURRENT state, so only one content can ever be on screen:
                //    - leaving:  fast (fxOutMs). The old content is gone before the island starts to shrink and before new content starts.
                //    - entering: waits until the island is nearly big enough (and until the old content has left), then every element
                //                glides in from the island edge it is closest to - staggered, with a fade on top.
                //  (Durations are read from the Behavior's targetValue, not from `state`: a binding on `state` can still hold its old value at the
                //  moment the Behavior starts.)
                //  A state change in the middle of an animation just reverses from wherever the value is right now (no jumps, no restarts from 0).
                // =================================================================
                readonly property bool fxAnyVisible: pExp > 0.01 || pToast > 0.01 || pOsd > 0.01 || pLauncher > 0.01 || pCc > 0.01 || pPower > 0.01
                readonly property int fxDelay: Math.round(rootWindow.morphMs * 0.4) + (fxAnyVisible ? rootWindow.fxOutMs : 0)

                property real pExp: state === "expanded" ? 1.0 : 0.0
                Behavior on pExp {
                    id: fxBExp
                    SequentialAnimation {
                        PauseAnimation { duration: (fxBExp.targetValue > 0.5 && islandBar.pExp < 0.01) ? islandBar.fxDelay : 0 }
                        NumberAnimation { duration: fxBExp.targetValue > 0.5 ? rootWindow.fxInMs : rootWindow.fxOutMs; easing.type: Easing.OutCubic }
                    }
                }
                property real pToast: state === "toast" ? 1.0 : 0.0
                Behavior on pToast {
                    id: fxBToast
                    SequentialAnimation {
                        PauseAnimation { duration: (fxBToast.targetValue > 0.5 && islandBar.pToast < 0.01) ? islandBar.fxDelay : 0 }
                        NumberAnimation { duration: fxBToast.targetValue > 0.5 ? rootWindow.fxInMs : rootWindow.fxOutMs; easing.type: Easing.OutCubic }
                    }
                }
                property real pOsd: state === "osd" ? 1.0 : 0.0
                Behavior on pOsd {
                    id: fxBOsd
                    SequentialAnimation {
                        PauseAnimation { duration: (fxBOsd.targetValue > 0.5 && islandBar.pOsd < 0.01) ? islandBar.fxDelay : 0 }
                        NumberAnimation { duration: fxBOsd.targetValue > 0.5 ? rootWindow.fxInMs : rootWindow.fxOutMs; easing.type: Easing.OutCubic }
                    }
                }
                property real pLauncher: state === "launcher" ? 1.0 : 0.0
                Behavior on pLauncher {
                    id: fxBLauncher
                    SequentialAnimation {
                        PauseAnimation { duration: (fxBLauncher.targetValue > 0.5 && islandBar.pLauncher < 0.01) ? islandBar.fxDelay : 0 }
                        NumberAnimation { duration: fxBLauncher.targetValue > 0.5 ? rootWindow.fxInMs : rootWindow.fxOutMs; easing.type: Easing.OutCubic }
                    }
                }
                property real pCc: state === "cc" ? 1.0 : 0.0
                Behavior on pCc {
                    id: fxBCc
                    SequentialAnimation {
                        PauseAnimation { duration: (fxBCc.targetValue > 0.5 && islandBar.pCc < 0.01) ? islandBar.fxDelay : 0 }
                        NumberAnimation { duration: fxBCc.targetValue > 0.5 ? rootWindow.fxInMs : rootWindow.fxOutMs; easing.type: Easing.OutCubic }
                    }
                }
                property real pPower: state === "power" ? 1.0 : 0.0
                Behavior on pPower {
                    id: fxBPower
                    SequentialAnimation {
                        PauseAnimation { duration: (fxBPower.targetValue > 0.5 && islandBar.pPower < 0.01) ? islandBar.fxDelay : 0 }
                        NumberAnimation { duration: fxBPower.targetValue > 0.5 ? rootWindow.fxInMs : rootWindow.fxOutMs; easing.type: Easing.OutCubic }
                    }
                }

                // Helpers used by every element:  p = the group's progress, order = stagger position (0 = first, 1 = a bit later, ...).
                //   fxOp: opacity (a little ahead of the slide)
                //   fxX / fxY: offset in px. dir = -1 comes from the left / top edge, +1 from the right / bottom edge, 0 = no movement on that axis.
                function fxT(p, order) {
                    var s = 0.12 * order;
                    return Math.max(0, Math.min(1, (p - s) / (1 - s)));
                }
                function fxOp(p, order) { return Math.min(1, fxT(p, order) * 1.6); }
                function fxX(p, order, dir) { return Math.round(dir * 34 * (1 - fxT(p, order))); }
                function fxY(p, order, dir) { return Math.round(dir * 18 * (1 - fxT(p, order))); }

                // ---------- top bar: clock, click to expand, wheel = volume ----------
                Item {
                    id: islandTopBar
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right

                    height: (rootWindow.powerOn || rootWindow.showToast || rootWindow.showOsd) ? 0 : (rootWindow.launcherOn || rootWindow.ccOn) ? 44 : islandBar.showExpanded ? 112 : rootWindow.pillHeight
                    Behavior on height { NumberAnimation { duration: rootWindow.morphMs; easing.type: rootWindow.baseEasingType; easing.overshoot: rootWindow.animOvershoot } }

                    MouseArea {
                        id: islandMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        focus: rootWindow.islandExpandedByShortcut && !rootWindow.launcherVisible && !rootWindow.ccVisible && !rootWindow.powerVisible
                        Keys.enabled: rootWindow.islandExpandedByShortcut && !rootWindow.launcherVisible && !rootWindow.ccVisible && !rootWindow.powerVisible
                        Keys.onEscapePressed: rootWindow.islandExpandedByShortcut = false
                        onClicked: {
                            if (!rootWindow.launcherVisible && !rootWindow.ccVisible && !rootWindow.powerVisible) {
                                rootWindow.islandExpandedByShortcut = !rootWindow.islandExpandedByShortcut;
                            }
                        }
                        onWheel: (wheel) => {
                            if (!rootWindow.launcherVisible && !rootWindow.ccVisible && !rootWindow.powerVisible)
                                rootWindow.volume.changeVolume(wheel.angleDelta.y > 0 ? 5 : -5);
                        }
                    }
                }

                // Clock: every digit that changes rolls - the old one leaves upwards, the new one comes up from below
                IslandClock {
                    id: clockText
                    rootWindow: vroot.rootWindow
                    hub: hubObj
                }

                // Recording indicator: small pulsing red dot next to the clock while gpu-screen-recorder runs
                Rectangle {
                    id: recIndicator
                    visible: rootWindow.recorder.active && islandBar.state === "idle"
                    x: 15
                    y: Math.round((islandTopBar.height - height) / 2)
                    width: 8
                    height: 8
                    radius: 4
                    color: "#F38BA8"
                    SequentialAnimation on opacity {
                        running: recIndicator.visible
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.25; duration: 700 }
                        NumberAnimation { to: 1.0; duration: 700 }
                    }
                }

                // Idle pill: battery nearly empty (laptop support)
                Text {
                    visible: rootWindow.laptop.low && !recIndicator.visible && islandBar.state === "idle"
                    x: 11
                    y: Math.round((islandTopBar.height - height) / 2)
                    text: rootWindow.laptop.batteryIcon()
                    color: "#F38BA8"
                    font.family: rootWindow.iconFont
                    font.pixelSize: 13
                }

                // Expanded: workspace dots, bottom right (indicator only)
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    y: 86
                    height: 12
                    spacing: 0
                    opacity: islandBar.fxOp(islandBar.pExp, 2)
                    visible: islandBar.pExp > 0
                    transform: Translate { x: islandBar.fxX(islandBar.pExp, 2, 0); y: islandBar.fxY(islandBar.pExp, 2, 1) }
                    Repeater {
                        model: rootWindow.dots.wsModel
                        delegate: Item {
                            id: wsDot
                            property int dotId: wsId
                            property bool dotAlive: alive
                            property bool appeared: false
                            property bool dotFocused: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === dotId
                            Component.onCompleted: appeared = true
                            anchors.verticalCenter: parent.verticalCenter
                            height: 8
                            width: (appeared && dotAlive) ? (dotFocused ? 28 : 14) : 0
                            opacity: (appeared && dotAlive) ? 1.0 : 0.0
                            Behavior on width { NumberAnimation { duration: wsDot.dotAlive ? rootWindow.ui(200) : rootWindow.dotMs; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: wsDot.dotAlive ? rootWindow.ui(200) : rootWindow.dotMs; easing.type: Easing.InOutQuad } }
                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                height: 8
                                width: Math.max(0, parent.width - 6)
                                radius: 4
                                color: wsDot.dotFocused ? rootWindow.themeAccent : rootWindow.themeMuted
                                Behavior on color { ColorAnimation { duration: rootWindow.ui(150) } }
                            }
                        }
                    }
                }

                // Expanded (laptop support): battery next to the date
                Text {
                    x: dateLabel.x + dateLabel.width + 14
                    y: 68
                    visible: islandBar.pExp > 0 && rootWindow.laptop.hasBattery
                    text: rootWindow.laptop.batteryIcon() + " " + rootWindow.laptop.percent + "%"
                    color: rootWindow.laptop.low ? "#F38BA8" : rootWindow.themeFg
                    font.family: rootWindow.iconFont
                    font.pixelSize: rootWindow.fsBody
                    opacity: 0.72 * islandBar.fxOp(islandBar.pExp, 1)
                    transform: Translate { x: islandBar.fxX(islandBar.pExp, 1, 0); y: islandBar.fxY(islandBar.pExp, 1, 1) }
                }

                // Expanded: date under the clock
                Text {
                    id: dateLabel
                    x: 28
                    y: 68
                    text: rootWindow.dateText
                    color: rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsBody
                    opacity: 0.72 * islandBar.fxOp(islandBar.pExp, 1)
                    visible: islandBar.pExp > 0
                    transform: Translate { x: islandBar.fxX(islandBar.pExp, 1, 0); y: islandBar.fxY(islandBar.pExp, 1, 1) }
                }

                // Expanded: Navidrome player, top right (click = play / pause, right click = next track)
                IslandMedia {
                    id: expMedia
                    rootWindow: vroot.rootWindow
                    hub: hubObj
                }

                // Expanded: thin line under the player = playback progress
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 26
                    y: 76
                    width: 240
                    height: 2
                    radius: 1
                    color: Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.22)
                    opacity: islandBar.fxOp(islandBar.pExp, 2)
                    visible: islandBar.pExp > 0
                    transform: Translate { x: islandBar.fxX(islandBar.pExp, 2, 0); y: islandBar.fxY(islandBar.pExp, 2, 1) }
                    Rectangle {
                        width: parent.width * ((rootWindow.serverMode && rootWindow.navidrome && rootWindow.navidrome.active) ? rootWindow.navidrome.progress : 0)
                        height: parent.height
                        radius: 1
                        color: rootWindow.themeAccent
                        Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                    }
                }

                // Expanded: weather on the right - now, then the nearest forecast that differs from now
                Row {
                    id: wxRow
                    anchors.left: clockText.right
                    anchors.leftMargin: 22
                    anchors.top: parent.top
                    anchors.topMargin: 12
                    height: 56
                    spacing: 8
                    opacity: islandBar.fxOp(islandBar.pExp, 0)
                    visible: islandBar.pExp > 0
                    transform: Translate { x: islandBar.fxX(islandBar.pExp, 0, 0); y: islandBar.fxY(islandBar.pExp, 0, -1) }

                    Text { visible: rootWindow.weather.wxOk; text: rootWindow.weather.wxNowIcon; color: rootWindow.themeAccent; font.family: rootWindow.iconFont; font.pixelSize: rootWindow.fsTitle + 6; anchors.verticalCenter: parent.verticalCenter }
                    Text { visible: rootWindow.weather.wxOk; text: rootWindow.weather.wxNowTemp + "\u00B0"; color: rootWindow.themeAccent; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.bold: true; font.pixelSize: rootWindow.fsTitle + 4; anchors.verticalCenter: parent.verticalCenter }
                    Text { visible: rootWindow.weather.wxOk && rootWindow.weather.wxNextOk; text: "\u203A"; color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsTitle + 4; anchors.verticalCenter: parent.verticalCenter }
                    Text { visible: rootWindow.weather.wxOk && rootWindow.weather.wxNextOk; text: rootWindow.weather.wxNextIcon; color: rootWindow.themeAccent; font.family: rootWindow.iconFont; font.pixelSize: rootWindow.fsTitle + 3; anchors.verticalCenter: parent.verticalCenter }
                    Column {
                        visible: rootWindow.weather.wxOk && rootWindow.weather.wxNextOk
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text { text: rootWindow.weather.wxNextTemp + "\u00B0"; color: rootWindow.themeAccent; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.bold: true; font.pixelSize: rootWindow.fsSmall + 1 }
                        Text { text: rootWindow.weather.wxNextTime; color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall - 1 }
                    }
                }

                // ---------- NOTIFICATION TOAST ----------
                IslandToast {
                    id: toastContent
                    rootWindow: vroot.rootWindow
                    hub: hubObj
                }

                // ---------- OSD (volume / brightness) ----------
                IslandOsd {
                    id: osdContent
                    rootWindow: vroot.rootWindow
                    hub: hubObj
                }

                // ====================== LAUNCHER ======================
                IslandLauncher {
                    id: launcherContent
                    rootWindow: vroot.rootWindow
                    hub: hubObj
                }

                // ====================== CONTROL CENTER ======================
                ControlCenter {
                    id: ccContent
                    rootWindow: vroot.rootWindow
                    hub: hubObj
                }

                // ====================== POWER MENU ======================
                IslandPower {
                    id: powerContent
                    rootWindow: vroot.rootWindow
                    hub: hubObj
                }
            }
        }
    }

    // =========================================================================
    //  COMPONENTS OF THIS FILE (inline components, declared below)
    // =========================================================================
    // ---------------------------------------------------------------------
    // IslandClock
    // ---------------------------------------------------------------------
    component IslandClock: Item {
        id: self
        required property var rootWindow
        required property var hub

        readonly property int px: Math.round(rootWindow.fsTitle * (1 + 1.6 * hub.islandBar.expandT))
        // same weight in the pill, on hover and in the expanded layout (only the launcher / control center keep the bold clock)
        readonly property int wgt: (rootWindow.launcherOn || rootWindow.ccOn) ? Font.Bold : Font.Medium
        // centered normally; in the expanded layout it glides to the left and grows
        x: Math.round(((parent.width - width) / 2) * (1 - hub.islandBar.expandT) + 28 * hub.islandBar.expandT)
        anchors.top: parent.top
        anchors.topMargin: Math.round(12 * hub.islandBar.expandT)
        height: hub.islandTopBar.height * (1 - hub.islandBar.expandT) + 56 * hub.islandBar.expandT
        width: clockRow.width
        clip: true
        opacity: (rootWindow.powerOn || rootWindow.showToast || rootWindow.showOsd || rootWindow.screenLock.lockClockHidden) ? 0.0 : (rootWindow.launcherOn || rootWindow.ccOn) ? 0.5 : 1.0
        Behavior on opacity { NumberAnimation { duration: rootWindow.screenLock.lockUiUp ? 0 : rootWindow.ui(150) } }

        Row {
            id: clockRow
            Repeater {
                model: rootWindow.currentTimeText.length
                delegate: Item {
                    id: clockCh
                    required property int index
                    readonly property string cur: rootWindow.currentTimeText.charAt(index)
                    property string shown: ""
                    property string old: ""
                    property real roll: 1
                    readonly property real dist: self.height / 2 + self.px
                    width: chNew.implicitWidth
                    height: self.height
                    onCurChanged: {
                        if (shown === "" || cur === shown) return;
                        old = shown;
                        shown = cur;
                        rollAnim.restart();
                    }
                    Component.onCompleted: shown = cur
                    NumberAnimation { id: rollAnim; target: clockCh; property: "roll"; from: 0; to: 1; duration: rootWindow.ui(300); easing.type: Easing.OutCubic }

                    Text {
                        id: chOld
                        visible: clockCh.roll < 1
                        text: clockCh.old
                        y: (clockCh.height - height) / 2 - clockCh.dist * clockCh.roll
                        color: rootWindow.themeAccent
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.weight: self.wgt
                        font.pixelSize: self.px
                    }
                    Text {
                        id: chNew
                        text: clockCh.shown
                        y: (clockCh.height - height) / 2 + clockCh.dist * (1 - clockCh.roll)
                        color: rootWindow.themeAccent
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.weight: self.wgt
                        font.pixelSize: self.px
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // IslandMedia
    // ---------------------------------------------------------------------
    component IslandMedia: Item {
        id: self
        required property var rootWindow
        required property var hub

        anchors.right: parent.right
        anchors.rightMargin: 26
        y: 18
        width: 270
        height: 44

        // ---- what is playing: Navidrome (Server mode on) or whatever playerctl follows (off, default) ----
        readonly property bool nd: rootWindow.serverMode && !!rootWindow.navidrome     // Navidrome only exists in Server mode
        readonly property bool hasTrack: nd ? rootWindow.navidrome.active : rootWindow.mprisTitle !== ""
        readonly property bool isPaused: nd ? (rootWindow.navidrome.active && rootWindow.navidrome.paused) : rootWindow.mediaStatus === "Paused"
        readonly property string trackTitle: nd ? (rootWindow.navidrome.active ? rootWindow.navidrome.current.title : "") : rootWindow.mprisTitle
        readonly property string trackArtist: nd ? (rootWindow.navidrome.active ? rootWindow.navidrome.current.artist : "") : rootWindow.mprisArtist
        readonly property string trackCover: nd ? (rootWindow.navidrome.active ? rootWindow.navidrome.coverSmall : "") : rootWindow.mprisArt

        // ---- song change animation (Config > Island: speed and fade) ----
        // next song: the new title / cover slide in towards the RIGHT, previous song: towards the LEFT.
        property real trackFx: 1
        readonly property int tdir: rootWindow.songSlide.trackDir
        readonly property real fadeMul: rootWindow.songSlide.trackAnimFade ? (0.1 + 0.9 * trackFx) : 1.0
        Connections {
            target: rootWindow.songSlide
            function onTrackChangeSeqChanged() { if (self.visible && rootWindow.animEnabled) trackAnim.restart(); }
        }
        NumberAnimation { id: trackAnim; target: self; property: "trackFx"; from: 0; to: 1; duration: rootWindow.songSlide.trackAnimMs; easing.type: Easing.OutCubic }
        opacity: hub.islandBar.fxOp(hub.islandBar.pExp, 1)
        visible: hub.islandBar.pExp > 0
        transform: Translate { x: hub.islandBar.fxX(hub.islandBar.pExp, 1, 0); y: hub.islandBar.fxY(hub.islandBar.pExp, 1, -1) }

        ClippingRectangle {
            id: expCover
            anchors.right: parent.right
            width: 44
            height: 44
            radius: 10
            color: rootWindow.themeAltBg
            transformOrigin: Item.Center
            scale: 0.84 + 0.16 * self.trackFx
            opacity: self.fadeMul
            transform: Translate { x: -self.tdir * 16 * (1 - self.trackFx) }
            Image {
                anchors.fill: parent
                source: self.trackCover
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                sourceSize.width: 88
                sourceSize.height: 88
            }
            Text {
                anchors.centerIn: parent
                visible: self.trackCover === ""
                text: rootWindow.glyph(0xF0386)
                color: rootWindow.themeMuted
                font.family: rootWindow.iconFont
                font.pixelSize: 20
            }
        }
        Column {
            anchors.right: expCover.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - expCover.width - 12
            spacing: 1
            opacity: (self.isPaused ? 0.6 : 1.0) * self.fadeMul
            transform: Translate { x: -self.tdir * 40 * (1 - self.trackFx) }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                text: self.hasTrack ? self.trackTitle : I18n.tr("Nothing playing")
                color: self.hasTrack ? rootWindow.themeAccent : rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.bold: true
                font.pixelSize: rootWindow.fsBody
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                visible: self.hasTrack && self.trackArtist !== ""
                text: self.trackArtist
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall + 1
            }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: self.hasTrack ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: (mouse) => {
                if (!self.hasTrack) return;
                if (self.nd) {
                    if (mouse.button === Qt.RightButton) { rootWindow.songSlide.trackDirHint = 1; rootWindow.navidrome.next(); }
                    else rootWindow.navidrome.togglePause();
                } else {
                    // any MPRIS player: left click = play / pause, right click = next song
                    if (mouse.button === Qt.RightButton) { rootWindow.songSlide.trackDirHint = 1; rootWindow.runAction("playerctl next", true); }
                    else rootWindow.runAction("playerctl play-pause", true);
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // IslandToast
    // ---------------------------------------------------------------------
    component IslandToast: Item {
        id: self
        required property var rootWindow
        required property var hub

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: 400
        height: 76
        opacity: hub.islandBar.fxOp(hub.islandBar.pToast, 0)
        visible: hub.islandBar.pToast > 0

        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: parent.height - 30
            radius: 2
            transform: Translate { x: hub.islandBar.fxX(hub.islandBar.pToast, 0, -1) }
            color: rootWindow.notifications.current.crit ? "#F38BA8" : rootWindow.themeAccent
        }
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 30
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            transform: Translate { x: hub.islandBar.fxX(hub.islandBar.pToast, 1, 1) }
            Row {
                spacing: 8
                Text { text: rootWindow.notifications.current.app; color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall }
                Text { text: rootWindow.notifications.current.time; color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall }
            }
            Text {
                width: parent.width
                text: rootWindow.notifications.current.summary
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
                font.bold: true
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: rootWindow.notifications.current.body
                visible: text !== ""
                color: rootWindow.themeFg
                opacity: 0.75
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
                elide: Text.ElideRight
            }
        }
        // A single click closes after a short delay (to allow a double click),
        // double click opens the detail, right click closes immediately.
        Timer { id: toastCloseTimer; property int tid: -1; interval: 450; repeat: false; onTriggered: rootWindow.notifications.dismiss(tid) }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onEntered: rootWindow.notifications.hovered = true
            onExited: rootWindow.notifications.hovered = false
            onClicked: (mouse) => {
                var tid = rootWindow.notifications.current.id;
                if (mouse.button === Qt.RightButton) { toastCloseTimer.stop(); rootWindow.notifications.dismiss(tid); }
                else { toastCloseTimer.tid = tid; toastCloseTimer.restart(); }
            }
            onDoubleClicked: (mouse) => {
                toastCloseTimer.stop();
                var it = rootWindow.notifications.current;
                rootWindow.notifications.dismiss(it.id);
                rootWindow.openNotifDetail(it);
            }
        }
    }

    // ---------------------------------------------------------------------
    // IslandToastStack
    // ---------------------------------------------------------------------
    component IslandToastStack: Column {
        id: self
        required property var rootWindow
        required property var hub

        anchors.horizontalCenter: parent.horizontalCenter
        y: hub.islandBar.y + (rootWindow.showToast ? 76 : hub.islandBar.height) * hub.islandWindow.sc + Math.round(8 * hub.islandWindow.sc)
        width: 400
        spacing: 6
        scale: hub.islandWindow.sc
        transformOrigin: Item.Top
        // the cards register themselves here, so IslandWindow can blur exactly their area (null = no such card)
        property var card0: null
        property var card1: null
        property var card2: null
        Repeater {
            // 0 while the island is not in toast state, so the (empty) column never eats input
            model: rootWindow.showToast ? Math.max(0, rootWindow.notifications.toasts.length - 1) : 0
            delegate: Item {
                id: stackCard
                required property int index
                readonly property var t: rootWindow.notifications.toasts[index + 1] || ({ id: -1, app: "", summary: "", body: "", time: "", crit: false })
                property bool appeared: false
                z: -index                       // upper cards sit above the shadow of the cards below them
                Component.onCompleted: {
                    appeared = true;
                    if (index === 0) self.card0 = cardRect; else if (index === 1) self.card1 = cardRect; else if (index === 2) self.card2 = cardRect;
                }
                Component.onDestruction: {
                    if (index === 0) self.card0 = null; else if (index === 1) self.card1 = null; else if (index === 2) self.card2 = null;
                }
                width: 400
                height: 64
                opacity: appeared ? Math.max(0.45, 1.0 - 0.14 * index) : 0.0
                Behavior on opacity { NumberAnimation { duration: rootWindow.ui(180) } }

                Rectangle {
                    id: cardRect
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 24 * (stackCard.index + 1)
                    height: parent.height
                    radius: rootWindow.radiusL
                    color: hub.islandBar.color          // same colour as the island: glass when blur is on
                    ShadowRings { z: -1; anchors.fill: parent; host: rootWindow; cornerRadius: cardRect.radius }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: parent.height - 26
                        radius: 2
                        color: stackCard.t.crit ? "#F38BA8" : rootWindow.themeAccent
                    }
                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 28
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Row {
                            spacing: 8
                            Text { text: stackCard.t.app; color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall }
                            Text { text: stackCard.t.time; color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall }
                        }
                        Text {
                            width: parent.width
                            text: stackCard.t.summary
                            color: rootWindow.themeAccent
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsBody - 1
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: stackCard.t.body
                            visible: text !== ""
                            color: rootWindow.themeFg
                            opacity: 0.75
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsSmall
                            elide: Text.ElideRight
                        }
                    }
                    Timer { id: cardCloseTimer; property int tid: -1; interval: 450; repeat: false; onTriggered: rootWindow.notifications.dismiss(tid) }
                    // click = dismiss (after a short delay), double click = open detail, right click = dismiss now
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onEntered: rootWindow.notifications.hovered = true
                        onExited: rootWindow.notifications.hovered = false
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) { cardCloseTimer.stop(); rootWindow.notifications.dismiss(stackCard.t.id); }
                            else { cardCloseTimer.tid = stackCard.t.id; cardCloseTimer.restart(); }
                        }
                        onDoubleClicked: (mouse) => {
                            cardCloseTimer.stop();
                            var it = stackCard.t;
                            rootWindow.notifications.dismiss(it.id);
                            rootWindow.openNotifDetail(it);
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // IslandOsd
    // ---------------------------------------------------------------------
    component IslandOsd: Item {
        id: self
        required property var rootWindow
        required property var hub

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: 300
        height: 44
        opacity: hub.islandBar.fxOp(hub.islandBar.pOsd, 0)
        visible: hub.islandBar.pOsd > 0
        property int osdVal: rootWindow.osdKind === "volume" ? rootWindow.volume.volumeValue : (parseInt(rootWindow.backlight.brightnessText) || 0)
        property bool osdMuted: rootWindow.osdKind === "volume" && rootWindow.volume.volumeMuted

        Text {
            id: osdIcon
            transform: Translate { x: hub.islandBar.fxX(hub.islandBar.pOsd, 0, -1) }
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            text: rootWindow.osdKind === "volume" ? rootWindow.volume.volumeIcon() : "󰃠"
            color: rootWindow.themeAccent
            font.family: rootWindow.iconFont
            font.pixelSize: 17
        }
        // Value: every character that changes rolls like the clock (old one leaves upwards, new one comes up from below).
        // Counted from the right, so units stay under units and tens under tens.
        Item {
            id: osdValText
            transform: Translate { x: hub.islandBar.fxX(hub.islandBar.pOsd, 2, 1) }
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: Math.round(rootWindow.fsBody * 1.8)
            clip: true
            readonly property string full: self.osdMuted ? "muted" : "%" + self.osdVal

            Row {
                anchors.right: parent.right
                height: parent.height
                layoutDirection: Qt.RightToLeft
                Repeater {
                    model: osdValText.full.length
                    delegate: Item {
                        id: valCh
                        required property int index
                        readonly property string cur: osdValText.full.charAt(osdValText.full.length - 1 - index)
                        property string shown: ""
                        property string old: ""
                        property real roll: 1
                        readonly property real dist: osdValText.height / 2 + rootWindow.fsBody
                        width: vNew.implicitWidth
                        height: osdValText.height
                        onCurChanged: {
                            if (shown === "" || cur === shown) return;
                            old = shown;
                            shown = cur;
                            valRoll.restart();
                        }
                        Component.onCompleted: shown = cur
                        NumberAnimation { id: valRoll; target: valCh; property: "roll"; from: 0; to: 1; duration: rootWindow.ui(300); easing.type: Easing.OutCubic }

                        Text {
                            visible: valCh.roll < 1
                            text: valCh.old
                            y: (valCh.height - height) / 2 - valCh.dist * valCh.roll
                            color: rootWindow.themeFg
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsBody
                        }
                        Text {
                            id: vNew
                            text: valCh.shown
                            y: (valCh.height - height) / 2 + valCh.dist * (1 - valCh.roll)
                            color: rootWindow.themeFg
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            font.pixelSize: rootWindow.fsBody
                        }
                    }
                }
            }
        }
        Rectangle {
            anchors.left: osdIcon.right
            transform: Translate { y: hub.islandBar.fxY(hub.islandBar.pOsd, 1, 1) }
            anchors.leftMargin: 12
            anchors.right: osdValText.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            height: 8
            radius: 4
            color: Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.2)
            clip: true
            Rectangle {
                width: parent.width * (self.osdMuted ? 0 : self.osdVal) / 100
                height: parent.height
                radius: 4
                color: rootWindow.themeAccent
                Behavior on width { NumberAnimation { duration: rootWindow.ui(120); easing.type: Easing.OutCubic } }
            }
        }
    }

    // ---------------------------------------------------------------------
    // IslandPanelTransient
    // While the launcher / control center / power menu is open the island cannot morph into a toast or a volume / brightness
    // indicator (it is busy), so they appear as a small card right BELOW the open window instead.
    // (The control center's General tab already has the volume and brightness sliders: no indicator there, see showOsdFor().)
    // ---------------------------------------------------------------------
    component IslandPanelTransient: Item {
        id: self
        required property var rootWindow
        required property var hub

        readonly property bool wantToast: rootWindow.anyPanel && rootWindow.panelOpen && rootWindow.notifications.hasToast
        readonly property bool wantOsd: rootWindow.anyPanel && rootWindow.panelOpen && !rootWindow.notifications.hasToast && rootWindow.osdVisible
                                        && !(rootWindow.ccVisible && rootWindow.ccTab === "main")
        readonly property bool active: wantToast || wantOsd
        // keep showing the last kind while the card fades out
        property string mode: "toast"
        onWantToastChanged: { if (wantToast) mode = "toast"; }
        onWantOsdChanged: { if (wantOsd && !wantToast) mode = "osd"; }

        readonly property bool isToast: mode === "toast"
        readonly property var t: rootWindow.notifications.current
        readonly property int osdVal: rootWindow.osdKind === "volume" ? rootWindow.volume.volumeValue : (parseInt(rootWindow.backlight.brightnessText) || 0)
        readonly property bool osdMuted: rootWindow.osdKind === "volume" && rootWindow.volume.volumeMuted

        anchors.horizontalCenter: parent.horizontalCenter
        y: hub.islandBar.y + hub.islandBar.height * hub.islandWindow.sc + Math.round(10 * hub.islandWindow.sc)
        // size 0 while nothing is shown, so the card never eats mouse input (it is part of the window's input mask)
        width: card.opacity > 0.01 ? card.width : 0
        height: card.opacity > 0.01 ? card.height : 0
        scale: hub.islandWindow.sc
        transformOrigin: Item.Top

        // for the blur region in IslandWindow (null while the card is not visible)
        readonly property var blurItem: card.visible ? card : null

        Rectangle {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            width: self.isToast ? 400 : 300
            height: self.isToast ? 76 : 44
            radius: self.isToast ? rootWindow.radiusL : 22
            color: hub.islandBar.color
            ShadowRings { z: -1; anchors.fill: parent; host: rootWindow; cornerRadius: card.radius }
            opacity: self.active ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: rootWindow.ui(180); easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: rootWindow.ui(160); easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: rootWindow.ui(160); easing.type: Easing.OutCubic } }
            transform: Translate { y: self.active ? 0 : -10; Behavior on y { NumberAnimation { duration: rootWindow.ui(180); easing.type: Easing.OutCubic } } }

            // ---------------- toast ----------------
            Item {
                anchors.fill: parent
                visible: self.isToast
                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: parent.height - 30
                    radius: 2
                    color: self.t.crit ? "#F38BA8" : rootWindow.themeAccent
                }
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 30
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Row {
                        spacing: 8
                        Text { text: self.t.app; color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall }
                        Text { text: self.t.time; color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall }
                    }
                    Text {
                        width: parent.width
                        text: self.t.summary
                        color: rootWindow.themeAccent
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsBody
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: self.t.body
                        visible: text !== ""
                        color: rootWindow.themeFg
                        opacity: 0.75
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                        elide: Text.ElideRight
                    }
                }
                // single click closes after a short delay (to allow a double click), double click opens the detail, right click closes at once
                Timer { id: closeTimer; property int tid: -1; interval: 450; repeat: false; onTriggered: rootWindow.notifications.dismiss(tid) }
                MouseArea {
                    anchors.fill: parent
                    enabled: self.isToast && self.active
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: rootWindow.notifications.hovered = true
                    onExited: rootWindow.notifications.hovered = false
                    onClicked: (mouse) => {
                        var tid = self.t.id;
                        if (mouse.button === Qt.RightButton) { closeTimer.stop(); rootWindow.notifications.dismiss(tid); }
                        else { closeTimer.tid = tid; closeTimer.restart(); }
                    }
                    onDoubleClicked: (mouse) => {
                        closeTimer.stop();
                        var it = self.t;
                        rootWindow.notifications.dismiss(it.id);
                        rootWindow.openNotifDetail(it);
                    }
                }
            }

            // ---------------- volume / brightness indicator ----------------
            Item {
                anchors.fill: parent
                visible: !self.isToast
                Text {
                    id: osdIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: rootWindow.osdKind === "volume" ? rootWindow.volume.volumeIcon() : "\uDB80\uDCE0"
                    color: rootWindow.themeAccent
                    font.family: rootWindow.iconFont
                    font.pixelSize: 17
                }
                Text {
                    id: osdValue
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    horizontalAlignment: Text.AlignRight
                    text: self.osdMuted ? "muted" : self.osdVal + "%"
                    color: rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsBody
                }
                Rectangle {
                    anchors.left: osdIcon.right
                    anchors.leftMargin: 12
                    anchors.right: osdValue.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    height: 8
                    radius: 4
                    color: Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.2)
                    clip: true
                    Rectangle {
                        width: parent.width * (self.osdMuted ? 0 : self.osdVal) / 100
                        height: parent.height
                        radius: 4
                        color: rootWindow.themeAccent
                        Behavior on width { NumberAnimation { duration: rootWindow.ui(120); easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // IslandLauncher
    // ---------------------------------------------------------------------
    component IslandLauncher: Item {
        id: self
        required property var rootWindow
        required property var hub

        // fixed size = the size of the open island, so the layout does not reflow while the island grows / shrinks
        anchors.top: parent.top
        anchors.topMargin: 44
        anchors.horizontalCenter: parent.horizontalCenter
        width: 560 - 24
        height: hub.islandBar.launcherContentHeight

        // Driven by the island state (see CONTENT CHOREOGRAPHY): the body glides in from the bottom edge, the search row from the
        // top edge (see below), with a fade on top. Leaving is fast and never overlaps another content.
        readonly property bool live: hub.islandBar.state === "launcher"
        visible: live || hub.islandBar.pLauncher > 0
        enabled: live
        opacity: hub.islandBar.fxOp(hub.islandBar.pLauncher, 0)
        transform: Translate { y: hub.islandBar.fxY(hub.islandBar.pLauncher, 1, 1) }
        clip: hub.islandBar.pLauncher >= 0.999

        onLiveChanged: {
            if (live) {
                // a quick close + reopen could still find the old query in the field
                islandLauncherInput.text = "";
                // drop any scroll offset retained from the previous, possibly longer, list
                islandAppListView.positionViewAtBeginning();
                islandDirList.positionViewAtBeginning();
                // focus only after enabled / visible have been updated
                Qt.callLater(function() { islandLauncherInput.forceActiveFocus(); });
                self.applyPrefill();
            }
        }

        // TOGGLE_NAVI_SEARCH opens the launcher with "m/" already typed (music mode)
        function applyPrefill() {
            if (!live || rootWindow.launcherPrefill === "") return;
            islandLauncherInput.text = rootWindow.launcherPrefill;
            islandLauncherInput.cursorPosition = islandLauncherInput.text.length;
            rootWindow.launcherPrefill = "";
        }
        Connections { target: rootWindow; function onLauncherPrefillChanged() { self.applyPrefill(); } }
        // The query is emptied ONLY once the island is fully gone (visible == live || pLauncher > 0 becomes false
        // exactly when pLauncher hits 0, i.e. when the fade-out has finished). Clearing it any earlier resets
        // launcherMode to "app" with an empty query, which regrows the result list to its full height while the
        // island is still fading out - that made the content flash back on screen mid-close (fxOutMs + 30 is not
        // guaranteed to match the real pLauncher animation, which is why the timer-based clear flickered).
        // A reopen clears the field in onLiveChanged above, so nothing stale can survive until the next open.
        onVisibleChanged: { if (!visible) islandLauncherInput.text = ""; }   // safety net: pLauncher reached 0

        Column {
            anchors.fill: parent
            spacing: 0

            // ---- search row ----
            Rectangle {
                // the body moves from the bottom; this row cancels that and comes from the top instead
                transform: Translate { y: hub.islandBar.fxY(hub.islandBar.pLauncher, 0, -0.55) - hub.islandBar.fxY(hub.islandBar.pLauncher, 1, 1) }
                width: parent.width
                height: 44
                radius: rootWindow.radiusM
                color: rootWindow.themeAltBg

                Text {
                    id: modeChip
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: rootWindow.launcherMode === "calc" ? I18n.tr("Calc") : (rootWindow.launcherMode === "ddg" ? I18n.tr("Web") : (rootWindow.launcherMode === "dir" ? I18n.tr("Files") : (rootWindow.launcherMode === "cmd" ? I18n.tr("Cmd") : (rootWindow.launcherMode === "kill" ? I18n.tr("Kill") : (rootWindow.launcher.launcherQuery.charAt(0) === "\\" ? I18n.tr("Panel") : (rootWindow.launcher.launcherIsClip ? I18n.tr("Clip") : (rootWindow.launcher.launcherIsNavi ? I18n.tr("Music") : I18n.tr("Apps"))))))))
                    color: rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                }
                TextInput {
                    id: islandLauncherInput
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: modeChip.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 36
                    color: rootWindow.themeFg
                    font.pixelSize: rootWindow.fsTitle
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    readOnly: hub.islandBar.launcherTypingBlocked
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: hub.islandBar.launcherTypingBlocked ? "…" : I18n.tr("Search…")
                        color: rootWindow.themeMuted
                        font.pixelSize: rootWindow.fsTitle
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        visible: islandLauncherInput.text === ""
                    }

                    onTextChanged: {
                        var t = text;
                        var trimmed = t.trim();
                        rootWindow.launcher.launcherQuery = t;
                        islandAppListView.currentIndex = 0;
                        if (t.length > 0 && t[0] === ">") {
                            rootWindow.launcherMode = "cmd";
                        } else if (/^kill\//i.test(t)) {
                            rootWindow.launcherMode = "kill";
                        } else if (t.length > 0 && t[0] === "~") {
                            var expanded = rootWindow.homeDir + t.substring(1);
                            rootWindow.launcherMode = "dir";
                            var lastSlash = expanded.lastIndexOf("/");
                            var searchPath = expanded.substring(0, lastSlash + 1);
                            if (rootWindow.dirProc.targetPath !== searchPath) {
                                rootWindow.dirProc.targetPath = searchPath;
                                rootWindow.dirProc.running = true;
                            }
                            islandDirList.currentIndex = 0;
                        } else if (t.length > 0 && t[0] === "/") {
                            rootWindow.launcherMode = "dir";
                            var lastSlash2 = t.lastIndexOf("/");
                            var searchPath2 = t.substring(0, lastSlash2 + 1);
                            if (rootWindow.dirProc.targetPath !== searchPath2) {
                                rootWindow.dirProc.targetPath = searchPath2;
                                rootWindow.dirProc.running = true;
                            }
                            islandDirList.currentIndex = 0;
                        } else if (trimmed.length >= 2 && trimmed.substring(0, 2) === "D ") {
                            rootWindow.launcherMode = "ddg";
                        } else if (/^[\d+\-*\/().\s]+$/.test(trimmed) && trimmed.length > 0 && !/[a-zA-Z]/.test(trimmed)) {
                            rootWindow.launcherMode = "calc";
                            rootWindow.mathResult = rootWindow.launcher.safeEval(trimmed);
                        } else {
                            rootWindow.launcherMode = "app";
                        }
                    }
                    Keys.onReturnPressed: {
                        if (hub.islandBar.launcherTypingBlocked) return;
                        if (rootWindow.launcher.launcherIsNavi && rootWindow.launcher.naviFlush()) return;     // music: Enter right after typing searches first
                        if (rootWindow.launcherMode === "cmd") {
                            rootWindow.commands.runLauncherCmd(text.substring(1));
                            rootWindow.launcherVisible = false;
                        } else if (rootWindow.launcherMode === "kill") {
                            rootWindow.commands.killApp(text.replace(/^kill\/\s*/i, ""));
                            rootWindow.launcherVisible = false;
                        } else if (rootWindow.launcherMode === "app") {
                            var res = rootWindow.launcher.launcherResults;
                            if (res.length > 0) {
                                var selIdx = islandAppListView.currentIndex >= 0 ? islandAppListView.currentIndex : 0;
                                rootWindow.launcher.launchResult(res[selIdx]);
                            }
                        } else if (rootWindow.launcherMode === "ddg" && text.length > 2) {
                            rootWindow.webProc.queryText = text.substring(2);
                            rootWindow.webProc.running = true;
                            rootWindow.launcherVisible = false;
                        } else if (rootWindow.launcherMode === "dir") {
                            var rawText = text[0] === "~" ? rootWindow.homeDir + text.substring(1) : text;
                            var lastSep = rawText.lastIndexOf("/");
                            var filterTerm = rawText.substring(lastSep + 1).toLowerCase();
                            var fd = rootWindow.launcherItems.filter(function(i) { return i.toLowerCase().includes(filterTerm); });
                            if (fd.length > 0) {
                                var sel = fd[islandDirList.currentIndex >= 0 ? islandDirList.currentIndex : 0];
                                var fullPath = rootWindow.dirProc.targetPath + sel;
                                if (sel.endsWith("/")) {
                                    var newPath = text[0] === "~"
                                        ? "~" + fullPath.substring(rootWindow.homeDir.length)
                                        : fullPath;
                                    islandLauncherInput.text = newPath;
                                } else {
                                    rootWindow.openFileProc.filePath = fullPath;
                                    rootWindow.openFileProc.running = true;
                                    rootWindow.launcherVisible = false;
                                }
                            }
                        } else if (rootWindow.launcherMode === "calc") {
                            rootWindow.launcherVisible = false;
                        }
                    }
                    Keys.onUpPressed: {
                        if (hub.islandBar.launcherTypingBlocked) return;
                        if (rootWindow.launcherMode === "app") islandAppListView.decrementCurrentIndex();
                        else if (rootWindow.launcherMode === "dir") islandDirList.decrementCurrentIndex();
                    }
                    Keys.onDownPressed: {
                        if (hub.islandBar.launcherTypingBlocked) return;
                        if (rootWindow.launcherMode === "app") islandAppListView.incrementCurrentIndex();
                        else if (rootWindow.launcherMode === "dir") islandDirList.incrementCurrentIndex();
                    }
                    Keys.onEscapePressed: {
                        rootWindow.launcherVisible = false;
                    }
                }
            }

            Item { width: parent.width; height: 8; visible: hub.islandBar.launcherContentHeight > 70 }

            // ---- app results ----
            ListView {
                id: islandAppListView
                width: parent.width
                height: Math.min(count * 44, 308)
                Behavior on height { NumberAnimation { duration: rootWindow.ui(150); easing.type: Easing.OutCubic } }
                clip: true
                visible: rootWindow.launcherMode === "app" && count > 0
                currentIndex: 0
                model: rootWindow.launcher.launcherResults
                delegate: Rectangle {
                    id: appRow
                    width: islandAppListView.width
                    height: 44
                    radius: rootWindow.radiusM
                    property bool cur: islandAppListView.currentIndex === index
                    color: cur ? Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.14) : "transparent"
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }

                    Item {
                        id: appIconBox
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        Image {
                            id: appIconImg
                            anchors.fill: parent
                            source: modelData.icon !== "" ? Quickshell.iconPath(modelData.icon, true) : ""
                            sourceSize: Qt.size(56, 56)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            visible: status === Image.Ready
                        }
                    }
                    Column {
                        anchors.left: appIconBox.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            width: parent.width
                            text: modelData.name
                            color: appRow.cur ? rootWindow.themeAccent : rootWindow.themeFg
                            font.pixelSize: rootWindow.fsBody
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: modelData.sub
                            color: rootWindow.themeMuted
                            font.pixelSize: rootWindow.fsSmall - 1
                            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                            elide: Text.ElideRight
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onEntered: islandAppListView.currentIndex = index
                        onClicked: rootWindow.launcher.launchResult(modelData)
                    }
                }
            }

            // ---- shell command:  > command ----
            Item {
                width: parent.width
                height: 44
                visible: rootWindow.launcherMode === "cmd"
                Text {
                    property string c: islandLauncherInput.text.substring(1).trim()
                    text: c !== "" ? I18n.tr("Run: ") + c : I18n.tr("Type a command and press Enter (opens in kitty, GUI apps start directly)")
                    color: rootWindow.themeAccent
                    font.pixelSize: rootWindow.fsBody
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    elide: Text.ElideRight
                    width: parent.width - 28
                }
            }

            // ---- kill/ name :  killall -9, fallback pkill -9 ----
            Item {
                width: parent.width
                height: 44
                visible: rootWindow.launcherMode === "kill"
                Text {
                    property string n: islandLauncherInput.text.replace(/^kill\/\s*/i, "").trim()
                    text: n !== "" ? "killall -9 " + n + I18n.tr("   (fallback: pkill -9)") : I18n.tr("kill/ <app name>   ->   killall -9, then pkill -9")
                    color: "#F38BA8"
                    font.pixelSize: rootWindow.fsBody
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    elide: Text.ElideRight
                    width: parent.width - 28
                }
            }

            // ---- calculator ----
            Item {
                width: parent.width
                height: 44
                visible: rootWindow.launcherMode === "calc"
                Text {
                    text: "= " + rootWindow.mathResult
                    color: rootWindow.themeAccent
                    font.pixelSize: 22
                    font.bold: true
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                }
            }

            // ---- web ----
            Item {
                width: parent.width
                height: 44
                visible: rootWindow.launcherMode === "ddg"
                Text {
                    text: "SearXNG: " + islandLauncherInput.text.substring(2)
                    color: rootWindow.themeAccent
                    font.pixelSize: rootWindow.fsBody
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    elide: Text.ElideRight
                    width: parent.width - 28
                }
            }

            // ---- files ----
            ListView {
                id: islandDirList
                visible: rootWindow.launcherMode === "dir"
                width: parent.width
                height: Math.min(count * 36, 308)
                Behavior on height { NumberAnimation { duration: rootWindow.ui(150); easing.type: Easing.OutCubic } }
                clip: true
                currentIndex: 0
                model: {
                    var raw = islandLauncherInput.text;
                    var expanded = (raw.length > 0 && raw[0] === "~") ? rootWindow.homeDir + raw.substring(1) : raw;
                    var lastSep = expanded.lastIndexOf("/");
                    var ft = expanded.substring(lastSep + 1).toLowerCase();
                    return rootWindow.launcherItems.filter(function(i) { return i.toLowerCase().includes(ft); });
                }
                delegate: Rectangle {
                    width: islandDirList.width
                    height: 36
                    radius: rootWindow.radiusM
                    color: islandDirList.currentIndex === index ? Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.14) : "transparent"
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        text: modelData
                        color: islandDirList.currentIndex === index ? rootWindow.themeAccent : rootWindow.themeFg
                        font.pixelSize: rootWindow.fsBody
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onEntered: islandDirList.currentIndex = index
                        onClicked: {
                            var fullPath = rootWindow.dirProc.targetPath + modelData;
                            if (modelData.endsWith("/")) {
                                var prefix = islandLauncherInput.text[0] === "~" ? "~" : "";
                                var displayPath = prefix
                                    ? "~" + fullPath.substring(rootWindow.homeDir.length)
                                    : fullPath;
                                islandLauncherInput.text = displayPath;
                            } else {
                                rootWindow.openFileProc.filePath = fullPath;
                                rootWindow.openFileProc.running = true;
                                rootWindow.launcherVisible = false;
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // IslandPower
    // ---------------------------------------------------------------------
    component IslandPower: Item {
        id: self
        required property var rootWindow
        required property var hub

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: 440
        height: 148

        // Driven by the island state (see CONTENT CHOREOGRAPHY): every button glides in from its own nearest edge
        // (left, top, bottom, right), one after the other, see the delegate below.
        readonly property bool live: hub.islandBar.state === "power"
        visible: live || hub.islandBar.pPower > 0
        enabled: live
        clip: true

        property int powerIndex: 0

        onLiveChanged: {
            if (live) {
                powerIndex = 0;
                Qt.callLater(function() { self.forceActiveFocus(); });
            }
        }

        Keys.enabled: rootWindow.powerVisible
        Keys.onLeftPressed: powerIndex = (powerIndex + 3) % 4
        Keys.onRightPressed: powerIndex = (powerIndex + 1) % 4
        Keys.onReturnPressed: rootWindow.tiles.powerActivate(powerIndex)
        Keys.onEscapePressed: rootWindow.powerVisible = false

        Row {
            anchors.centerIn: parent
            spacing: 10
            Repeater {
                model: rootWindow.powerModel
                delegate: Item {
                    width: 92
                    height: 96
                    property bool sel: self.powerIndex === index
                    opacity: hub.islandBar.fxOp(hub.islandBar.pPower, index)
                    transform: Translate {
                        x: hub.islandBar.fxX(hub.islandBar.pPower, index, index === 0 ? -1 : (index === 3 ? 1 : 0))
                        y: hub.islandBar.fxY(hub.islandBar.pPower, index, index === 1 ? -1 : (index === 2 ? 1 : 0))
                    }

                    Rectangle {
                        id: pBtn
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 72
                        height: 72
                        radius: 18
                        scale: parent.sel ? 1.06 : 1.0
                        color: parent.sel ? rootWindow.themeAccent : rootWindow.themeAltBg
                        Behavior on scale { NumberAnimation { duration: rootWindow.ui(200); easing.type: Easing.OutBack; easing.overshoot: 3.0 } }
                        Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            color: parent.parent.sel ? rootWindow.themeOnAccent : rootWindow.themeAccent
                            font.pixelSize: 28
                            font.family: rootWindow.iconFont
                        }
                    }
                    Text {
                        anchors.top: pBtn.bottom
                        anchors.topMargin: 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.tr(modelData.label)
                        color: parent.sel ? rootWindow.themeAccent : rootWindow.themeMuted
                        font.pixelSize: rootWindow.fsSmall
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onEntered: self.powerIndex = index
                        onClicked: rootWindow.tiles.powerActivate(index)
                    }
                }
            }
        }
    }
}
