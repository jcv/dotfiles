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
    *) [[ ${TERM_PROGRAM:-} == ghostty || ${TERM:-} == xterm-ghostty ]] \
         && REPLY=--icons=auto || REPLY=--icons=never ;;
  esac
}
# eza 0.18 has --hyperlink as a plain switch and rejects =auto; later releases need =auto, since a
# bare --hyperlink there takes a following path as its value. Probed once, on first use.
_eza_ls_hyperlink() {
  (( ${+_eza_ls_hl} )) && return
  typeset -g _eza_ls_hl=--hyperlink=auto
  command eza --hyperlink=auto -d / >/dev/null 2>&1 || _eza_ls_hl=--hyperlink
}
# For your own eza aliases: alias ll='eza -l "$(eza_ls_icons_flag)"'
eza_ls_icons_flag() { local REPLY; _eza_ls_icons; print -r -- $REPLY }

ls() {
  # With stdin off a terminal, eza reads its file list from stdin.
  [[ -t 0 && -t 1 ]] || { command ls "$@"; return }
  local -aU opts
  local -a files
  local arg c sort="" rev=0 end=0 REPLY
  _eza_ls_icons
  _eza_ls_hyperlink
  for arg in "$@"; do
    if (( end )) || [[ $arg != -?* ]]; then files+=("$arg"); continue; fi
    case $arg in
      --)  end=1; continue ;;
      # A long option means the whole command is eza syntax.
      --*) command eza $REPLY $_eza_ls_hl "$@"; return ;;
    esac
    for c in ${(s::)arg#-}; do
      case $c in
        l|a|d|1|R|i|n) opts+=("-$c") ;;
        A) opts+=(-a) ;;
        t) sort=modified ;;
        S) sort=size ;;
        r) rev=1 ;;
        F) opts+=(--classify=auto) ;;
        h|G) ;;
        *) command ls "$@"; return ;;
      esac
    done
  done
  # eza sorts time and size ascending, ls descending.
  [[ -n $sort ]] && { opts+=(--sort=$sort); (( rev = !rev )) }
  (( rev )) && opts+=(--reverse)
  # =auto/=never is required: eza 0.23.5 takes a following path as the value of a bare --icons.
  command eza $REPLY $_eza_ls_hl "${opts[@]}" -- "${files[@]}"
}
