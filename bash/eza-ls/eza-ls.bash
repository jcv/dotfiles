# eza-ls for bash (3.2 or later, so macOS's /bin/bash works). The zsh version is
# zsh/eza-ls/eza-ls.plugin.zsh; both pass the same test.
#
# eza with ls flag semantics. eza gives several ls flags other meanings (-t, -s, -T, -L), so only
# flags that map cleanly are translated and anything else goes to the real ls.
unalias ls 2>/dev/null

# Icons are Nerd Font glyphs, which only some terminals can draw; elsewhere they print as empty
# boxes. Ghostty can (it bundles the glyphs), so icons are on there and off elsewhere.
# EZA_LS_ICONS=always or never overrides. "always" still passes =auto, so pipes stay plain.
_eza_ls_icons() {
  case ${EZA_LS_ICONS:-} in
    always) REPLY=--icons=auto ;;
    never)  REPLY=--icons=never ;;
    *) if [[ ${TERM_PROGRAM:-} == ghostty || ${TERM:-} == xterm-ghostty ]]; then
         REPLY=--icons=auto
       else
         REPLY=--icons=never
       fi ;;
  esac
}

# eza 0.18 has --hyperlink as a plain switch and rejects =auto; later releases need =auto, since a
# bare --hyperlink there takes a following path as its value. Probed once, on first use.
_eza_ls_hyperlink() {
  [[ -n ${_eza_ls_hl:-} ]] && return
  _eza_ls_hl=--hyperlink=auto
  command eza --hyperlink=auto -d / >/dev/null 2>&1 || _eza_ls_hl=--hyperlink
}

# For your own eza aliases: alias ll='eza -l "$(eza_ls_icons_flag)"'
eza_ls_icons_flag() { local REPLY; _eza_ls_icons; printf '%s\n' "$REPLY"; }

ls() {
  # With stdin off a terminal, eza reads its file list from stdin.
  [[ -t 0 && -t 1 ]] || { command ls "$@"; return; }
  local REPLY arg c i o sort="" rev=0 end=0
  local -a opts=() files=()
  _eza_ls_icons
  _eza_ls_hyperlink
  for arg in "$@"; do
    if (( end )) || [[ $arg != -?* ]]; then files+=("$arg"); continue; fi
    case $arg in
      --)  end=1; continue ;;
      # A long option means the whole command is eza syntax.
      --*) command eza "$REPLY" "$_eza_ls_hl" "$@"; return ;;
    esac
    for (( i = 1; i < ${#arg}; i++ )); do
      c=${arg:i:1}
      case $c in
        l|a|d|1|R|i|n) o=-$c ;;
        A) o=-a ;;
        t) sort=modified; continue ;;
        S) sort=size; continue ;;
        r) rev=1; continue ;;
        F) o=--classify=auto ;;
        h|G) continue ;;
        *) command ls "$@"; return ;;
      esac
      # Each flag once: eza reads a repeated -a as -aa, which adds . and ..
      [[ " ${opts[*]} " == *" $o "* ]] || opts+=("$o")
    done
  done
  # eza sorts time and size ascending, ls descending.
  if [[ -n $sort ]]; then
    opts+=("--sort=$sort")
    rev=$(( !rev ))
  fi
  (( rev )) && opts+=(--reverse)
  # The ${a[@]+...} form keeps an empty array from tripping `set -u` on bash 3.2.
  command eza "$REPLY" "$_eza_ls_hl" ${opts[@]+"${opts[@]}"} -- ${files[@]+"${files[@]}"}
}
