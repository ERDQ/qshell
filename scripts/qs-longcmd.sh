# qs-longcmd.sh  (bash + zsh)
# Sends a notification (notify-send -> Quickshell island) when a command ran longer than N seconds.
#
#   source ~/.config/quickshell/scripts/qs-longcmd.sh        # put this in ~/.bashrc or ~/.zshrc
#
# Env (set BEFORE sourcing):
#   QS_LONGCMD_THRESHOLD   seconds, default 6
#   QS_LONGCMD_IGNORE      space separated command names to skip (interactive programs etc.)

[[ $- == *i* ]] || return 0
command -v notify-send >/dev/null 2>&1 || return 0
[[ -n ${__qs_lc_loaded-} ]] && return 0
__qs_lc_loaded=1

: "${QS_LONGCMD_THRESHOLD:=6}"
: "${QS_LONGCMD_IGNORE:=vim nvim vi nano micro emacs less more man top htop btop ssh mosh tmux screen fzf yazi ranger lf mc watch journalctl tail tig lazygit k9s cmus ncmpcpp}"

__qs_lc_cmd=""
__qs_lc_t0=0

# $1 = command line, $2 = exit code, $3 = seconds
__qs_lc_notify() {
    local cmd=$1 rc=$2 secs=$3 first rest dur
    (( secs >= QS_LONGCMD_THRESHOLD )) || return 0

    read -r first rest <<< "$cmd"
    case "$first" in sudo|doas|time|command|env) read -r first rest <<< "$rest" ;; esac
    first=${first##*/}
    case " $QS_LONGCMD_IGNORE " in *" $first "*) return 0 ;; esac

    if (( secs >= 3600 )); then dur="$((secs / 3600))h $((secs % 3600 / 60))m"
    elif (( secs >= 60 )); then dur="$((secs / 60))m $((secs % 60))s"
    else dur="${secs}s"; fi

    (( ${#cmd} > 100 )) && cmd="${cmd:0:100}..."

    if (( rc == 0 )); then
        ( notify-send -a Terminal -i utilities-terminal "Done · $dur" "$cmd" >/dev/null 2>&1 & )
    else
        ( notify-send -a Terminal -i dialog-error "Failed (exit $rc) · $dur" "$cmd" >/dev/null 2>&1 & )
    fi
}

if [[ -n ${BASH_VERSION-} ]]; then
    __qs_lc_ready=1     # non-empty while the prompt / PROMPT_COMMAND is running

    __qs_lc_debug() {   # DEBUG trap: first simple command of a command line arms the timer
        [[ -n ${COMP_LINE-} ]] && return 0
        [[ -n $__qs_lc_ready ]] && return 0
        [[ -n $__qs_lc_cmd ]] && return 0
        local h
        h=$(HISTTIMEFORMAT= builtin history 1)
        if [[ $h =~ ^[[:space:]]*[0-9]+[[:space:]]+(.*)$ ]]; then __qs_lc_cmd=${BASH_REMATCH[1]}; else __qs_lc_cmd=$BASH_COMMAND; fi
        __qs_lc_t0=${SECONDS%.*}
    }
    __qs_lc_post() {
        local rc=$?
        __qs_lc_ready=1
        if [[ -n $__qs_lc_cmd ]]; then
            local c=$__qs_lc_cmd
            __qs_lc_cmd=""
            __qs_lc_notify "$c" "$rc" "$(( ${SECONDS%.*} - __qs_lc_t0 ))"
        fi
        return $rc
    }
    __qs_lc_arm() { __qs_lc_ready=; }

    if [[ -n "$(trap -p DEBUG)" ]]; then
        echo "qs-longcmd: a DEBUG trap already exists (bash-preexec / atuin / ble.sh?), skipping." >&2
    else
        if [[ $(declare -p PROMPT_COMMAND 2>/dev/null) == "declare -a"* ]]; then
            PROMPT_COMMAND=(__qs_lc_post "${PROMPT_COMMAND[@]}" __qs_lc_arm)
        else
            __qs_lc_pc=${PROMPT_COMMAND%"${PROMPT_COMMAND##*[![:space:];]}"}
            PROMPT_COMMAND="__qs_lc_post${__qs_lc_pc:+;$__qs_lc_pc};__qs_lc_arm"
            unset __qs_lc_pc
        fi
        trap '__qs_lc_debug' DEBUG
    fi
elif [[ -n ${ZSH_VERSION-} ]]; then
    autoload -Uz add-zsh-hook
    __qs_lc_preexec() { __qs_lc_cmd=$1; __qs_lc_t0=${SECONDS%.*}; }
    __qs_lc_precmd() {
        local rc=$?
        [[ -n $__qs_lc_cmd ]] || return 0
        local c=$__qs_lc_cmd
        __qs_lc_cmd=""
        __qs_lc_notify "$c" "$rc" "$(( ${SECONDS%.*} - __qs_lc_t0 ))"
        return $rc
    }
    add-zsh-hook preexec __qs_lc_preexec
    add-zsh-hook precmd __qs_lc_precmd
fi
