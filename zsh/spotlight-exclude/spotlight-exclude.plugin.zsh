# Makes the spotlight-exclude command available in a shell that sources this file, without touching
# PATH. The command itself is the script beside this file and also runs on its own.
0=${ZERO:-${${0:#$ZSH_ARGZERO}:-${(%):-%N}}}
0=${${(M)0:#/*}:-$PWD/$0}
typeset -g _spotlight_exclude=${0:A:h}/spotlight-exclude
spotlight-exclude() { "$_spotlight_exclude" "$@" }
