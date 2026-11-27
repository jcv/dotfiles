# eza with ls flag semantics. eza gives several ls flags other meanings (-t, -s, -T, -L), so only
# flags that map cleanly are translated and anything else goes to the real ls.
unalias ls 2>/dev/null
ls() {
  # With stdin off a terminal, eza reads its file list from stdin.
  [[ -t 0 && -t 1 ]] || { command ls "$@"; return }
  local -aU opts
  local -a files
  local arg c sort="" rev=0 end=0
  for arg in "$@"; do
    if (( end )) || [[ $arg != -?* ]]; then files+=("$arg"); continue; fi
    case $arg in
      --)  end=1; continue ;;
      # A long option means the whole command is eza syntax.
      --*) command eza --icons=auto --hyperlink=auto "$@"; return ;;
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
  # =auto is required: eza 0.23.5 takes a following path as the value of a bare --icons/--hyperlink.
  command eza --icons=auto --hyperlink=auto "${opts[@]}" -- "${files[@]}"
}
