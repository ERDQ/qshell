# qs-longcmd.fish
# Sends a notification (notify-send -> Quickshell island) when a command ran longer than N seconds.
#
#   source ~/.config/quickshell/scripts/qs-longcmd.fish      # put this in ~/.config/fish/config.fish
#
# Vars (set BEFORE sourcing):
#   QS_LONGCMD_THRESHOLD   seconds, default 6
#   QS_LONGCMD_IGNORE      list of command names to skip (interactive programs etc.)

status is-interactive; or return 0
type -q notify-send; or return 0

set -q QS_LONGCMD_THRESHOLD; or set -g QS_LONGCMD_THRESHOLD 6
set -q QS_LONGCMD_IGNORE; or set -g QS_LONGCMD_IGNORE vim nvim vi nano micro emacs less more man top htop btop ssh mosh tmux screen fzf yazi ranger lf mc watch journalctl tail tig lazygit k9s cmus ncmpcpp

function __qs_lc_pre --on-event fish_preexec
    set -g __qs_lc_t0 (date +%s)
end

function __qs_lc_post --on-event fish_postexec
    set -l rc $status
    set -q __qs_lc_t0; or return 0
    set -l secs (math (date +%s) - $__qs_lc_t0)
    set -e __qs_lc_t0
    test $secs -ge $QS_LONGCMD_THRESHOLD; or return 0

    set -l cmd (string trim -- $argv[1])
    set -l words (string split ' ' -- $cmd)
    set -l first $words[1]
    if contains -- $first sudo doas time command env; and test (count $words) -ge 2
        set first $words[2]
    end
    set first (string replace -r '^.*/' '' -- $first)
    contains -- $first $QS_LONGCMD_IGNORE; and return 0

    if test $secs -ge 3600
        set dur (math --scale=0 $secs / 3600)"h "(math --scale=0 $secs % 3600 / 60)"m"
    else if test $secs -ge 60
        set dur (math --scale=0 $secs / 60)"m "(math $secs % 60)"s"
    else
        set dur "$secs"s
    end

    set cmd (string shorten -m 100 -- $cmd)
    if test $rc -eq 0
        notify-send -a Terminal -i utilities-terminal "Done · $dur" "$cmd" >/dev/null 2>&1
    else
        notify-send -a Terminal -i dialog-error "Failed (exit $rc) · $dur" "$cmd" >/dev/null 2>&1
    end
end
