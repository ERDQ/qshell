pragma Singleton
import QtQuick
import Quickshell

// =========================================================================
//  Data.qml - the shell's constant data, one singleton (use it as `Data.<name>`).
//    Scripts  shell scripts that the Process objects run
//    Presets  colour presets, keyboard modes, animation / effect tables
//    Strings  day / month names, labels, tab and tile models, shell notifications
// =========================================================================
Singleton {
    id: root

    // #####################################################################
    // #  Scripts
    // #####################################################################
    // The longer shell scripts are files in scripts/; run them as ["bash", Data.script("name.sh")].
    function script(name) { return Quickshell.shellPath("scripts/" + name); }

    // Stops the awww daemon (an mp4 wallpaper is drawn by another program now, so awww would only waste memory)
    readonly property string awwwStopScript: "for b in awww swww; do command -v $b >/dev/null 2>&1 && $b kill >/dev/null 2>&1; pkill -x ${b}-daemon >/dev/null 2>&1; done; exit 0"

    // #####################################################################
    // #  Presets
    // #####################################################################
    readonly property var kbColorModes: [ { t: "Off" }, { t: "From theme" }, { t: "From wallpaper" } ]   // aula

    // Effects whose color the firmware honours. 6 (Colourful) and 8 (Spectrum) are rainbow-only, so they are not offered.   // aula
    // >>> aula
    readonly property var kbModeList: [
        { id: 1,  name: "Static" },     { id: 2,  name: "Single On" },  { id: 3,  name: "Single Off" }, { id: 4,  name: "Glittering" },
        { id: 5,  name: "Falling" },    { id: 7,  name: "Breath" },     { id: 9,  name: "Outward" },    { id: 10, name: "Scrolling" },
        { id: 11, name: "Rolling" },    { id: 12, name: "Rotating" },   { id: 13, name: "Explode" },    { id: 14, name: "Launch" },
        { id: 15, name: "Ripples" },    { id: 16, name: "Flowing" },    { id: 17, name: "Pulsating" },  { id: 18, name: "Tilt" },
        { id: 19, name: "Shuttle" }
    ]
    // <<< aula

    // 250 ready-made colors: 25 columns x 10 rows (first column neutrals, then 24 hues; rows go light -> pastel -> muted -> dark)   // aula
    // >>> aula
    readonly property var kbPalette: {
        var out = [];
        var neutral = ["#ffffff", "#e3e3e3", "#c7c7c7", "#ababab", "#8f8f8f", "#737373", "#575757", "#3d3d3d", "#fff4e0", "#dfeaff"];
        var rows = [[1.0, 0.86], [1.0, 0.74], [1.0, 0.62], [1.0, 0.50], [1.0, 0.40], [0.9, 0.30], [0.60, 0.72], [0.50, 0.56], [0.40, 0.42], [0.75, 0.20]];
        for (var r = 0; r < rows.length; r++) {
            out.push(neutral[r]);
            for (var c = 0; c < 24; c++)
                out.push(Qt.hsla(c / 24, rows[r][0], rows[r][1], 1.0).toString());
        }
        return out;
    }
    // <<< aula

    // =====================================================================
    //  [09] COLOR PRESETS
    //       Accent and background swatches, merged palettes and the preset themes (Configuration > Colors / Themes).
    // =====================================================================
    readonly property var accentBase: [
        "#ffffff", "#ff6b6b", "#f87171", "#ff5555", "#fb4934", "#ff9e64", "#d08770", "#fab387", "#ffa94d", "#e0af68", "#fb923c", "#fe8019",
        "#f9e2af", "#ebcb8b", "#ffd43b", "#fabd2f", "#fbbf24", "#facc15", "#d79921", "#b8bb26", "#a3be8c", "#9ece6a", "#a3e635", "#8ec07c",
        "#a6e3a1", "#69db7c", "#4ade80", "#83a598", "#94e2d5", "#73daca", "#34d399", "#2dd4bf", "#8fbcbb", "#3bc9db", "#7dcfff", "#89dceb",
        "#88c0d0", "#38bdf8", "#22d3ee", "#89b4fa", "#60a5fa", "#81a1c1", "#b4befe", "#7aa2f7", "#748ffc", "#818cf8", "#bb9af7", "#a78bfa",
        "#cba6f7", "#c084fc", "#e879f9", "#da77f2", "#f5c2e7", "#b48ead", "#ff79c6", "#f472b6", "#f38ba8", "#fb7185", "#d3869b", "#bf616a"
    ]

    readonly property var themePresets: [
        { id: "mocha-mauve", name: "Mocha Mauve", bg: "#1e1e2e", accent: "#cba6f7" },
        { id: "mocha-blue", name: "Mocha Blue", bg: "#1e1e2e", accent: "#89b4fa" },
        { id: "mocha-red", name: "Mocha Red", bg: "#1e1e2e", accent: "#f38ba8" },
        { id: "mocha-green", name: "Mocha Green", bg: "#1e1e2e", accent: "#a6e3a1" },
        { id: "mocha-peach", name: "Mocha Peach", bg: "#1e1e2e", accent: "#fab387" },
        { id: "mocha-pink", name: "Mocha Pink", bg: "#1e1e2e", accent: "#f5c2e7" },
        { id: "mocha-teal", name: "Mocha Teal", bg: "#1e1e2e", accent: "#94e2d5" },
        { id: "mocha-yellow", name: "Mocha Yellow", bg: "#1e1e2e", accent: "#f9e2af" },
        { id: "mocha-lavender", name: "Mocha Lavender", bg: "#1e1e2e", accent: "#b4befe" },
        { id: "mocha-sky", name: "Mocha Sky", bg: "#1e1e2e", accent: "#89dceb" },
        { id: "macchiato-mauve", name: "Macchiato Mauve", bg: "#24273a", accent: "#c6a0f6" },
        { id: "macchiato-blue", name: "Macchiato Blue", bg: "#24273a", accent: "#8aadf4" },
        { id: "macchiato-red", name: "Macchiato Red", bg: "#24273a", accent: "#ed8796" },
        { id: "macchiato-green", name: "Macchiato Green", bg: "#24273a", accent: "#a6da95" },
        { id: "macchiato-peach", name: "Macchiato Peach", bg: "#24273a", accent: "#f5a97f" },
        { id: "macchiato-pink", name: "Macchiato Pink", bg: "#24273a", accent: "#f5bde6" },
        { id: "macchiato-teal", name: "Macchiato Teal", bg: "#24273a", accent: "#8bd5ca" },
        { id: "frappe-mauve", name: "Frappe Mauve", bg: "#303446", accent: "#ca9ee6" },
        { id: "frappe-blue", name: "Frappe Blue", bg: "#303446", accent: "#8caaee" },
        { id: "frappe-red", name: "Frappe Red", bg: "#303446", accent: "#e78284" },
        { id: "frappe-green", name: "Frappe Green", bg: "#303446", accent: "#a6d189" },
        { id: "frappe-peach", name: "Frappe Peach", bg: "#303446", accent: "#ef9f76" },
        { id: "frappe-pink", name: "Frappe Pink", bg: "#303446", accent: "#f4b8e4" },
        { id: "latte-mauve", name: "Latte Mauve", bg: "#eff1f5", accent: "#8839ef" },
        { id: "latte-blue", name: "Latte Blue", bg: "#eff1f5", accent: "#1e66f5" },
        { id: "latte-red", name: "Latte Red", bg: "#eff1f5", accent: "#d20f39" },
        { id: "latte-green", name: "Latte Green", bg: "#eff1f5", accent: "#40a02b" },
        { id: "latte-peach", name: "Latte Peach", bg: "#eff1f5", accent: "#fe640b" },
        { id: "tokyo-night-blue", name: "Tokyo Night Blue", bg: "#1a1b26", accent: "#7aa2f7" },
        { id: "tokyo-night-purple", name: "Tokyo Night Purple", bg: "#1a1b26", accent: "#bb9af7" },
        { id: "tokyo-night-cyan", name: "Tokyo Night Cyan", bg: "#1a1b26", accent: "#7dcfff" },
        { id: "tokyo-night-green", name: "Tokyo Night Green", bg: "#1a1b26", accent: "#9ece6a" },
        { id: "tokyo-night-orange", name: "Tokyo Night Orange", bg: "#1a1b26", accent: "#ff9e64" },
        { id: "tokyo-night-red", name: "Tokyo Night Red", bg: "#1a1b26", accent: "#f7768e" },
        { id: "tokyo-storm-blue", name: "Tokyo Storm Blue", bg: "#24283b", accent: "#7aa2f7" },
        { id: "tokyo-storm-purple", name: "Tokyo Storm Purple", bg: "#24283b", accent: "#bb9af7" },
        { id: "tokyo-storm-cyan", name: "Tokyo Storm Cyan", bg: "#24283b", accent: "#7dcfff" },
        { id: "tokyo-day-blue", name: "Tokyo Day Blue", bg: "#d5d6db", accent: "#34548a" },
        { id: "tokyo-day-purple", name: "Tokyo Day Purple", bg: "#d5d6db", accent: "#5a4a78" },
        { id: "dracula-pink", name: "Dracula Pink", bg: "#282a36", accent: "#ff79c6" },
        { id: "dracula-purple", name: "Dracula Purple", bg: "#282a36", accent: "#bd93f9" },
        { id: "dracula-green", name: "Dracula Green", bg: "#282a36", accent: "#50fa7b" },
        { id: "dracula-cyan", name: "Dracula Cyan", bg: "#282a36", accent: "#8be9fd" },
        { id: "dracula-orange", name: "Dracula Orange", bg: "#282a36", accent: "#ffb86c" },
        { id: "dracula-red", name: "Dracula Red", bg: "#282a36", accent: "#ff5555" },
        { id: "dracula-yellow", name: "Dracula Yellow", bg: "#282a36", accent: "#f1fa8c" },
        { id: "nord-frost", name: "Nord Frost", bg: "#2e3440", accent: "#88c0d0" },
        { id: "nord-blue", name: "Nord Blue", bg: "#2e3440", accent: "#81a1c1" },
        { id: "nord-green", name: "Nord Green", bg: "#2e3440", accent: "#a3be8c" },
        { id: "nord-yellow", name: "Nord Yellow", bg: "#2e3440", accent: "#ebcb8b" },
        { id: "nord-orange", name: "Nord Orange", bg: "#2e3440", accent: "#d08770" },
        { id: "nord-red", name: "Nord Red", bg: "#2e3440", accent: "#bf616a" },
        { id: "nord-purple", name: "Nord Purple", bg: "#2e3440", accent: "#b48ead" },
        { id: "gruvbox-yellow", name: "Gruvbox Yellow", bg: "#282828", accent: "#fabd2f" },
        { id: "gruvbox-orange", name: "Gruvbox Orange", bg: "#282828", accent: "#fe8019" },
        { id: "gruvbox-red", name: "Gruvbox Red", bg: "#282828", accent: "#fb4934" },
        { id: "gruvbox-green", name: "Gruvbox Green", bg: "#282828", accent: "#b8bb26" },
        { id: "gruvbox-aqua", name: "Gruvbox Aqua", bg: "#282828", accent: "#8ec07c" },
        { id: "gruvbox-blue", name: "Gruvbox Blue", bg: "#282828", accent: "#83a598" },
        { id: "gruvbox-purple", name: "Gruvbox Purple", bg: "#282828", accent: "#d3869b" },
        { id: "gruvbox-hard-yellow", name: "Gruvbox Hard Yellow", bg: "#1d2021", accent: "#fabd2f" },
        { id: "gruvbox-hard-orange", name: "Gruvbox Hard Orange", bg: "#1d2021", accent: "#fe8019" },
        { id: "gruvbox-hard-green", name: "Gruvbox Hard Green", bg: "#1d2021", accent: "#b8bb26" },
        { id: "gruvbox-light-orange", name: "Gruvbox Light Orange", bg: "#fbf1c7", accent: "#af3a03" },
        { id: "gruvbox-light-blue", name: "Gruvbox Light Blue", bg: "#fbf1c7", accent: "#076678" },
        { id: "gruvbox-light-green", name: "Gruvbox Light Green", bg: "#fbf1c7", accent: "#79740e" },
        { id: "rose-pine-rose", name: "Rose Pine Rose", bg: "#191724", accent: "#ebbcba" },
        { id: "rose-pine-iris", name: "Rose Pine Iris", bg: "#191724", accent: "#c4a7e7" },
        { id: "rose-pine-foam", name: "Rose Pine Foam", bg: "#191724", accent: "#9ccfd8" },
        { id: "rose-pine-gold", name: "Rose Pine Gold", bg: "#191724", accent: "#f6c177" },
        { id: "rose-pine-love", name: "Rose Pine Love", bg: "#191724", accent: "#eb6f92" },
        { id: "rose-pine-moon-rose", name: "Rose Pine Moon Rose", bg: "#232136", accent: "#ea9a97" },
        { id: "rose-pine-moon-iris", name: "Rose Pine Moon Iris", bg: "#232136", accent: "#c4a7e7" },
        { id: "rose-pine-moon-foam", name: "Rose Pine Moon Foam", bg: "#232136", accent: "#9ccfd8" },
        { id: "rose-pine-moon-gold", name: "Rose Pine Moon Gold", bg: "#232136", accent: "#f6c177" },
        { id: "rose-pine-dawn-iris", name: "Rose Pine Dawn Iris", bg: "#faf4ed", accent: "#907aa9" },
        { id: "rose-pine-dawn-rose", name: "Rose Pine Dawn Rose", bg: "#faf4ed", accent: "#d7827e" },
        { id: "rose-pine-dawn-pine", name: "Rose Pine Dawn Pine", bg: "#faf4ed", accent: "#286983" },
        { id: "kanagawa-wave", name: "Kanagawa Wave", bg: "#1f1f28", accent: "#7e9cd8" },
        { id: "kanagawa-sakura", name: "Kanagawa Sakura", bg: "#1f1f28", accent: "#d27e99" },
        { id: "kanagawa-spring", name: "Kanagawa Spring", bg: "#1f1f28", accent: "#98bb6c" },
        { id: "kanagawa-carp", name: "Kanagawa Carp", bg: "#1f1f28", accent: "#e6c384" },
        { id: "kanagawa-orange", name: "Kanagawa Orange", bg: "#1f1f28", accent: "#ffa066" },
        { id: "kanagawa-violet", name: "Kanagawa Violet", bg: "#1f1f28", accent: "#957fb8" },
        { id: "kanagawa-dragon-blue", name: "Kanagawa Dragon Blue", bg: "#181616", accent: "#8ba4b0" },
        { id: "kanagawa-dragon-orange", name: "Kanagawa Dragon Orange", bg: "#181616", accent: "#b6927b" },
        { id: "kanagawa-dragon-green", name: "Kanagawa Dragon Green", bg: "#181616", accent: "#87a987" },
        { id: "everforest-green", name: "Everforest Green", bg: "#2d353b", accent: "#a7c080" },
        { id: "everforest-aqua", name: "Everforest Aqua", bg: "#2d353b", accent: "#83c092" },
        { id: "everforest-blue", name: "Everforest Blue", bg: "#2d353b", accent: "#7fbbb3" },
        { id: "everforest-yellow", name: "Everforest Yellow", bg: "#2d353b", accent: "#dbbc7f" },
        { id: "everforest-orange", name: "Everforest Orange", bg: "#2d353b", accent: "#e69875" },
        { id: "everforest-red", name: "Everforest Red", bg: "#2d353b", accent: "#e67e80" },
        { id: "everforest-purple", name: "Everforest Purple", bg: "#2d353b", accent: "#d699b6" },
        { id: "everforest-light-green", name: "Everforest Light Green", bg: "#fdf6e3", accent: "#8da101" },
        { id: "everforest-light-blue", name: "Everforest Light Blue", bg: "#fdf6e3", accent: "#3a94c5" },
        { id: "one-dark-blue", name: "One Dark Blue", bg: "#282c34", accent: "#61afef" },
        { id: "one-dark-green", name: "One Dark Green", bg: "#282c34", accent: "#98c379" },
        { id: "one-dark-purple", name: "One Dark Purple", bg: "#282c34", accent: "#c678dd" },
        { id: "one-dark-red", name: "One Dark Red", bg: "#282c34", accent: "#e06c75" },
        { id: "one-dark-yellow", name: "One Dark Yellow", bg: "#282c34", accent: "#e5c07b" },
        { id: "one-dark-cyan", name: "One Dark Cyan", bg: "#282c34", accent: "#56b6c2" },
        { id: "one-light-blue", name: "One Light Blue", bg: "#fafafa", accent: "#4078f2" },
        { id: "one-light-purple", name: "One Light Purple", bg: "#fafafa", accent: "#a626a4" },
        { id: "solarized-dark-cyan", name: "Solarized Dark Cyan", bg: "#002b36", accent: "#2aa198" },
        { id: "solarized-dark-blue", name: "Solarized Dark Blue", bg: "#002b36", accent: "#268bd2" },
        { id: "solarized-dark-yellow", name: "Solarized Dark Yellow", bg: "#002b36", accent: "#b58900" },
        { id: "solarized-dark-orange", name: "Solarized Dark Orange", bg: "#002b36", accent: "#cb4b16" },
        { id: "solarized-dark-magenta", name: "Solarized Dark Magenta", bg: "#002b36", accent: "#d33682" },
        { id: "solarized-dark-green", name: "Solarized Dark Green", bg: "#002b36", accent: "#859900" },
        { id: "solarized-dark-violet", name: "Solarized Dark Violet", bg: "#002b36", accent: "#6c71c4" },
        { id: "solarized-light-blue", name: "Solarized Light Blue", bg: "#fdf6e3", accent: "#268bd2" },
        { id: "solarized-light-magenta", name: "Solarized Light Magenta", bg: "#fdf6e3", accent: "#d33682" },
        { id: "solarized-light-orange", name: "Solarized Light Orange", bg: "#fdf6e3", accent: "#cb4b16" },
        { id: "material-teal", name: "Material Teal", bg: "#263238", accent: "#80cbc4" },
        { id: "material-blue", name: "Material Blue", bg: "#263238", accent: "#82aaff" },
        { id: "material-purple", name: "Material Purple", bg: "#263238", accent: "#c792ea" },
        { id: "material-green", name: "Material Green", bg: "#263238", accent: "#c3e88d" },
        { id: "material-orange", name: "Material Orange", bg: "#263238", accent: "#f78c6c" },
        { id: "material-ocean-blue", name: "Material Ocean Blue", bg: "#0f111a", accent: "#82aaff" },
        { id: "material-ocean-purple", name: "Material Ocean Purple", bg: "#0f111a", accent: "#c792ea" },
        { id: "material-ocean-cyan", name: "Material Ocean Cyan", bg: "#0f111a", accent: "#89ddff" },
        { id: "palenight-purple", name: "Palenight Purple", bg: "#292d3e", accent: "#c792ea" },
        { id: "palenight-blue", name: "Palenight Blue", bg: "#292d3e", accent: "#82aaff" },
        { id: "monokai-yellow", name: "Monokai Yellow", bg: "#272822", accent: "#e6db74" },
        { id: "monokai-green", name: "Monokai Green", bg: "#272822", accent: "#a6e22e" },
        { id: "monokai-pink", name: "Monokai Pink", bg: "#272822", accent: "#f92672" },
        { id: "monokai-blue", name: "Monokai Blue", bg: "#272822", accent: "#66d9ef" },
        { id: "monokai-orange", name: "Monokai Orange", bg: "#272822", accent: "#fd971f" },
        { id: "monokai-purple", name: "Monokai Purple", bg: "#272822", accent: "#ae81ff" },
        { id: "github-dark-blue", name: "GitHub Dark Blue", bg: "#0d1117", accent: "#58a6ff" },
        { id: "github-dark-green", name: "GitHub Dark Green", bg: "#0d1117", accent: "#3fb950" },
        { id: "github-dark-purple", name: "GitHub Dark Purple", bg: "#0d1117", accent: "#bc8cff" },
        { id: "github-dark-orange", name: "GitHub Dark Orange", bg: "#0d1117", accent: "#f0883e" },
        { id: "github-dark-red", name: "GitHub Dark Red", bg: "#0d1117", accent: "#ff7b72" },
        { id: "github-dimmed-blue", name: "GitHub Dimmed Blue", bg: "#22272e", accent: "#539bf5" },
        { id: "github-dimmed-green", name: "GitHub Dimmed Green", bg: "#22272e", accent: "#57ab5a" },
        { id: "github-light-blue", name: "GitHub Light Blue", bg: "#ffffff", accent: "#0969da" },
        { id: "github-light-green", name: "GitHub Light Green", bg: "#ffffff", accent: "#1a7f37" },
        { id: "ayu-dark-orange", name: "Ayu Dark Orange", bg: "#0b0e14", accent: "#e6b450" },
        { id: "ayu-dark-blue", name: "Ayu Dark Blue", bg: "#0b0e14", accent: "#59c2ff" },
        { id: "ayu-dark-green", name: "Ayu Dark Green", bg: "#0b0e14", accent: "#aad94c" },
        { id: "ayu-dark-purple", name: "Ayu Dark Purple", bg: "#0b0e14", accent: "#d2a6ff" },
        { id: "ayu-mirage-orange", name: "Ayu Mirage Orange", bg: "#1f2430", accent: "#ffcc66" },
        { id: "ayu-mirage-blue", name: "Ayu Mirage Blue", bg: "#1f2430", accent: "#73d0ff" },
        { id: "ayu-mirage-green", name: "Ayu Mirage Green", bg: "#1f2430", accent: "#d5ff80" },
        { id: "ayu-light-orange", name: "Ayu Light Orange", bg: "#fafafa", accent: "#ff9940" },
        { id: "ayu-light-blue", name: "Ayu Light Blue", bg: "#fafafa", accent: "#399ee6" },
        { id: "oceanic-next-blue", name: "Oceanic Next Blue", bg: "#1b2b34", accent: "#6699cc" },
        { id: "oceanic-next-teal", name: "Oceanic Next Teal", bg: "#1b2b34", accent: "#5fb3b3" },
        { id: "oceanic-next-green", name: "Oceanic Next Green", bg: "#1b2b34", accent: "#99c794" },
        { id: "oceanic-next-orange", name: "Oceanic Next Orange", bg: "#1b2b34", accent: "#f99157" },
        { id: "zenburn-yellow", name: "Zenburn Yellow", bg: "#3f3f3f", accent: "#f0dfaf" },
        { id: "zenburn-cyan", name: "Zenburn Cyan", bg: "#3f3f3f", accent: "#8cd0d3" },
        { id: "zenburn-pink", name: "Zenburn Pink", bg: "#3f3f3f", accent: "#dca3a3" },
        { id: "night-owl-blue", name: "Night Owl Blue", bg: "#011627", accent: "#82aaff" },
        { id: "night-owl-mint", name: "Night Owl Mint", bg: "#011627", accent: "#7fdbca" },
        { id: "night-owl-purple", name: "Night Owl Purple", bg: "#011627", accent: "#c792ea" },
        { id: "cobalt2-yellow", name: "Cobalt2 Yellow", bg: "#193549", accent: "#ffc600" },
        { id: "cobalt2-blue", name: "Cobalt2 Blue", bg: "#193549", accent: "#0088ff" },
        { id: "synthwave-pink", name: "Synthwave Pink", bg: "#262335", accent: "#ff7edb" },
        { id: "synthwave-cyan", name: "Synthwave Cyan", bg: "#262335", accent: "#36f9f6" },
        { id: "synthwave-yellow", name: "Synthwave Yellow", bg: "#262335", accent: "#fede5d" },
        { id: "horizon-orange", name: "Horizon Orange", bg: "#1c1e26", accent: "#fab795" },
        { id: "horizon-pink", name: "Horizon Pink", bg: "#1c1e26", accent: "#e95678" },
        { id: "horizon-cyan", name: "Horizon Cyan", bg: "#1c1e26", accent: "#25b0bc" },
        { id: "poimandres-mint", name: "Poimandres Mint", bg: "#1b1e28", accent: "#5de4c7" },
        { id: "poimandres-blue", name: "Poimandres Blue", bg: "#1b1e28", accent: "#add7ff" },
        { id: "poimandres-pink", name: "Poimandres Pink", bg: "#1b1e28", accent: "#d0679d" },
        { id: "moonlight-blue", name: "Moonlight Blue", bg: "#222436", accent: "#82aaff" },
        { id: "moonlight-purple", name: "Moonlight Purple", bg: "#222436", accent: "#c099ff" },
        { id: "moonlight-cyan", name: "Moonlight Cyan", bg: "#222436", accent: "#86e1fc" },
        { id: "carbonfox-blue", name: "Carbonfox Blue", bg: "#161616", accent: "#78a9ff" },
        { id: "carbonfox-pink", name: "Carbonfox Pink", bg: "#161616", accent: "#ee5396" },
        { id: "carbonfox-cyan", name: "Carbonfox Cyan", bg: "#161616", accent: "#33b1ff" },
        { id: "carbonfox-green", name: "Carbonfox Green", bg: "#161616", accent: "#42be65" },
        { id: "nightfox-blue", name: "Nightfox Blue", bg: "#192330", accent: "#719cd6" },
        { id: "nightfox-cyan", name: "Nightfox Cyan", bg: "#192330", accent: "#63cdcf" },
        { id: "nightfox-orange", name: "Nightfox Orange", bg: "#192330", accent: "#f4a261" },
        { id: "dawnfox-pink", name: "Dawnfox Pink", bg: "#faf4ed", accent: "#b4637a" },
        { id: "dawnfox-teal", name: "Dawnfox Teal", bg: "#faf4ed", accent: "#56949f" },
        { id: "iceberg-blue", name: "Iceberg Blue", bg: "#161821", accent: "#84a0c6" },
        { id: "iceberg-cyan", name: "Iceberg Cyan", bg: "#161821", accent: "#89b8c2" },
        { id: "iceberg-purple", name: "Iceberg Purple", bg: "#161821", accent: "#a093c7" },
        { id: "sonokai-yellow", name: "Sonokai Yellow", bg: "#2c2e34", accent: "#e7c664" },
        { id: "sonokai-green", name: "Sonokai Green", bg: "#2c2e34", accent: "#9ed072" },
        { id: "sonokai-blue", name: "Sonokai Blue", bg: "#2c2e34", accent: "#76cce0" },
        { id: "sonokai-red", name: "Sonokai Red", bg: "#2c2e34", accent: "#fc5d7c" },
        { id: "amoled-white", name: "AMOLED White", bg: "#000000", accent: "#ffffff" },
        { id: "amoled-red", name: "AMOLED Red", bg: "#000000", accent: "#ff5252" },
        { id: "amoled-green", name: "AMOLED Green", bg: "#000000", accent: "#69f0ae" },
        { id: "amoled-blue", name: "AMOLED Blue", bg: "#000000", accent: "#448aff" },
        { id: "amoled-purple", name: "AMOLED Purple", bg: "#000000", accent: "#b388ff" },
        { id: "amoled-orange", name: "AMOLED Orange", bg: "#000000", accent: "#ffab40" },
        { id: "amoled-cyan", name: "AMOLED Cyan", bg: "#000000", accent: "#18ffff" },
        { id: "amoled-pink", name: "AMOLED Pink", bg: "#000000", accent: "#ff80ab" },
        { id: "amoled-yellow", name: "AMOLED Yellow", bg: "#000000", accent: "#ffff8d" },
        { id: "charcoal-teal", name: "Charcoal Teal", bg: "#121212", accent: "#03dac6" },
        { id: "charcoal-purple", name: "Charcoal Purple", bg: "#121212", accent: "#bb86fc" },
        { id: "deep-ocean-aqua", name: "Deep Ocean", bg: "#0b1d3a", accent: "#4fd1c5" },
        { id: "deep-forest-mint", name: "Deep Forest", bg: "#1b2a1f", accent: "#86efac" },
        { id: "deep-plum-lilac", name: "Deep Plum", bg: "#2b1b3d", accent: "#d8b4fe" },
        { id: "deep-wine-rose", name: "Deep Wine", bg: "#3d1b1b", accent: "#fda4af" },
        { id: "deep-amber-amber", name: "Deep Amber", bg: "#3b2a14", accent: "#fcd34d" },
        { id: "deep-midnight-sky", name: "Deep Midnight", bg: "#0a2540", accent: "#7dd3fc" },
        { id: "deep-teal-aqua", name: "Deep Teal", bg: "#0d3b3b", accent: "#5eead4" },
        { id: "deep-moss-lime", name: "Deep Moss", bg: "#1f3d1f", accent: "#bef264" },
        { id: "deep-berry-pink", name: "Deep Berry", bg: "#3a1230", accent: "#f9a8d4" }
    ]

    readonly property var colorModes: [
        { t: "Off",        s: "Manual colors" },
        { t: "Accent",     s: "Only the accent" },
        { t: "Background", s: "Only the background" },
        { t: "Both",       s: "Accent + background" }
    ]

    readonly property var bgBase: [
        "#000000", "#0a0a0a", "#0d0d0d", "#121212", "#181818", "#1c1c1c", "#212121", "#262626", "#2b2b2b", "#3a3a3a", "#525252", "#4c566a",
        "#11111b", "#1e1e2e", "#313244", "#1a1b26", "#24283b", "#282a36", "#2e3440", "#191724", "#1f1f28", "#282c34", "#2d353b", "#282828",
        "#1d2021", "#002b36", "#0f172a", "#1e293b", "#18181b", "#1c1917", "#0b1d3a", "#0a2540", "#172554", "#1e1b4b", "#1d3f8f", "#4338ca",
        "#0f2a2a", "#0d3b3b", "#134e4a", "#0f766e", "#0e7490", "#1b2a1f", "#1f3d1f", "#14532d", "#15803d", "#2b1b3d", "#3b0764", "#7e22ce",
        "#3d1b1b", "#3a1230", "#4a044e", "#500724", "#431407", "#422006", "#3b2a14", "#2d1b2e", "#a16207", "#c2410c", "#b91c1c", "#be185d"
    ]

    readonly property var animSliderModel: [
        { key: "morph", label: "Open / close duration", min: 0,  max: 800,  step: 10 },
        { key: "over",  label: "Overshoot (OutBack easing, 0 = no bounce)", min: 0, max: 25, step: 1 },
        { key: "slide", label: "Slide-in duration",     min: 0,  max: 800,  step: 10 },
        { key: "content", label: "Content slide-in speed (menus, buttons)", min: 0, max: 800, step: 10 },
        { key: "dot",   label: "Desktop dot duration", min: 0,  max: 1200, step: 10 },
        { key: "ui",    label: "Small effects speed",   min: 25, max: 300,  step: 5 }
    ]

    readonly property var fontModel: [
        { key: "fsize",  label: "Font size",      min: 70, max: 150, step: 5 },
        { key: "fspace", label: "Letter spacing", min: -10, max: 30, step: 1 }
    ]

    // ---- Island (Config > Island) ----
    readonly property var islandPillModel: [
        { key: "pillw", label: "Pill width", min: 60, max: 260, step: 2 },
        { key: "pillh", label: "Pill height", min: 26, max: 64, step: 1 }
    ]

    readonly property var trackAnimModel: [
        { key: "trackms", label: "Animation duration (lower = faster)", min: 150, max: 1200, step: 10 }
    ]

    // ---- Config > Animations: lock screen speed ----
    readonly property var lockAnimModel: [
        { key: "lockspeed", label: "Screensaver animation speed (higher = faster)", min: 40, max: 300, step: 10 }
    ]

    // ---- Config > Wallpaper: awww transition speed (used when it does not follow the shell's animation speed) ----
    readonly property var wpAnimModel: [
        { key: "wpspeed", label: "Wallpaper transition speed (higher = faster)", min: 25, max: 400, step: 5 }
    ]

    // ---- Config > Extras ----
    readonly property var lockMinModel: [
        { key: "lockmin", label: "Start the screensaver after this many minutes without input", min: 1, max: 60, step: 1 }
    ]

    readonly property var lockLookModel: [
        { key: "lockblur", label: "Screensaver wallpaper blur (0 = sharp)", min: 0, max: 100, step: 5 },
        { key: "lockglow", label: "Screensaver clock glow (0 = off)", min: 0, max: 100, step: 5 }
    ]

    // fetch logo sizes (100 % = automatic size). The lock screen's one is only used when the logo is switched on.
    readonly property var fetchSizeModel: [
        { key: "fetchsize", label: "fetch tab logo size (control center)", min: 40, max: 250, step: 5 }
    ]
    readonly property var fetchWidgetSizeModel: [
        { key: "fetchwsize", label: "fetch desktop widget logo size", min: 40, max: 250, step: 5 }
    ]
    readonly property var lockFetchSizeModel: [
        { key: "lockfetchsize", label: "fetch logo size under the screensaver clock", min: 40, max: 250, step: 5 }
    ]

    readonly property var clipCountModel: [
        { key: "clipcount", label: "Entries listed when you type \"clipboard\"", min: 1, max: 30, step: 1 }
    ]

    // matugen scheme types (matugen image --type)
    readonly property var matugenSchemes: [
        { id: "scheme-tonal-spot", label: "Tonal Spot" },
        { id: "scheme-vibrant", label: "Vibrant" },
        { id: "scheme-expressive", label: "Expressive" },
        { id: "scheme-content", label: "Content" },
        { id: "scheme-fidelity", label: "Fidelity" },
        { id: "scheme-fruit-salad", label: "Fruit Salad" },
        { id: "scheme-rainbow", label: "Rainbow" },
        { id: "scheme-neutral", label: "Neutral" },
        { id: "scheme-monochrome", label: "Monochrome" },
        { id: "scheme-smart", label: "Smart" }
    ]

    // ---- Effects (glass / shadow) ----
    readonly property var fxBlurModel: [
        { key: "glass", label: "Glass opacity (lower = more see-through)", min: 30, max: 95, step: 1 }
    ]

    readonly property var fxBgModel: [
        { key: "bglight", label: "Background lightness", min: 4, max: 40, step: 1 },
        { key: "bgtint",  label: "Color tint strength",   min: 0, max: 100, step: 5 }
    ]

    readonly property var fxShadowModel: [
        { key: "shlevel", label: "Shadow intensity", min: 0, max: 100, step: 5 },
        { key: "shsize",  label: "Shadow size",      min: 8, max: 40,  step: 2 }
    ]

    readonly property var widgetDefaults: ({ day: { dx: 0, dy: -188 }, clock: { dx: 0, dy: 0 }, cava: { dx: 0, dy: 250 }, music: { dx: 0, dy: 112 },
                                            cpu: { dx: -700, dy: -270 }, ram: { dx: -700, dy: 0 }, gpu: { dx: -700, dy: 270 },
                                            fetch: { dx: 700, dy: 0 } })

    // #####################################################################
    // #  Strings
    // #####################################################################
    readonly property var _dayNames: I18n.lang === "tr" ? ["PAZAR","PAZARTESİ","SALI","ÇARŞAMBA","PERŞEMBE","CUMA","CUMARTESİ"] : ["SUNDAY","MONDAY","TUESDAY","WEDNESDAY","THURSDAY","FRIDAY","SATURDAY"]

    readonly property var _dayNamesEn: I18n.lang === "tr" ? ["Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi"] : ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    readonly property var _monthNamesEn: I18n.lang === "tr" ? ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"] : ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

    readonly property var _monthNamesUp: I18n.lang === "tr" ? ["OCAK", "ŞUBAT", "MART", "NİSAN", "MAYIS", "HAZİRAN", "TEMMUZ", "AĞUSTOS", "EYLÜL", "EKİM", "KASIM", "ARALIK"] : ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]

    readonly property var ccTileModel: [
        { id: "bt",        label: I18n.tr("Bluetooth") },
        { id: "dnd",       label: I18n.tr("Do Not Disturb") },
        { id: "night",     label: I18n.tr("Night Light") },
        { id: "ada",       label: I18n.tr("Island Mode") },
        { id: "wpaccent",  label: I18n.tr("Accent Color") },
        { id: "gamemode",  label: I18n.tr("Game Mode") }
    ]

    // extra tiles while laptop support is on
    readonly property var ccLaptopTiles: [
        { id: "profile",   label: I18n.tr("Power") }
    ]

    readonly property var powerModel: [
        { icon: "󰐥",   label: I18n.tr("Shut Down") },
        { icon: "󰜉", label: I18n.tr("Restart") },
        { icon: "󰗽",  label: I18n.tr("Log Out") },
        { icon: "󰌾",    label: I18n.tr("Screensaver") }
    ]

    readonly property var ccTopTabs: [
        { id: "main", label: I18n.tr("General"), aliases: "home overview" },
        { id: "sys", label: "fetch", aliases: "system cpu ram gpu fetch neofetch fastfetch logo" },
        { id: "wifi", label: "Wi-Fi", aliases: "wifi wi-fi wlan network internet ag baglanti kablosuz" },
        { id: "bt", label: I18n.tr("Bluetooth"), aliases: "bluetooth" },
        { id: "nd", label: I18n.tr("Navidrome"), aliases: "music muzik song sarki player subsonic" },
        { id: "sw", label: I18n.tr("Timer"), aliases: "timer clock stopwatch kronometre" },
        { id: "server", label: I18n.tr("Server"), aliases: "podman containers ssh" },
        { id: "phr", label: I18n.tr("Phrases"), aliases: "quote quotes sentence word text cumle kelime soz motivation" }
    ]

    readonly property var cfgSubTabs: [
        // group = the heading in the Config sidebar (the order here is the order there)
        { id: "themes", group: "APPEARANCE", label: I18n.tr("Themes"), aliases: "theme preset" },
        { id: "colors", group: "APPEARANCE", label: I18n.tr("Colors"), aliases: "color background accent" },
        { id: "fx", group: "APPEARANCE", label: I18n.tr("Effects"), aliases: "blur shadow glass" },
        { id: "font", group: "APPEARANCE", label: I18n.tr("Font"), aliases: "fonts typography" },
        { id: "anim", group: "APPEARANCE", label: I18n.tr("Animation"), aliases: "animations motion custom hyprland workspace" },
        { id: "island", group: "SHELL", label: I18n.tr("Island"), aliases: "pill width height size boyut genislik uzunluk song change animation speed fade sarki gecis animasyon hiz" },
        { id: "widgets", group: "SHELL", label: I18n.tr("Widgets"), aliases: "widget hide show desktop clock cava music cpu ram gpu system" },
        { id: "wp", group: "SHELL", label: I18n.tr("Picker"), aliases: "wallpaper picker" },
        { id: "auto", group: "SHELL", label: I18n.tr("Auto"), aliases: "wallpaper colors automatic keyboard rgb aula border window" },   // aula-or: { id: "auto", group: "SHELL", label: I18n.tr("Auto"), aliases: "wallpaper colors automatic border window" },
        { id: "general", group: "SYSTEM", label: I18n.tr("General"), aliases: "language dil turkce turkish english tr en wifi bluetooth tabs sekme config file ayar dosyasi" },
        { id: "conn", group: "SYSTEM", label: I18n.tr("Connections"), aliases: "ip address server ssh navidrome search adres sunucu baglanti" },
        { id: "extras", group: "SYSTEM", label: I18n.tr("Extras"), aliases: "matugen material you scheme lock screen screensaver kilit ekrani ekran koruyucu idle timeout bosta clipboard pano history gecmis cliphist" },
        { id: "kbmodes", group: "HARDWARE", label: I18n.tr("Keyboard Modes"), aliases: "keyboard klavye rgb aula led lighting mode effect efekt battery sarj pil" },   // aula
        { id: "kbcolors", group: "HARDWARE", label: I18n.tr("Keyboard Colors"), aliases: "keyboard klavye rgb aula led color palette renk" }   // aula
    ]

    readonly property var ndSubTabs: [
        { id: "player", label: I18n.tr("Player"), aliases: "music muzik player subsonic" },
        { id: "dl", label: I18n.tr("Song Download"), aliases: "download indir indirme sarki muzik youtube yt-dlp cover kapak" }
    ]

    readonly property var moodFaces: ["^_^", "._.", "T_T"]

    readonly property var moodLabels: [I18n.tr("Chilling"), I18n.tr("Working..."), I18n.tr("Struggling")]

    readonly property var moodColors: ["#A6E3A1", "#F9E2AF", "#F38BA8"]

    // ---- notifications sent by the shell itself ----
    readonly property string fontChangedTitle: "Font changed"
    function fontChangedBody(family) { return "The UI font is now " + family; }
}
