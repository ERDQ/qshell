import QtQuick
import Quickshell
import Quickshell.Io

// ---------------------------------------------------------------------
// PhraseService - the user's own words / sentences (Phrases tab); a random one is shown under Notifications.
// One instance, rootWindow.phraseBook.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host



    // ---- Phrases: words / sentences managed in the "Phrases" tab, one random one is shown under Notifications ----
    property var phrases: []

    property string ccPhrase: ""

    function pickPhrase() {
        if (phrases.length === 0) { ccPhrase = ""; return; }
        var i = Math.floor(Math.random() * phrases.length);
        if (phrases.length > 1 && phrases[i] === ccPhrase) i = (i + 1) % phrases.length;
        ccPhrase = phrases[i];
    }

    function addPhrase(t) {
        t = String(t).replace(/[\r\n]+/g, " ").trim();
        if (t === "") return;
        if (phrases.indexOf(t) >= 0) return;
        phrases = phrases.concat([t]);
        savePhrases();
        if (ccPhrase === "") pickPhrase();
    }

    function removePhrase(i) {
        if (i < 0 || i >= phrases.length) return;
        var a = phrases.slice();
        a.splice(i, 1);
        phrases = a;
        savePhrases();
        if (a.indexOf(ccPhrase) < 0) pickPhrase();
    }

    function savePhrases() { savePhrasesDebounce.restart(); }

    Timer {
        id: savePhrasesDebounce
        interval: 200
        repeat: false
        onTriggered: {
            if (savePhrasesProc.running) { restart(); return; }
            savePhrasesProc.data = mod.phrases.join("\n");
            savePhrasesProc.running = true;
        }
    }

    Process {
        id: savePhrasesProc
        property string data: ""
        command: ["bash", "-c", "mkdir -p \"$HOME/.config\" && printf '%s\\n' \"$PHRASE_DATA\" > \"$HOME/.config/qs_phrases.txt\""]
        environment: ({"PHRASE_DATA": data})
    }

    Process {
        id: loadPhrasesProc
        running: true
        command: ["bash", "-c", "cat \"$HOME/.config/qs_phrases.txt\" 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                var arr = this.text.split("\n").map(function(x) { return x.trim(); }).filter(function(x) { return x !== ""; });
                mod.phrases = arr;
                mod.pickPhrase();
            }
        }
    }
}
