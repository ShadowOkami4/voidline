#!/usr/bin/env bash
# Sourced by installer/desktop.sh: the installer's screens, in plain bash and
# ANSI codes, so a fresh Arch needs nothing else. Arrow keys (or j/k), space,
# enter. Without a terminal, or with VOIDLINE_PLAIN=1, the installer asks line
# by line instead and this file is not used.

tui_size() {
    TUI_COLS=$(tput cols 2>/dev/null || echo 80)
    TUI_ROWS=$(tput lines 2>/dev/null || echo 24)
    (( TUI_COLS >= 40 )) || TUI_COLS=40
    (( TUI_ROWS >= 16 )) || TUI_ROWS=16
    # On a tall screen the screens keep to a frame in the middle, so a list
    # and its footer do not drift apart.
    TUI_TOP=0
    if (( TUI_ROWS > 44 )); then TUI_TOP=$(( (TUI_ROWS - 44) / 2 )) TUI_ROWS=44; fi
    TUI_W=$(( TUI_COLS - 4 < 76 ? TUI_COLS - 4 : 76 ))
    TUI_ML=$(( (TUI_COLS - TUI_W) / 2 ))
    printf -v TUI_PAD '%*s' "$TUI_ML" ''
}

tui_start() {
    local rgb
    if [[ ${COLORTERM:-} == *truecolor* || ${COLORTERM:-} == *24bit* ]]; then
        rgb() { printf '\e[38;2;%s;%s;%sm' "$1" "$2" "$3"; }
        C_V=$(rgb 142 107 255) C_L=$(rgb 195 177 255) C_P=$(rgb 232 160 191) C_T=$(rgb 94 211 220)
        C_G=$(rgb 242 196 109) C_W=$(rgb 238 234 246) C_D=$(rgb 138 130 153) C_R=$(rgb 255 128 150)
        C_SEL=$'\e[48;2;44;34;70m' TUI_DEPTH=24
    elif [[ $TERM == linux ]]; then
        # The Linux console: eight colours.
        C_V=$'\e[35m' C_L=$'\e[1;35m' C_P=$'\e[1;35m' C_T=$'\e[36m' C_G=$'\e[33m' C_W=$'\e[1;37m' C_D=$'\e[37m' C_R=$'\e[1;31m'
        C_SEL=$'\e[45m' TUI_DEPTH=8
    else
        C_V=$'\e[38;5;141m' C_L=$'\e[38;5;183m' C_P=$'\e[38;5;218m' C_T=$'\e[38;5;116m'
        C_G=$'\e[38;5;222m' C_W=$'\e[38;5;255m' C_D=$'\e[38;5;246m' C_R=$'\e[38;5;210m'
        C_SEL=$'\e[48;5;54m' TUI_DEPTH=256
    fi
    C_B=$'\e[1m' C_N=$'\e[0m'
    # A big screen in the Linux console comes up in a tiny 8x16 font: a larger
    # one from kbd (always there) for as long as the installer runs.
    TUI_FONT=
    if [[ $TERM == linux ]] && (( $(tput cols 2>/dev/null || echo 80) >= 160 && $(tput lines 2>/dev/null || echo 24) >= 50 )) \
        && command -v setfont > /dev/null; then
        TUI_FONT=$(mktemp "${TMPDIR:-/tmp}/voidline-font.XXXXXX")
        setfont -O "$TUI_FONT" latarcyrheb-sun32 2>/dev/null || { rm -f "$TUI_FONT"; TUI_FONT=; }
    fi
    # Widths and the spinner count characters, not bytes.
    if locale -a 2>/dev/null | grep -qix 'c.utf-\?8'; then export LC_ALL=C.UTF-8; fi
    # The console font has the half blocks, lines and a few signs, not all of Unicode.
    if [[ -n $TUI_FONT ]]; then
        # latarcyrheb-sun32 has no ■, √ or ►.
        S_ON='[•]' S_OFF='[ ]' S_DONE='+' S_FAIL='x' S_WAIT='·' S_SKIP='-' S_PTR='»' S_RULE='─' S_SPIN=('|' '/' '-' '\\')
    elif [[ $TERM == linux ]]; then
        S_ON='[■]' S_OFF='[ ]' S_DONE='√' S_FAIL='x' S_WAIT='·' S_SKIP='-' S_PTR='►' S_RULE='─' S_SPIN=('|' '/' '-' '\\')
    else
        S_ON='[■]' S_OFF='[ ]' S_DONE='✓' S_FAIL='✗' S_WAIT='·' S_SKIP='–' S_PTR='❯' S_RULE='─' S_SPIN=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
    fi
    TUI_ON=yes
    tput smcup 2>/dev/null || :
    printf '\e[?25l'
    stty -echo 2>/dev/null || :
    trap 'tui_stop' EXIT
    trap 'tui_stop; exit 130' INT TERM
}

tui_stop() {
    [[ ${TUI_ON:-no} == yes ]] || return 0
    TUI_ON=no
    [[ -n ${TUI_KEEP:-} ]] && kill "$TUI_KEEP" 2>/dev/null || :
    stty echo 2>/dev/null || :
    printf '\e[?25h\e[0m'
    if [[ -n ${TUI_FONT:-} ]]; then setfont "$TUI_FONT" 2>/dev/null || :; rm -f "$TUI_FONT"; TUI_FONT=; fi
    tput rmcup 2>/dev/null || :
    # The Linux console has no second screen to go back from.
    [[ $TERM != linux ]] || printf '\e[H\e[2J'
}

# Plain text to the frame buffer, one screen line.
fb_line() { FB+="${TUI_PAD}$1"$'\e[K\n'; }
fb_blank() { FB+=$'\e[K\n'; }
fb_rule() { local r; printf -v r '%*s' "$TUI_W" ''; FB+="${TUI_PAD}${C_V}${r// /$S_RULE}${C_N}"$'\e[K\n'; }
fb_flush() {
    local above= i
    for (( i = 0; i < TUI_TOP; i++ )); do above+=$'\e[K\n'; done
    printf '\e[H%s%s\e[J' "$above" "$FB"; FB=
}
fb_at() { FB+=$'\e[J'$(printf '\e[%d;1H' $(( $1 + TUI_TOP ))); }

# Wraps ASCII text to the content width.
tui_wrap() { fold -s -w "$TUI_W" <<< "$1" | sed 's/ *$//'; }

tui_header() { # title subtitle [step]
    local step=${3:-} right=""
    [[ -n $step ]] && right="${C_D}${step}${C_N}"
    FB=
    fb_blank
    local left="${C_V}${C_B}::${C_N} ${C_W}${C_B}VOIDLINE${C_N}  ${C_D}${voidline_version:-} installer${C_N}"
    local plain=":: VOIDLINE  ${voidline_version:-} installer"
    local gap=$(( TUI_W - ${#plain} - ${#step} ))
    (( gap > 1 )) || gap=1
    fb_line "${left}$(printf '%*s' "$gap" '')${right}"
    fb_rule
    fb_blank
    fb_line "${C_L}${C_B}$1${C_N}"
    if [[ -n ${2:-} ]]; then
        while IFS= read -r l; do fb_line "${C_D}${l}${C_N}"; done < <(tui_wrap "$2")
    fi
    fb_blank
}

tui_footer() { # hint
    fb_at $(( TUI_ROWS - 1 ))
    fb_rule
    FB+="${TUI_PAD}${C_D}$1${C_N}"$'\e[K'
}

tui_key() {
    local k rest=
    IFS= read -rsn1 k || { KEY=quit; return; }
    if [[ $k == $'\e' ]]; then IFS= read -rsn2 -t 0.03 rest || :; k+=$rest; fi
    case $k in
        $'\e[A'|k|K) KEY=up ;;
        $'\e[B'|j|J) KEY=down ;;
        $'\e[C'|l|L) KEY=right ;;
        $'\e[D'|h|H) KEY=left ;;
        ' ') KEY=space ;;
        '') KEY=enter ;;
        $'\t') KEY=tab ;;
        q|Q) KEY=quit ;;
        a|A) KEY=all ;;
        $'\e'|b|B) KEY=back ;;
        *) KEY=other ;;
    esac
}

tui_quit() { tui_stop; printf 'Cancelled before any changes.\n'; exit 1; }

# A logo file (installer/logo*.txt): a character a pixel, two pixel rows to a
# line, drawn with half blocks in the top pixel's colour on the bottom one's.
# Sets LOGO (the lines, with their colours) and LOGO_W (columns).
tui_logo() { # file
    local l k rgb c256 c8 px=() r i t b code last out
    local -A fg=() bg=()
    while IFS= read -r l; do
        case $l in
            '#'*) ;;
            '= '*)
                read -r _ k rgb c256 c8 <<< "$l"
                case $TUI_DEPTH in
                    24) fg[$k]="38;2;$rgb" bg[$k]="48;2;$rgb" ;;
                    256) fg[$k]="38;5;$c256" bg[$k]="48;5;$c256" ;;
                    *) fg[$k]="3$c8" bg[$k]="4$c8" ;;
                esac ;;
            *) px+=("$l") ;;
        esac
    done < "$1"
    LOGO=() LOGO_W=0
    for l in "${px[@]}"; do (( ${#l} <= LOGO_W )) || LOGO_W=${#l}; done
    for (( r = 0; r < ${#px[@]}; r += 2 )); do
        out= last=
        for (( i = 0; i < LOGO_W; i++ )); do
            t=${px[r]:i:1} b=${px[r+1]:i:1}
            t=${t:- } b=${b:- }
            if [[ $t == ' ' && $b == ' ' ]]; then code=0 l=' '
            elif [[ $b == ' ' ]]; then code="0;${fg[$t]}" l='▀'
            elif [[ $t == ' ' ]]; then code="0;${fg[$b]}" l='▄'
            elif [[ ${fg[$t]} == "${fg[$b]}" ]]; then code="0;${fg[$t]}" l='█'
            else code="0;${fg[$t]};${bg[$b]}" l='▀'
            fi
            [[ $code == "$last" ]] || out+=$'\e['"${code}m"
            last=$code out+=$l
        done
        LOGO+=("$out"$'\e[0m')
    done
}

# A page with a title and a line, for a wait without a key to press.
tui_wait() { # title text
    tui_size
    tui_header "$1" "$2"
    fb_line "${C_D}${S_SPIN[0]} one moment${C_N}"
    fb_flush
}

# The first screen: the logo, what was found, Enter to begin.
tui_welcome() { # fact lines...
    local l i facts=("$@") wide big small bw sw
    tui_logo "$here/installer/logo.txt"; big=("${LOGO[@]}") bw=$LOGO_W
    tui_logo "$here/installer/logo-small.txt"; small=("${LOGO[@]}") sw=$LOGO_W
    while :; do
        tui_size
        FB=
        local text=(
            ""
            "${C_W}${C_B}V O I D L I N E${C_N}"
            "${C_D}Starlight ${voidline_version:-}${C_N}"
            ""
            "${C_W}A complete desktop for${C_N}"
            "${C_W}Hyprland and Niri.${C_N}"
            ""
        )
        for l in "${facts[@]}"; do text+=("${C_D}$l${C_N}"); done
        text+=("" "${C_G}enter${C_N} ${C_D}begin${C_N}   ${C_G}q${C_N} ${C_D}quit${C_N}")
        # The text beside the big logo, or beside the small one; on a screen too
        # narrow for that the small one above the text, or no logo at all.
        local tw=0 plain
        for l in "${text[@]}"; do
            plain=$(sed 's/\x1b\[[0-9;]*m//g' <<< "$l")
            (( ${#plain} <= tw )) || tw=${#plain}
        done
        local pad n art=() aw=0
        if (( TUI_COLS >= bw + 6 + tw + 8 && TUI_ROWS >= ${#big[@]} + 4 )); then
            wide=yes art=("${big[@]}") aw=$bw
        elif (( TUI_COLS >= sw + 6 + tw + 4 && TUI_ROWS >= ${#small[@]} + 2 )); then
            wide=yes art=("${small[@]}") aw=$sw
        else
            wide=no
            (( TUI_COLS < sw || TUI_ROWS < ${#small[@]} + ${#text[@]} )) || art=("${small[@]}") aw=$sw
        fi
        if [[ $wide == yes ]]; then
            pad=$(( (TUI_COLS - aw - 6 - tw) / 2 ))
            n=$(( ${#art[@]} > ${#text[@]} ? ${#art[@]} : ${#text[@]} ))
        else
            pad=$(( (TUI_COLS - aw) / 2 ))
            n=$(( ${#art[@]} + ${#text[@]} ))
        fi
        local top=$(( (TUI_ROWS - n) / 2 )) left blank
        (( top > 0 )) || top=0
        printf -v left '%*s' "$pad" ''
        printf -v blank '%*s' "$aw" ''
        for (( i = 0; i < top; i++ )); do fb_blank; done
        if [[ $wide == yes ]]; then
            # The text starts a little below the logo's top, so it sits in the middle.
            local off=$(( (${#art[@]} - ${#text[@]}) / 2 ))
            for (( i = 0; i < off; i++ )); do text=("" "${text[@]}"); done
            for (( i = 0; i < n; i++ )); do
                FB+="${left}${art[i]:-$blank}      ${text[i]:-}"$'\e[K\n'
            done
        else
            local tleft
            printf -v tleft '%*s' "$(( (TUI_COLS - tw) / 2 ))" ''
            for l in "${art[@]}"; do FB+="${left}${l}"$'\e[K\n'; done
            for l in "${text[@]}"; do FB+="${tleft}${l}"$'\e[K\n'; done
        fi
        fb_flush
        tui_key
        case $KEY in enter) return 0 ;; quit|back) tui_quit ;; esac
    done
}

# One choice from a list. Options are "value|label|description".
tui_choose() { # result_var title subtitle step options...
    local -n out=$1
    local title=$2 sub=$3 step=$4; shift 4
    local opts=("$@") cur=0 i v label desc
    for (( i = 0; i < ${#opts[@]}; i++ )); do [[ ${opts[i]%%|*} == "${out:-}" ]] && cur=$i; done
    while :; do
        tui_size
        tui_header "$title" "$sub" "$step"
        for (( i = 0; i < ${#opts[@]}; i++ )); do
            IFS='|' read -r v label desc <<< "${opts[i]}"
            if (( i == cur )); then
                fb_line "${C_SEL}${C_L} ${S_PTR} ${C_W}${C_B}$(printf '%-*s' $(( TUI_W - 4 )) "$label")${C_N}"
            else
                fb_line "${C_D}   ${C_W}${label}${C_N}"
            fi
            fb_line "     ${C_D}${desc}${C_N}"
            fb_blank
        done
        tui_footer "up/down choose   enter next   q quit"
        fb_flush
        tui_key
        case $KEY in
            up) (( cur > 0 )) && (( cur-- )) || : ;;
            down) (( cur < ${#opts[@]} - 1 )) && (( cur++ )) || : ;;
            enter|right) out=${opts[cur]%%|*}; return 0 ;;
            back|left) return 1 ;;
            quit) tui_quit ;;
        esac
    done
}

# The list of options, in groups. Uses the catalog arrays of desktop.sh:
# cat_id cat_group cat_label cat_desc cat_on, and cat_show (1 = listed).
tui_checklist() { # title subtitle step
    local rows=() i g="" cur=0 top=0 r
    for (( i = 0; i < ${#cat_id[@]}; i++ )); do
        (( cat_show[i] )) || continue
        if [[ ${cat_group[i]} != "$g" ]]; then g=${cat_group[i]}; rows+=("g:$g"); fi
        rows+=("i:$i")
    done
    while [[ ${rows[cur]} != i:* ]]; do cur=$(( cur + 1 )); done
    while :; do
        tui_size
        tui_header "$1" "$2" "$3"
        local used; used=$(grep -c '' <<< "$FB")
        # Under the header (used counts one line more than it has): the group of
        # the first row shown, the rows, "more", two lines of description, footer.
        local view=$(( TUI_ROWS - used - 5 )); (( view >= 4 )) || view=4
        (( cur < top )) && top=$cur
        (( cur >= top + view )) && top=$(( cur - view + 1 ))
        local head
        if [[ ${rows[top]} == g:* ]]; then head=${rows[top]#g:}; else head=${cat_group[${rows[top]#i:}]}; fi
        fb_line "${C_V}${C_B}${head}${C_N}"
        local first=$top
        [[ ${rows[top]} == g:* ]] && first=$(( top + 1 ))
        for (( r = first; r < top + view && r < ${#rows[@]}; r++ )); do
            local row=${rows[r]}
            if [[ $row == g:* ]]; then
                fb_line "${C_V}${C_B}${row#g:}${C_N}"
                continue
            fi
            i=${row#i:}
            local box="${C_D}${S_OFF}${C_N}"
            (( cat_on[i] )) && box="${C_T}${S_ON}${C_N}"
            if (( r == cur )); then
                fb_line "${C_SEL}  ${box}${C_SEL} ${C_W}${C_B}$(printf '%-*s' $(( TUI_W - 7 )) "${cat_label[i]}")${C_N}"
            else
                fb_line "  ${box} ${C_W}${cat_label[i]}${C_N}"
            fi
        done
        for (( ; r < top + view; r++ )); do fb_blank; done
        local more=""
        (( top + view < ${#rows[@]} )) && more="more below"
        (( top > 0 )) && more="${more:+$more, }more above"
        fb_line "${C_D}${more}${C_N}"
        i=${rows[cur]#i:}
        local d n=0
        while IFS= read -r d; do (( n++ < 2 )) && fb_line "${C_L}${d}${C_N}"; done < <(tui_wrap "${cat_desc[i]}")
        (( n >= 2 )) || fb_blank
        tui_footer "up/down move   space choose   a whole group   enter next   q quit"
        fb_flush
        tui_key
        case $KEY in
            up) r=$cur; while (( r > 0 )); do (( r-- )); [[ ${rows[r]} == i:* ]] && { cur=$r; break; }; done ;;
            down) r=$cur; while (( r < ${#rows[@]} - 1 )); do (( r++ )); [[ ${rows[r]} == i:* ]] && { cur=$r; break; }; done ;;
            space) i=${rows[cur]#i:}; cat_on[i]=$(( 1 - cat_on[i] )); catalog_rules "$i" ;;
            all)
                i=${rows[cur]#i:}; g=${cat_group[i]}
                local any=0 j
                for (( j = 0; j < ${#cat_id[@]}; j++ )); do [[ ${cat_group[j]} == "$g" ]] && (( cat_show[j] && !cat_on[j] )) && any=1; done
                for (( j = 0; j < ${#cat_id[@]}; j++ )); do [[ ${cat_group[j]} == "$g" ]] && (( cat_show[j] )) && { cat_on[j]=$any; catalog_rules "$j"; }; done ;;
            enter|right) return 0 ;;
            back|left) return 1 ;;
            quit) tui_quit ;;
        esac
    done
}

# The plan, and Install / Back / Quit. Lines are "kind|text": h heading, t text, d dim.
tui_review() { # step lines...
    local step=$1; shift
    local lines=() l kind text top=0 btn=0
    for l in "$@"; do
        kind=${l%%|*}; text=${l#*|}
        if [[ $kind == h ]]; then lines+=("h|$text")
        else while IFS= read -r w; do lines+=("$kind|$w"); done < <(fold -s -w $(( TUI_W - 2 )) <<< "$text"); fi
    done
    while :; do
        tui_size
        tui_header "Ready to install" "Nothing has changed yet. Check the plan, then install." "$step"
        local used; used=$(grep -c '' <<< "$FB")
        local view=$(( TUI_ROWS - used - 5 )); (( view >= 3 )) || view=3
        (( top > ${#lines[@]} - view )) && top=$(( ${#lines[@]} - view ))
        (( top < 0 )) && top=0
        local r
        for (( r = top; r < top + view; r++ )); do
            l=${lines[r]:-}
            [[ -n $l ]] || { fb_blank; continue; }
            kind=${l%%|*}; text=${l#*|}
            case $kind in
                h) fb_line "${C_V}${C_B}${text}${C_N}" ;;
                d) fb_line "  ${C_D}${text}${C_N}" ;;
                w) fb_line "  ${C_G}${text}${C_N}" ;;
                *) fb_line "  ${C_W}${text}${C_N}" ;;
            esac
        done
        local b0=" Install " b1=" Back " b2=" Quit "
        local bs=("$b0" "$b1" "$b2") out="" k
        for k in 0 1 2; do
            if (( k == btn )); then out+="${C_SEL}${C_W}${C_B}[${bs[k]}]${C_N}  "
            else out+="${C_D}[${bs[k]}]${C_N}  "; fi
        done
        fb_line "$out"
        local hint="left/right choose   enter confirm"
        (( ${#lines[@]} > view )) && hint="up/down scroll   $hint"
        tui_footer "$hint"
        fb_flush
        tui_key
        case $KEY in
            up) (( top > 0 )) && (( top-- )) || : ;;
            down) (( top + view < ${#lines[@]} )) && (( top++ )) || : ;;
            left) (( btn > 0 )) && (( btn-- )) || : ;;
            right|tab) btn=$(( (btn + 1) % 3 )) ;;
            enter) case $btn in 0) return 0 ;; 1) return 1 ;; 2) tui_quit ;; esac ;;
            back) return 1 ;;
            quit) tui_quit ;;
        esac
    done
}

# Asks for the password in plain view, then keeps sudo's ticket fresh so the
# steps below never stop to ask while the screen is drawn.
tui_password() {
    tui_size
    tui_header "Your password" "Packages, services and the login screen are installed for the whole computer. sudo asks for your password once; the installer keeps it for this run only." "${1:-}"
    fb_flush
    printf '\e[?25h'
    stty echo 2>/dev/null || :
    printf '%s' "$TUI_PAD"
    local ok=0
    sudo -v -p "Password for $USER: " && ok=1
    stty -echo 2>/dev/null || :
    printf '\e[?25l'
    (( ok )) || return 1
    ( while sleep 45; do sudo -n -v 2>/dev/null || exit; done ) &
    TUI_KEEP=$!
}

# The install steps. tui_steps sets the labels; tui_run runs one step with its
# output in the log and a spinner on screen.
tui_steps() { TUI_STEP_LABEL=("$@"); TUI_STEP_STATE=(); local i; for i in "$@"; do TUI_STEP_STATE+=(wait); done; TUI_STEP_NOTE=(); }

tui_draw_steps() { # running_index spin_frame
    local run=$1 frame=$2 i mark label
    tui_size
    tui_header "Installing" "This takes a few minutes. The log keeps every line: $LOG" "${TUI_STEP_COUNT:-}"
    for (( i = 0; i < ${#TUI_STEP_LABEL[@]}; i++ )); do
        label=${TUI_STEP_LABEL[i]}
        case ${TUI_STEP_STATE[i]} in
            done) fb_line "  ${C_T}${S_DONE}${C_N}  ${C_W}${label}${C_N}" ;;
            fail) fb_line "  ${C_R}${S_FAIL}${C_N}  ${C_R}${label}${C_N}" ;;
            warn) fb_line "  ${C_G}!${C_N}  ${C_W}${label}${C_N}" ;;
            skip) fb_line "  ${C_D}${S_SKIP}  ${label}${C_N}" ;;
            run) fb_line "  ${C_L}${S_SPIN[frame]}${C_N}  ${C_L}${C_B}${label}${C_N}" ;;
            *) fb_line "  ${C_D}${S_WAIT}  ${label}${C_N}" ;;
        esac
        if [[ ${TUI_STEP_STATE[i]} == run || ${TUI_STEP_STATE[i]} == fail ]]; then
            local last
            last=$(tail -c 2000 "$LOG" 2>/dev/null | tr '\r' '\n' | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g' | grep -v '^[[:space:]]*$' | tail -n1 | cut -c1-$(( TUI_W - 6 )))
            fb_line "     ${C_D}${last}${C_N}"
        elif [[ -n ${TUI_STEP_NOTE[i]:-} ]]; then
            fb_line "     ${C_D}${TUI_STEP_NOTE[i]}${C_N}"
        fi
    done
}

tui_run() { # index command...
    local i=$1; shift
    TUI_STEP_STATE[i]=run
    { printf '\n== %s ==\n' "${TUI_STEP_LABEL[i]}"; } >> "$LOG"
    local from; from=$(wc -l < "$LOG")
    ( "$@" ) < /dev/null >> "$LOG" 2>&1 &
    local pid=$! frame=0 n=${#S_SPIN[@]}
    while kill -0 "$pid" 2>/dev/null; do
        tui_draw_steps "$i" $(( frame++ % n ))
        fb_flush
        sleep 0.12
    done
    if wait "$pid"; then
        TUI_STEP_STATE[i]=done
        if tail -n +$(( from + 1 )) "$LOG" | sed 's/\x1b\[[0-9;]*m//g' | grep -q '^!! '; then TUI_STEP_STATE[i]=warn; fi
        return 0
    fi
    TUI_STEP_STATE[i]=fail
    return 1
}

tui_skip() { TUI_STEP_STATE[$1]=skip; TUI_STEP_NOTE[$1]=${2:-}; }

# The last screen. Returns 0 for "reboot now".
tui_finish() { # ok(yes/no) lines...
    local ok=$1; shift
    local btn=0 l
    while :; do
        tui_draw_steps -1 0
        fb_blank
        if [[ $ok == yes ]]; then fb_line "${C_T}${C_B}Voidline is installed.${C_N}"
        else fb_line "${C_R}${C_B}A step failed.${C_N} ${C_W}Nothing after it ran. The log has the details:${C_N}"; fi
        for l in "$@"; do while IFS= read -r w; do fb_line "${C_W}${w}${C_N}"; done < <(tui_wrap "$l"); done
        fb_blank
        if [[ $ok == yes ]]; then
            local a=" Reboot now " b=" Back to the console "
            if (( btn == 0 )); then fb_line "${C_SEL}${C_W}${C_B}[${a}]${C_N}  ${C_D}[${b}]${C_N}"
            else fb_line "${C_D}[${a}]${C_N}  ${C_SEL}${C_W}${C_B}[${b}]${C_N}"; fi
            tui_footer "left/right choose   enter confirm"
        else
            fb_line "${C_SEL}${C_W}${C_B}[ Close ]${C_N}"
            tui_footer "enter close"
        fi
        fb_flush
        tui_key
        case $KEY in
            left|right|tab) btn=$(( 1 - btn )) ;;
            enter) [[ $ok == yes && $btn == 0 ]] && return 0; return 1 ;;
            quit|back) return 1 ;;
        esac
    done
}
