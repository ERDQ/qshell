import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data
import qs.widgets

// ---------------------------------------------------------------------
// CcSystemPage    (was CcSystemPage.qml)
// Control center > "fetch" tab (id "sys"): the output of fetch (https://github.com/areofyl/fetch): the distro logo as a spinning 3D relief
// with live system info. The drawing / running is in widgets/FetchView.qml (shared with the lock screen); this file is the frame around it and the
// "not installed" help. The binary is searched once at start by Core.qml > Core17LockClipboard (rootWindow.fetch.fetchBinPath). The logo size is a
// setting: Config > Extras > "fetch logo size (System tab)".
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.ccStrip.bottom
    anchors.topMargin: 12
    anchors.left: parent.left
    anchors.right: parent.right
    height: 270
    visible: rootWindow.ccPage === "sys"

    property bool installing: false
    property bool installFailed: false
    property string installLog: ""

    readonly property bool active: visible && rootWindow.ccVisible
    // checking | missing | installing | ready | failed
    readonly property string phase: installing ? "installing"
        : !rootWindow.fetch.fetchBinChecked ? "checking"
        : rootWindow.fetch.fetchBinPath === "" ? "missing"
        : fv.failed ? "failed" : "ready"

    onActiveChanged: { if (active && !rootWindow.fetch.fetchBinChecked) rootWindow.fetch.findFetch(); }

    readonly property string installScript:
        'set -e; d=$(mktemp -d); trap \'rm -rf "$d"\' EXIT; ' +
        'echo "cloning ..."; git clone --depth 1 -q https://github.com/areofyl/fetch "$d/fetch"; cd "$d/fetch"; ' +
        'echo "building ..."; make -s 2>&1 | tail -n 3; ' +
        'echo "installing to ~/.local/bin ..."; PREFIX="$HOME/.local" make -s install; echo done'

    Process {
        id: installProc
        command: ["sh", "-c", self.installScript]
        stdout: SplitParser { onRead: (d) => self.addLog(d) }
        stderr: SplitParser { onRead: (d) => self.addLog(d) }
        onExited: (code, status) => {
            self.installing = false;
            self.installFailed = code !== 0;
            if (code === 0) { rootWindow.fetch.fetchBinChecked = false; rootWindow.fetch.findFetch(); }
        }
    }

    function addLog(d) {
        var l = (installLog === "" ? [] : installLog.split("\n"));
        l.push(String(d).substring(0, 140));
        if (l.length > 5) l = l.slice(l.length - 5);
        installLog = l.join("\n");
    }

    Rectangle {
        id: term
        anchors.fill: parent
        radius: rootWindow.radiusL - 4
        color: rootWindow.themeAltBg
        clip: true

        // the fetch screen
        FetchView {
            id: fv
            anchors.fill: parent
            anchors.margins: 10
            rootWindow: self.rootWindow
            fetchBin: rootWindow.fetch.fetchBinPath
            shadeMode: rootWindow.fetch.fetchShadeOf(rootWindow.fetch.fetchShadeCc)
            maxFps: rootWindow.fetch.fetchFpsCc
            run: self.active && self.phase === "ready"
            fontPx: 11                                         // the text keeps its normal size ...
            cellH: 13
            sizeMul: rootWindow.fetch.fetchSizePct / 100 * 0.94     // ... only the LOGO is 6 % smaller than the automatic size (its tips touched the edge)
            interactive: true
            showHint: false
            logoColor: rootWindow.fetch.fetchColorOf(rootWindow.fetch.fetchColCc, rootWindow.themeFg)
            recolorLogo: rootWindow.fetch.fetchColCc !== "auto"
        }

        // starting
        Text {
            anchors.centerIn: parent
            visible: self.phase === "checking" || (self.phase === "ready" && !fv.gotFrame)
            text: self.phase === "checking" ? I18n.tr("Looking for fetch ...") : I18n.tr("Starting fetch ...")
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }

        // not installed / installing / broken
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 20, 520)
            spacing: 8
            visible: self.phase === "missing" || self.phase === "installing" || self.phase === "failed"

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: self.phase === "failed" ? I18n.tr("fetch keeps stopping right after it starts")
                    : self.phase === "installing" ? I18n.tr("Installing fetch ...")
                    : self.installFailed ? I18n.tr("Could not install fetch") : I18n.tr("fetch is not installed")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
                font.bold: true
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                visible: self.phase !== "installing"
                text: self.phase === "failed"
                    ? I18n.tr("It needs `script` (util-linux). Run it by hand to see the error: fetch --frames 5")
                    : I18n.tr("This tab shows fetch (github.com/areofyl/fetch): your distro logo as a spinning 3D relief with live system info.\nArch: yay -S fetch-git      Or build it right here (needs git, make and gcc):")
                color: rootWindow.themeFg
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WrapAnywhere
                visible: self.installLog !== "" && (self.phase === "installing" || self.installFailed)
                text: self.installLog
                color: self.installFailed ? "#F38BA8" : rootWindow.themeMuted
                font.family: rootWindow.iconFont
                font.pixelSize: 10
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                visible: self.phase !== "installing"

                Rectangle {
                    visible: self.phase !== "failed"
                    width: instTxt.implicitWidth + 28
                    height: 28
                    radius: rootWindow.radiusM
                    color: instMouse.containsMouse ? Qt.lighter(rootWindow.themeAccent, 1.12) : rootWindow.themeAccent
                    Text {
                        id: instTxt
                        anchors.centerIn: parent
                        text: I18n.tr("Build & install to ~/.local/bin")
                        color: rootWindow.themeOnAccent
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                        font.bold: true
                    }
                    MouseArea {
                        id: instMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { self.installLog = ""; self.installFailed = false; self.installing = true; installProc.running = true; }
                    }
                }
                Rectangle {
                    width: chkTxt.implicitWidth + 28
                    height: 28
                    radius: rootWindow.radiusM
                    color: chkMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeBg
                    Text {
                        id: chkTxt
                        anchors.centerIn: parent
                        text: I18n.tr("Check again")
                        color: rootWindow.themeFg
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                    }
                    MouseArea {
                        id: chkMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { fv.failed = false; fv.quickExits = 0; rootWindow.fetch.fetchBinChecked = false; rootWindow.fetch.findFetch(); }
                    }
                }
            }
        }
    }
}
