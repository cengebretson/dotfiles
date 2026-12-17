#!/usr/bin/env bash
# Claude Code statusline styled after the tmux-orbit header.
#
# Left: vim mode, worktree, branch, changes, PR. Right: model, effort, context.
# Quiet values stay hidden, and narrow panes drop the least useful items first.
# Run with --demo [width] to preview sample states without a session.
#
# Colors and segments are assigned by name through printf -v:
# shellcheck disable=SC2154

# Byte-counting locales would break the width math on the icon glyphs.
export LC_ALL=en_US.UTF-8

# Effort is shown only when it differs from this level.
USUAL_EFFORT="${STATUSLINE_USUAL_EFFORT:-medium}"
# Context is shown from this percentage up.
CONTEXT_FROM="${STATUSLINE_CONTEXT_FROM:-50}"

# Print sample states by feeding made-up input back through this script.
demo() {
    local width="${1:-${COLUMNS:-$(tput cols 2>/dev/null || echo 120)}}" label input
    while IFS='|' read -r label input; do
        printf '\n%s\n' "$label"
        printf '%s' "$input" | COLUMNS="$width" bash "$0"
    done <<'EOF'
Quiet, insert|{"model":{"id":"claude-opus-5-5"},"vim":{"mode":"INSERT"},"effort":{"level":"medium"},"context_window":{"used_percentage":24}}
Normal, with PR|{"model":{"id":"claude-opus-5-5"},"vim":{"mode":"NORMAL"},"effort":{"level":"high"},"context_window":{"used_percentage":55},"pr":{"number":101,"review_state":"approved"}}
Visual, worktree|{"model":{"id":"claude-sonnet-5-5"},"vim":{"mode":"VISUAL"},"effort":{"level":"xhigh"},"context_window":{"used_percentage":78},"workspace":{"git_worktree":"feature"},"pr":{"number":102,"review_state":"changes_requested"}}
Visual line, nearly full|{"model":{"id":"claude-opus-5-5"},"vim":{"mode":"VISUAL LINE"},"effort":{"level":"max"},"fast_mode":true,"context_window":{"used_percentage":93},"workspace":{"git_worktree":"feature"},"pr":{"number":103,"review_state":"pending"}}
EOF
}

if [[ "$1" == "--demo" ]]; then
    demo "$2"
    exit 0
fi

# One jq pass; each value lands on its own line.
{
    read -r model
    read -r vimmode
    read -r ctx_pct
    read -r effort
    read -r fast_mode
    read -r worktree
    read -r pr_number
    read -r pr_state
    read -r session_id
} < <(jq -r '
    (.model | if type == "object" then .id else . end) // "",
    .vim.mode // "",
    (.context_window.used_percentage // 0 | floor),
    .effort.level // "",
    .fast_mode // "",
    .workspace.git_worktree // "",
    .pr.number // "",
    .pr.review_state // "",
    .session_id // ""' 2>/dev/null)

# "claude-opus-5-5[1m]" -> "opus 5.5"; anything else keeps its own name.
model="${model#claude-}"
model="${model%%\[*}"
if [[ "$model" =~ ^([a-z]+)-([0-9]+)-([0-9]{1,2})(-[0-9]+)?$ ]]; then
    model="${BASH_REMATCH[1]} ${BASH_REMATCH[2]}.${BASH_REMATCH[3]}"
elif [[ "$model" =~ ^([a-z]+)-([0-9]{1,2})(-[0-9]+)?$ ]]; then
    model="${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
fi

# Read the branch and change count with git, and save them for the next draw.
refresh_git() {
    local out first newlines
    branch=""
    changes=0
    out=$(git --no-optional-locks status --porcelain=v1 --branch 2>/dev/null)
    if [[ -n "$out" ]]; then
        first="${out%%$'\n'*}"
        branch="${first#\#\# }"
        branch="${branch#No commits yet on }"
        branch="${branch%%...*}"
        branch="${branch%% *}"
        newlines="${out//[!$'\n']/}"
        changes=${#newlines}
        if [[ "$branch" == "HEAD" ]]; then
            branch="@$(git rev-parse --short HEAD 2>/dev/null)"
        fi
    fi
    # Rename into place, so a draw that is cancelled never leaves half a file.
    printf '%s\n%s\n' "$branch" "$changes" >"$cache.git.$$" && mv -f "$cache.git.$$" "$cache.git"
}

# git status is nearly all of this script's run time. A vim mode switch should
# feel instant and changes no files, so it draws the saved values and refreshes
# them in the background. Every other update waits for git and stays exact.
cache_dir="${TMPDIR:-/tmp}/claude-orbit-$UID"
[[ -d "$cache_dir" ]] || mkdir -m 700 "$cache_dir" 2>/dev/null
cache="$cache_dir/${session_id:-none}${PWD//\//_}"
last_mode=""
[[ -r "$cache.mode" ]] && read -r last_mode <"$cache.mode"
if [[ -n "$session_id" && "$vimmode" != "$last_mode" && -r "$cache.git" ]]; then
    { read -r branch; read -r changes; } <"$cache.git"
    refresh_git_in_background=1
else
    refresh_git
fi
{ printf '%s\n' "$vimmode" >"$cache.mode"; } 2>/dev/null

# Catppuccin Mocha, plus the tints and rule colors the tmux header uses.
fg() { printf -v "$1" '\033[38;2;%d;%d;%dm' "0x${2:0:2}" "0x${2:2:2}" "0x${2:4:2}"; }
bg() { printf -v "$1" '\033[48;2;%d;%d;%dm' "0x${2:0:2}" "0x${2:2:2}" "0x${2:4:2}"; }
fg label f5e0dc
fg muted 9399b2
fg green a6e3a1
fg blue 89b4fa
fg peach fab387
fg yellow f9e2af
fg red f38ba8
fg mauve cba6f7
reset=$'\033[0m'

# Orbit Symbols where the font is installed, Nerd Font icons where it is not.
# The check sees the machine Claude runs on, not the terminal's: over SSH, set
# STATUSLINE_ICONS to orbit or nerd.
icons="${STATUSLINE_ICONS:-}"
if [[ -z "$icons" ]]; then
    icons=nerd
    for dir in "$HOME/Library/Fonts" "${XDG_DATA_HOME:-$HOME/.local/share}/fonts"; do
        [[ -e "$dir/OrbitSymbols3-Regular.ttf" ]] && icons=orbit
    done
fi

# Glyphs as UTF-8 bytes, so editors and macOS bash 3.2 cannot mangle them.
# The first set comes from Orbit Symbols 3.007. The pictograms are wider than one cell, so
# each needs a blank after it. Meter cells are one cell wide and can repeat.
if [[ "$icons" == "orbit" ]]; then
    i_branch=$'\xf3\xb5\x87\xa9'
    i_divider=$'\xf3\xb5\x87\xae'
    i_pr=$'\xf3\xb5\x87\xaa'
    i_pass=$'\xf3\xb5\x87\xab'
    i_fail=$'\xf3\xb5\x87\xac'
    i_insert=$'\xf3\xb5\x87\xb0'
    i_normal=$'\xf3\xb5\x87\xaf'
    i_visual=$'\xf3\xb5\x87\xb1'
    i_visual_line=$'\xf3\xb5\x87\xb2'
    i_worktree=$'\xf3\xb5\x87\xb3'
    i_model=$'\xf3\xb5\x87\xb4'
    i_effort1=$'\xf3\xb5\x87\xb6'
    i_effort2=$'\xf3\xb5\x87\xb7'
    i_effort3=$'\xf3\xb5\x87\xb8'
    i_effort4=$'\xf3\xb5\x87\xb9'
    i_effort5=$'\xf3\xb5\x87\xba'
    i_full=$'\xf3\xb5\x87\xbb'
    i_empty=$'\xf3\xb5\x87\xbc'
else
    i_branch=$'\xf3\xb0\x98\xac'
    i_pr=$'\xef\x90\x87'
    i_insert=$'\xf3\xb0\x8f\xab'
    i_normal=$'\xf3\xb0\x86\xbe'
    i_visual=$'\xf3\xb0\x92\x85'
    i_visual_line=$'\xf3\xb0\x92\x86'
    i_worktree=$'\xf3\xb0\x90\x85'
    i_model=$'\xf3\xb1\x99\xba'
    i_divider="·"
    i_pass="✓"
    i_fail="✗"
    i_full="▪"
    i_empty="▫"
    i_effort1=$'\xf3\xb0\x9b\xa8'" ▪"
    i_effort2=$'\xf3\xb0\x9b\xa8'" ▪▪"
    i_effort3=$'\xf3\xb0\x9b\xa8'" ▪▪▪"
    i_effort4=$'\xf3\xb0\x9b\xa8'" ▪▪▪▪"
    i_effort5=$'\xf3\xb0\x9b\xa8'" ▪▪▪▪▪"
fi

# tmux picks different pill caps per terminal, so ask it which pair applies.
cap_left=$'\xee\x82\xb6'
cap_right=$'\xee\x82\xb4'
if [[ -n "$TMUX" && "$icons" == "orbit" ]]; then
    caps=$(tmux display-message -p '#{E:@orbit_tab_left}#{E:@orbit_tab_right}' 2>/dev/null)
    if [[ ${#caps} -eq 2 ]]; then
        cap_left="${caps:0:1}"
        cap_right="${caps:1:1}"
    fi
fi

minor=" ${muted}${i_divider}${reset} "
major=" ${peach}│${reset} "

# pill VAR TEXT_COLOR TINT_HEX TEXT
pill() {
    local edge tint
    fg edge "$3"
    bg tint "$3"
    printf -v "$1" '%s' "${edge}${cap_left}${2}${tint}${4} ${reset}${edge}${cap_right}${reset}"
}

mode_seg=""
case "$vimmode" in
    NORMAL)        pill mode_seg "$blue" 303e59 "$i_normal" ;;
    INSERT)        pill mode_seg "$green" 334c42 "$i_insert" ;;
    VISUAL)        pill mode_seg "$yellow" 564f45 "$i_visual" ;;
    "VISUAL LINE") pill mode_seg "$yellow" 564f45 "$i_visual_line" ;;
    ?*)            mode_seg="${muted}${vimmode}${reset}" ;;
esac

worktree_seg=""
[[ -n "$worktree" ]] && worktree_seg="${peach}${i_worktree} ${label}${worktree}${reset}"

changes_seg=""
(( changes > 0 )) && changes_seg=" ${peach}±${changes}${reset}"

pr_seg=""
if [[ -n "$pr_number" ]]; then
    pr_seg="${blue}${i_pr} ${label}#${pr_number}${reset}"
    case "$pr_state" in
        approved)          pr_seg+=" ${green}${i_pass}${reset}" ;;
        changes_requested) pr_seg+=" ${red}${i_fail}${reset}" ;;
        draft)             pr_seg+=" ${muted}draft${reset}" ;;
    esac
fi

model_seg=""
[[ -n "$model" ]] && model_seg="${mauve}${i_model} ${label}${model}${reset}"

effort_seg=""
if [[ -n "$effort" && "$effort" != "$USUAL_EFFORT" ]]; then
    case "$effort" in
        low)    effort_seg="${muted}${i_effort1}${reset}" ;;
        medium) effort_seg="${yellow}${i_effort2}${reset}" ;;
        high)   effort_seg="${peach}${i_effort3}${reset}" ;;
        xhigh)  effort_seg="${peach}${i_effort4}${reset}" ;;
        max)    effort_seg="${red}${i_effort5}${reset}" ;;
    esac
fi
[[ "$fast_mode" == "true" ]] && effort_seg+="${effort_seg:+ }${yellow}⚡${reset}"
# The bars run past their cell, so keep them clear of the divider that follows.
[[ -n "$effort_seg" ]] && effort_seg+=" "

context_seg=""
context_short=""
if [[ "$ctx_pct" =~ ^[0-9]+$ ]] && (( ctx_pct >= CONTEXT_FROM )); then
    if   (( ctx_pct >= 90 )); then ctx_color="$red"
    elif (( ctx_pct >= 75 )); then ctx_color="$peach"
    elif (( ctx_pct >= 50 )); then ctx_color="$yellow"
    else                           ctx_color="$muted"
    fi
    bar=""
    for ((i = 0; i < 10; i++)); do
        (( i < ctx_pct / 10 )) && bar+="$i_full" || bar+="$i_empty"
    done
    context_short="${ctx_color}${ctx_pct}%${reset}"
    context_seg="${ctx_color}${bar} ${ctx_pct}%${reset}"
fi

# join VAR SEPARATOR SEGMENT... ; empty segments are skipped.
join() {
    local target="$1" sep="$2" out="" part
    shift 2
    for part in "$@"; do
        [[ -n "$part" ]] && out+="${out:+$sep}$part"
    done
    printf -v "$target" '%s' "$out"
}

# Build both sides from the current segments and measure them without colors.
layout() {
    local branch_seg="" place state plain
    [[ -n "$branch" ]] && branch_seg="${green}${i_branch} ${label}${branch}${reset}${changes_seg}"
    join place "$minor" "$worktree_seg" "$branch_seg" "$pr_seg"
    join left "$major" "$mode_seg" "$place"
    join state "$minor" "$model_seg" "$effort_seg"
    join right "$major" "$state" "$context_seg"
    # Drop color codes piece by piece: one extglob replace took up to 190ms here.
    local rest="${left}${right}"
    plain=""
    while [[ "$rest" == *$'\033'* ]]; do
        plain+="${rest%%$'\033'*}"
        rest="${rest#*$'\033'}"
        rest="${rest#*m}"
    done
    plain+="$rest"
    used=${#plain}
    # The bolt is the only double-width character used here.
    [[ "$plain" == *⚡* ]] && used=$((used + 1))
}

# Claude Code pads the row, so stay four columns inside the terminal.
max=$(( ${COLUMNS:-120} - 4 ))
MIN_GAP=2
fits() { (( used + MIN_GAP <= max )); }

layout
if ! fits; then context_seg="$context_short"; layout; fi
if ! fits; then effort_seg=""; layout; fi
if ! fits; then model_seg=""; layout; fi
if ! fits; then pr_seg=""; layout; fi
if ! fits && [[ -n "$branch" ]]; then
    # Shorten the branch before losing the worktree name.
    keep=$(( ${#branch} - (used + MIN_GAP - max) - 1 ))
    (( keep < 12 )) && keep=12
    (( keep < ${#branch} )) && branch="${branch:0:keep}…"
    layout
fi
if ! fits; then worktree_seg=""; layout; fi

gap=$(( max - used ))
(( gap < 2 )) && gap=2
if [[ -n "$right" ]]; then
    printf '%s%*s%s\n' "$left" "$gap" "" "$right"
else
    printf '%s\n' "$left"
fi

if [[ -n "$refresh_git_in_background" ]]; then
    refresh_git </dev/null >/dev/null 2>&1 &
fi
