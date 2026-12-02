import QtQuick
import Quickshell
import Quickshell.Io

// ---------------------------------------------------------------------
// WeatherService - current weather and the next change (Open-Meteo). One instance, rootWindow.weather.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Weather (Open-Meteo, no API key). The location is taken from your IP once and cached in
    //      ~/.cache/qs_weather_loc as "latitude longitude" (edit or delete that file to change it). ----
    property bool wxOk: false

    property string wxNowIcon: ""

    property int wxNowTemp: 0

    property string wxNowDesc: ""

    property bool wxNextOk: false

    property string wxNextIcon: ""

    property int wxNextTemp: 0

    property string wxNextTime: ""

    property string wxNextDesc: ""

    function wxCategory(code) {
        if (code <= 1) return "clear";
        if (code === 2) return "partly";
        if (code === 3) return "cloudy";
        if (code === 45 || code === 48) return "fog";
        if (code >= 51 && code <= 57) return "drizzle";
        if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82)) return "rain";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "snow";
        if (code >= 95) return "storm";
        return "cloudy";
    }

    function wxIcon(code, isDay) {
        var c = wxCategory(code);
        if (c === "clear") return mod.host.glyph(isDay ? 0xF0599 : 0xF0594);
        if (c === "partly") return mod.host.glyph(isDay ? 0xF0595 : 0xF0F31);
        if (c === "cloudy") return mod.host.glyph(0xF0590);
        if (c === "fog") return mod.host.glyph(0xF0591);
        if (c === "drizzle") return mod.host.glyph(0xF0597);
        if (c === "rain") return mod.host.glyph((code === 65 || code === 67 || code === 82) ? 0xF0596 : 0xF0597);
        if (c === "snow") return mod.host.glyph(0xF0598);
        return mod.host.glyph(0xF0593);
    }

    function wxText(code) {
        var c = wxCategory(code);
        var names = { clear: "Clear", partly: "Partly cloudy", cloudy: "Cloudy", fog: "Fog", drizzle: "Drizzle", rain: "Rain", snow: "Snow", storm: "Thunderstorm" };
        return names[c];
    }

    function wxParse(txt) {
        try {
            var o = JSON.parse(txt);
            var cur = o.current;
            var h = o.hourly;
            var code = cur.weather_code;
            var cat = wxCategory(code);
            wxNowIcon = wxIcon(code, cur.is_day === 1);
            wxNowTemp = Math.round(cur.temperature_2m);
            wxNowDesc = wxText(code);
            wxNextOk = false;
            for (var i = 0; i < h.time.length; i++) {
                if (h.time[i] <= cur.time) continue;          // local ISO strings compare correctly as text
                if (wxCategory(h.weather_code[i]) !== cat) {
                    wxNextIcon = wxIcon(h.weather_code[i], h.is_day[i] === 1);
                    wxNextTemp = Math.round(h.temperature_2m[i]);
                    wxNextTime = h.time[i].substring(11, 16);
                    wxNextDesc = wxText(h.weather_code[i]);
                    wxNextOk = true;
                    break;
                }
            }
            wxOk = true;
        } catch (e) {
            wxTimer.interval = 120000;      // no network / bad answer: try again in 2 minutes
            wxTimer.restart();
        }
    }

    Process {
        id: wxProc
        command: ["bash", "-c",
            "f=\"$HOME/.cache/qs_weather_loc\";" +
            "[ -s \"$f\" ] || curl -fsS --max-time 8 https://ipwho.is/ 2>/dev/null | jq -r 'select(.success == true) | [.latitude, .longitude] | map(tostring) | join(\" \")' > \"$f\" 2>/dev/null;" +
            "[ -s \"$f\" ] || { rm -f \"$f\"; exit 0; };" +
            "read la lo < \"$f\";" +
            "curl -fsS --max-time 10 \"https://api.open-meteo.com/v1/forecast?latitude=$la&longitude=$lo&current=temperature_2m,weather_code,is_day&hourly=temperature_2m,weather_code,is_day&forecast_days=3&timezone=auto\" 2>/dev/null"
        ]
        stdout: StdioCollector { onStreamFinished: mod.wxParse(this.text) }
    }

    Timer {
        id: wxTimer
        interval: 3000
        repeat: true
        running: true
        onTriggered: { interval = 1200000; if (!wxProc.running) wxProc.running = true; }
    }
}
