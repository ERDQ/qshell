    // Appended to a COPY of shell.qml by tests/behaviour.sh. Prints "T ok <name>" / "T FAIL <name>" and "T DONE".
    Item {
        id: probe
        function check(name, got, want) {
            var g = JSON.stringify(got), w = JSON.stringify(want === undefined ? true : want);
            console.log(g === w ? "T ok " + name : "T FAIL " + name + ": got " + g + ", want " + w);
        }
        property var steps: [
            function() {
                probe.check("calculator", shell.launcher.safeEval("2+3*(4-1)"), "11");
                probe.check("calculator rejects code", shell.launcher.safeEval("alert(1)"), "...");
                var n = shell.phraseBook.phrases.length;
                shell.phraseBook.addPhrase("  one  "); shell.phraseBook.addPhrase("one"); shell.phraseBook.addPhrase("two");
                probe.check("phrases: trimmed, no duplicates", shell.phraseBook.phrases.slice(n), ["one", "two"]);
                shell.phraseBook.removePhrase(n);
                probe.check("phrases: remove", shell.phraseBook.phrases.slice(n), ["two"]);
                shell.clipboard.clipHistory = [];
                shell.clipboard.clipAdd("a"); shell.clipboard.clipAdd("b"); shell.clipboard.clipAdd("a"); shell.clipboard.clipAdd("   ");
                probe.check("clipboard: newest first, no duplicates, no blanks", shell.clipboard.clipHistory, ["a", "b"]);
                for (var i = 0; i < 80; i++) shell.clipboard.clipAdd("entry " + i);
                probe.check("clipboard: limited", shell.clipboard.clipHistory.length, shell.clipboard.clipMax);
                shell.volume.setVolume(250); probe.check("volume: upper limit", shell.volume.volumeValue, 100);
                shell.volume.changeVolume(-300); probe.check("volume: lower limit", shell.volume.volumeValue, 0);
                var before = shell.notifications.history.length;
                shell.pushNotification("Test", "hello", "world", false);
                probe.check("notification reaches the history", shell.notifications.history.length, before + 1);
                shell.langChoice = "tr"; probe.check("Turkish", I18n.tr("Timer"), "Zamanlayıcı");
                shell.langChoice = "en"; probe.check("English", I18n.tr("Timer"), "Timer");
                var playing = "Sink Input #1\n\tCorked: no\n\tMute: no\n\t\tapplication.name = \"Browser\"\n@@PLAYERS@@\n";
                probe.check("screensaver waits for other sound", shell.screenLock.audioPlaying(playing));
                probe.check("screensaver ignores the Navidrome client", shell.screenLock.audioPlaying(playing.replace("Browser", "qs-navidrome")), false);
                probe.check("screensaver ignores paused sound", shell.screenLock.audioPlaying(playing.replace("Corked: no", "Corked: yes")), false);
                shell.hyprAnim.parseHyprAnim("hl.animation({ leaf = \"workspaces\", enabled = true, speed = 2.5, style = \"slide\" })");
                probe.check("hyprland.lua animation is read", [shell.hyprAnim.hyprLoaded, shell.hyprAnim.hyprWsSpeed, shell.hyprAnim.hyprWsStyle], [true, 2.5, "slide"]);
                Object.keys(shell.pillFracMap).forEach(function(k) { shell.reportPill(k, 1); });
                shell.reportPill("gone", 0); shell.forgetPill("gone");
                probe.check("an unplugged monitor is forgotten", shell.pillFrac, 1);
                shell.server.setSrvTarget("someone@example"); probe.check("server host name", shell.server.srvHost, "example");
                shell.pillWidth = 144; shell.volume.sliderDragging = false; shell.matugen.matugenScheme = "scheme-vibrant";
                shell.saveSettings();
                modeBefore = [shell.autoHideIsland, shell.islandHoverOnly];
                poke.running = true;
            },
            function() {},
            function() {
                probe.check("a command through the FIFO is obeyed", JSON.stringify([shell.autoHideIsland, shell.islandHoverOnly]) !== JSON.stringify(probe.modeBefore));
                read.running = true;
            },
            function() {},
            function() {
                ["main", "sys", "wifi", "bt", "nd", "sw", "server", "phr"].forEach(function(t) { shell.ccVisible = true; shell.ccTab = t; });
                shell.ccVisible = false;
            }
        ]
        property var modeBefore: []
        property int at: 0
        property var pages: ["themes", "colors", "fx", "font", "anim", "island", "widgets", "wp", "auto", "general", "conn", "extras"]
        Timer {
            interval: 700; repeat: true; running: true
            onTriggered: {
                if (probe.at < probe.steps.length) {
                    try { probe.steps[probe.at](); } catch (e) { console.log("T FAIL step " + probe.at + ": " + e); }
                } else if (probe.at - probe.steps.length < probe.pages.length) {
                    shell.configVisible = true; shell.cfgSub = probe.pages[probe.at - probe.steps.length];
                } else if (probe.at === probe.steps.length + probe.pages.length) {
                    shell.configVisible = false; shell.wallpaperPickerVisible = true;
                } else if (probe.at === probe.steps.length + probe.pages.length + 1) {
                    shell.wallpaperPickerVisible = false; shell.screenLock.lockStart();
                } else if (probe.at === probe.steps.length + probe.pages.length + 3) {
                    shell.screenLock.lockStop();
                } else if (probe.at === probe.steps.length + probe.pages.length + 5) {
                    console.log("T DONE"); running = false;
                }
                probe.at++;
            }
        }
        Process { id: poke; command: ["bash", "-c", "echo ISLAND_MODE > \"$XDG_RUNTIME_DIR/qs-shell/fifo\""] }
        Process {
            id: read
            command: ["bash", "-c", "cd \"$XDG_RUNTIME_DIR\" && stat -c %a qs-shell qs-shell/fifo qs-shell/lock_fifo qs-shell/clip_fifo; grep -E '^(pillw|mgscheme|srvtarget)=' \"$HOME/.config/qs-shell/config\"; stat -c %a \"$HOME/.config/qs-shell/config\""]
            stdout: StdioCollector { onStreamFinished: {
                var l = this.text.trim().split("\n");
                probe.check("FIFOs are private", l.slice(0, 4), ["700", "600", "600", "600"]);
                probe.check("settings are written", l.slice(4, l.length - 1).sort(), ["mgscheme=scheme-vibrant", "pillw=144", "srvtarget=someone@example"]);
                probe.check("settings file is private", l[l.length - 1], "600");
            } }
        }
    }
}
