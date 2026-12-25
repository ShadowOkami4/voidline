# Voidline prompt for Oh My Zsh.
#
#   ( ~/Projekte/voidline ·  main ● · 󱎫 4 s )  ❯
#
# Only the line you type in has the chip: once a command runs, its line
# shrinks to `❯ command`, and a blank line sets the next prompt apart. Enter
# on an empty line leaves just a `❯` behind.
#
# One line, one quiet rounded chip like the groups in the shell's bar. The
# chip takes the bar's container colour, which the shell notes in the Ghostty
# theme it writes (Settings > Apps & startup); the text uses the terminal
# colours, so the prompt follows the Voidline palette and dark/light mode.
# Glyphs come from the Nerd Font symbols Ghostty ships with.
#
# What it shows: the folder; the git branch (● changes, ⇡/⇣ ahead/behind);
# the Python venv; user@host over SSH or as root; how long a slow command took;
# the exit code of a failed one.
#
# Options (set in ~/.zshrc before Oh My Zsh loads):
#   VOIDLINE_PROMPT_SLOW=2        show the duration from this many seconds

setopt prompt_subst
autoload -Uz add-zsh-hook
zmodload zsh/datetime 2>/dev/null

: ${VOIDLINE_PROMPT_SLOW:=2}

typeset -g _vl_chip=0 _vl_start=0 _vl_ran=0 _vl_first=1
typeset -g _vl_l=$'\ue0b6' _vl_r=$'\ue0b4'

# The shell's own colours from the Ghostty theme it writes: the chip is the
# bar's container, the text its accent roles (also a custom accent). Read
# without a new process; terminal colours where the file is missing.
typeset -gA _vl_c
_vl_colours() {
  setopt localoptions extendedglob
  _vl_c=(chip 0 primary 4 secondary 5 tertiary 5 error 1 outline 8)
  local f=${XDG_CONFIG_HOME:-$HOME/.config}/ghostty/themes/voidline
  [[ -r $f ]] || return
  local line name
  for line in "${(@f)$(<$f)}"; do
    [[ $line == "# Voidline "[a-z]##": #"[0-9a-fA-F](#c6) ]] || continue
    name=${${line#\# Voidline }%%:*}
    _vl_c[$name]=${line##*: }
  done
  _vl_chip=$_vl_c[chip]
}

_vl_dir() {
  local p=${(%):-%~} lead="" rest
  [[ $p == /* ]] && lead="/"
  rest=${p#/}
  local -a parts=("${(@s:/:)rest}")
  # Long paths keep their first and last two folders, and if that is still
  # long, only the last two: the chip has to stay well inside the line, or
  # zsh miscounts the rows when it redraws the prompt.
  (( ${#parts} > 4 )) && p="${lead}${parts[1]}/…/${parts[-2]}/${parts[-1]}"
  (( ${#p} > 32 && ${#parts} > 2 )) && p="…/${parts[-2]}/${parts[-1]}"
  (( ${#p} > 40 )) && p="…${p[-39,-1]}"
  print -n "${p//\%/%%}"
}

_vl_git() {
  (( $+commands[git] )) || return
  local branch
  branch=$(command git symbolic-ref --short -q HEAD 2>/dev/null) \
    || branch=$(command git rev-parse --short HEAD 2>/dev/null) || return
  (( ${#branch} > 24 )) && branch="${branch[1,23]}…"
  local out="%F{$_vl_c[tertiary]}"$'\ue725'" ${branch//\%/%%}"
  [[ -n $(command git status --porcelain=v1 --ignore-submodules=dirty 2>/dev/null | head -n 1) ]] && out+=" %F{3}●"
  local ahead behind
  ahead=$(command git rev-list --count @{u}..HEAD 2>/dev/null)
  behind=$(command git rev-list --count HEAD..@{u} 2>/dev/null)
  (( ahead > 0 )) && out+=" %F{$_vl_c[tertiary]}⇡$ahead"
  (( behind > 0 )) && out+=" %F{$_vl_c[tertiary]}⇣$behind"
  print -n "$out"
}

_vl_preexec() { _vl_start=$EPOCHSECONDS; _vl_ran=1 }

_vl_precmd() {
  local code=$? took=""
  if (( _vl_start > 0 )); then
    local s=$(( EPOCHSECONDS - _vl_start ))
    if (( s >= VOIDLINE_PROMPT_SLOW )); then
      (( s >= 60 )) && took="$(( s / 60 )) min $(( s % 60 )) s" || took="$s s"
    fi
  fi
  _vl_start=0
  _vl_colours

  local -a seg
  seg+=("%F{$_vl_c[primary]}"$'\uf07b'" $(_vl_dir)")
  local g=$(_vl_git); [[ -n $g ]] && seg+=("$g")
  [[ -n $VIRTUAL_ENV ]] && seg+=("%F{$_vl_c[secondary]}"$'\ue73c'" ${VIRTUAL_ENV:t}")
  [[ -n $SSH_CONNECTION || $EUID == 0 ]] && seg+=("%F{$_vl_c[error]}%n@%m")
  [[ -n $took ]] && seg+=("%F{3}󱎫 $took")
  (( code != 0 && code != 130 )) && seg+=("%F{$_vl_c[error]}✘ $code")

  local sep=" %F{$_vl_c[outline]}· "
  local body=${(pj:$sep:)seg}
  local arrow="%F{$_vl_c[primary]}❯%f"
  (( code != 0 && code != 130 )) && arrow="%F{$_vl_c[error]}❯%f"
  # A blank line after a command's output, not after an empty Enter.
  (( _vl_ran && ! _vl_first )) && print
  _vl_ran=0 _vl_first=0
  typeset -g _vl_arrow=$arrow
  PROMPT="%F{$_vl_chip}${_vl_l}%K{$_vl_chip} ${body} %k%F{$_vl_chip}${_vl_r}%f ${arrow} "
  RPROMPT=""
}

# Transient prompt: when Enter is pressed, the finished line keeps only its
# arrow. Hooked with add-zle-hook-widget, so other plugins' hooks stay.
_vl_line_finish() {
  PROMPT="${_vl_arrow} "
  zle .reset-prompt 2>/dev/null
}
autoload -Uz add-zle-hook-widget
add-zle-hook-widget line-finish _vl_line_finish
# Ctrl+C on the line: same, then a fresh prompt.
TRAPINT() {
  if [[ -o zle ]] && zle; then
    PROMPT="${_vl_arrow} "
    zle .reset-prompt 2>/dev/null
  fi
  return $(( 128 + $1 ))
}

add-zsh-hook preexec _vl_preexec
add-zsh-hook precmd _vl_precmd

PROMPT2="%F{8}…%f "
SPROMPT="Correct %F{1}%R%f to %F{2}%r%f? [y/n/e/a] "
