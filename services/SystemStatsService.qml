import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// SystemStatsService - CPU / RAM / temperature / GPU numbers and the CPU mood. One instance, rootWindow.sysStats.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- CPU / RAM / Temperature (while control center is open) ----
    property real cpuUsage: 0

    property real ramUsage: 0

    property real cpuTemp: -1

    property real cpuFreqGhz: -1

    property real ramUsedGb: 0

    property real ramTotalGb: 0

    property real gpuUsage: -1          // -1 = no supported GPU / no data

    property real gpuTemp: -1

    property real gpuVramUsedGb: -1

    property real gpuVramTotalGb: -1

    property string cpuModel: ""

    property int cpuThreads: 0

    property string gpuModel: ""

    property string gpuVendor: ""

    property real _lastCpuTotal: 0

    property real _lastCpuIdle: 0

    // Prints 4 lines: cpu counters, "memTotal memAvailable", temperature (C), average frequency (kHz).
    // Everything is read with bash builtins (`read`), so a tick starts ONE process instead of ~25 (cat / awk / subshells).
    Process {
        id: sysStatProc
        command: ["bash", Data.script("system-stats.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.split("\n");
                if (lines.length < 3) return;
                var f = lines[0].trim().split(/\s+/);
                var total = 0;
                for (var i = 1; i <= 8 && i < f.length; i++) total += parseInt(f[i]) || 0;
                var idle = (parseInt(f[4]) || 0) + (parseInt(f[5]) || 0);
                if (_lastCpuTotal > 0 && total > _lastCpuTotal) {
                    var u = (1 - (idle - _lastCpuIdle) / (total - _lastCpuTotal)) * 100;
                    cpuUsage = Math.max(0, Math.min(100, u));
                } else if (_lastCpuTotal === 0) {
                    sysQuickTimer.start();
                }
                _lastCpuTotal = total;
                _lastCpuIdle = idle;

                var mem = lines[1].trim().split(" ");
                var mt = parseFloat(mem[0]) || 0;
                var ma = parseFloat(mem[1]) || 0;
                if (mt > 0) {
                    ramUsage = (1 - ma / mt) * 100;
                    ramTotalGb = mt / 1048576;
                    ramUsedGb = (mt - ma) / 1048576;
                }

                var tv = parseInt(lines[2]);
                cpuTemp = isNaN(tv) ? -1 : tv;
                var fq = parseFloat(lines[3]);
                cpuFreqGhz = (isNaN(fq) || fq <= 0) ? -1 : fq / 1000000;
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: mod.host.ccVisible || mod.host.widgets.sysWidgetsOn
        triggeredOnStart: true
        onTriggered: {
            if (!sysStatProc.running) sysStatProc.running = true;
            if (mod.host.widgets.sysWidgetsOn && mod.nvidia === 0 && !gpuStatProc.running) gpuStatProc.running = true;
            if (mod.host.widgets.sysWidgetsOn && cpuModel === "" && !sysInfoProc.running) sysInfoProc.running = true;
        }
    }

    Timer { id: sysQuickTimer; interval: 600; repeat: false; onTriggered: { if (!sysStatProc.running) sysStatProc.running = true; } }

    // ---- GPU usage / temperature / VRAM (only while a CPU / RAM / GPU desktop widget is shown) ----
    // NVIDIA: ONE nvidia-smi stays running and prints a line every 2 s (no process start per sample).
    // Without nvidia-smi (or if it answers nothing) the timer above reads AMD's amdgpu sysfs files instead.
    // Intel iGPUs have no usage counter -> shown as N/A.
    property int nvidia: -1             // -1 = not known yet, 0 = no NVIDIA, 1 = the stream works

    property bool nvidiaPause: false    // short rest before a stream that ended is started again

    function gpuApply(u, t, vu, vt) {      // %, degrees C, MiB, MiB (as text or numbers)
        u = parseFloat(u); t = parseFloat(t); vu = parseFloat(vu); vt = parseFloat(vt);
        gpuUsage = (isNaN(u) || u < 0) ? -1 : Math.max(0, Math.min(100, u));
        gpuTemp = (isNaN(t) || t < 0) ? -1 : Math.round(t);
        gpuVramUsedGb = (isNaN(vu) || isNaN(vt) || vt <= 0) ? -1 : vu / 1024;
        gpuVramTotalGb = (isNaN(vt) || vt <= 0) ? -1 : vt / 1024;
    }

    Process {
        id: gpuStream
        running: mod.host.widgets.sysWidgetsOn && mod.nvidia !== 0 && !mod.nvidiaPause
        command: ["bash", "-c", "exec nvidia-smi -i 0 --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total --format=csv,noheader,nounits -l 2 2>/dev/null"]
        stdout: SplitParser {
            onRead: (line) => {
                var f = line.split(",");
                if (f.length !== 4) return;            // error texts have no four columns
                mod.nvidia = 1;
                mod.gpuApply(f[0], f[1], f[2], f[3]);
            }
        }
        onExited: {
            if (!mod.host.widgets.sysWidgetsOn) return;          // stopped by us
            if (mod.nvidia === 1) { mod.nvidiaPause = true; nvidiaRetry.restart(); }      // driver reload, suspend ...
            else mod.nvidia = 0;
        }
    }

    Timer { id: nvidiaRetry; interval: 10000; repeat: false; onTriggered: mod.nvidiaPause = false }

    Process {
        id: gpuStatProc
        command: ["bash", "-c",
            "for d in /sys/class/drm/card*/device; do [ -f $d/gpu_busy_percent ] || continue;" +
            "u=$(cat $d/gpu_busy_percent 2>/dev/null); t=-1;" +
            "for h in $d/hwmon/hwmon*; do v=$(cat $h/temp1_input 2>/dev/null); if [ -n \"$v\" ]; then t=$((v/1000)); break; fi; done;" +
            "vu=$(cat $d/mem_info_vram_used 2>/dev/null); vt=$(cat $d/mem_info_vram_total 2>/dev/null);" +
            "echo \"$u,$t,$((${vu:-0}/1048576)),$((${vt:-0}/1048576))\"; exit 0; done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var f = this.text.trim().split(",");
                if (f.length < 4) mod.gpuApply(-1, -1, -1, -1);
                else mod.gpuApply(f[0], f[1], f[2], f[3]);
            }
        }
    }

    // CPU / GPU model names (read once, the first time the System tab opens)
    Process {
        id: sysInfoProc
        command: ["bash", "-c",
            "echo \"cpu=$(awk -F: '/model name/{print $2; exit}' /proc/cpuinfo | sed -E 's/\\(R\\)|\\(TM\\)//g; s/ CPU//; s/ +/ /g; s/^ //')\";" +
            "echo \"threads=$(nproc)\";" +
            "g=$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -n1);" +
            "if [ -z \"$g\" ]; then g=$(lspci 2>/dev/null | grep -i -E 'vga|3d controller|display controller' | head -n1 | sed -E 's/^[^:]*:[^:]*: //; s/ \\(rev [0-9a-f]+\\)//');" +
            "case \"$g\" in *\\[*) g=$(echo \"$g\" | sed -E 's/.*\\[([^]]*)\\].*/\\1/');; esac; fi;" +
            "echo \"gpu=$g\";" +
            "case \"$g\" in *NVIDIA*|*GeForce*|*RTX*|*GTX*) echo vendor=NVIDIA;; *Radeon*|*AMD*|*ATI*) echo vendor=AMD;; *Intel*|*Arc*|*UHD*|*Iris*) echo vendor=Intel;; *) echo vendor=;; esac"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var idx = lines[i].indexOf("=");
                    if (idx < 0) continue;
                    var k = lines[i].substring(0, idx);
                    var v = lines[i].substring(idx + 1).trim();
                    if (k === "cpu") cpuModel = v;
                    else if (k === "threads") cpuThreads = parseInt(v) || 0;
                    else if (k === "gpu") gpuModel = v;
                    else if (k === "vendor") gpuVendor = v;
                }
            }
        }
    }

    // ---- CPU mood (smoothed load + temperature) ----
    property real cpuSmooth: 0

    onCpuUsageChanged: cpuSmooth = cpuSmooth * 0.6 + cpuUsage * 0.4

    readonly property int moodLevel: (cpuTemp >= 85 || cpuSmooth >= 70) ? 2 : ((cpuSmooth >= 35 || cpuTemp >= 75) ? 1 : 0)
}
