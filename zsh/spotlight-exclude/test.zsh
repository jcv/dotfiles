#!/bin/zsh
# Tests spotlight-exclude against a list file of its own, so the real Spotlight list, sudo and mds
# are never touched. Usage: zsh test.zsh. Exits 0 on pass, 1 on a failure, 2 off macOS.
emulate -R zsh
setopt no_unset
[[ $OSTYPE == darwin* ]] || { print "spotlight-exclude needs macOS"; exit 2 }

cmd=${0:A:h}/spotlight-exclude
t=$(mktemp -d) || exit 1
trap 'rm -rf "$t"' EXIT
t=${t:A}
mkdir -p "$t/a/b/sub" "$t/a/c" "$t/covered/deep" "$t/exact" "$t/space dir" "$t/q\"uote"
ln -s "$t/a/c" "$t/link"
: > "$t/file.txt"
export SPOTLIGHT_EXCLUDE_PLIST="$t/list.plist"
typeset -a fail
tests=0

reset() {   # reset [entry ...]: a fresh list holding the entries given
  rm -f "$SPOTLIGHT_EXCLUDE_PLIST"
  plutil -create xml1 "$SPOTLIGHT_EXCLUDE_PLIST"
  local e
  plutil -insert Exclusions -json '[]' "$SPOTLIGHT_EXCLUDE_PLIST"
  for e in "$@"; do plutil -insert Exclusions -string "$e" -append "$SPOTLIGHT_EXCLUDE_PLIST"; done
}
# expect <label> <exit> <text the output must contain> <dir to run in> <args...>
expect() {
  local label=$1 want=$2 text=$3 dir=$4 out rc
  shift 4
  out=$(cd "$dir" && "$cmd" "$@" 2>&1); rc=$?
  (( tests++ ))
  (( rc == want )) || fail+=("$label: exit $rc, wanted $want ($out)")
  [[ $out == *"$text"* ]] || fail+=("$label: output lacks '$text' ($out)")
}
same() {   # same <label> <got> <wanted>
  (( tests++ ))
  [[ $2 == $3 ]] || fail+=("$1: got '$2', wanted '$3'")
}

# Resolving what was typed into the folder it names.
reset "$t/covered" "$t/exact"
before=$(md5 -q "$SPOTLIGHT_EXCLUDE_PLIST")
expect "./ from inside the folder"  0 "would add $t/a/b"       "$t/a/b" -n ./
expect "dot"                        0 "would add $t/a/b"       "$t/a/b" -n .
expect "child by relative name"     0 "would add $t/a/b/sub"   "$t/a/b" -n sub
expect "sibling through .."         0 "would add $t/a/c"       "$t/a/b" -n ../c
expect "absolute path"              0 "would add $t/a/c"       "$t"     -n "$t/a/c"
expect "trailing slash"             0 "would add $t/a/c"       "$t"     -n "$t/a/c/"
expect "symlink resolves"           0 "would add $t/a/c"       "$t"     -n link
expect "space in the name"          0 "would add $t/space dir" "$t"     -n "space dir"
expect "two folders at once"        0 "would add $t/a/c"       "$t"     -n a/b a/c
expect "already excluded"           0 "already excluded"       "$t"     -n exact
expect "inside an excluded folder"  0 "already covered by $t/covered" "$t" -n covered/deep

# Refusals.
expect "missing path"               1 "not a folder"           "$t"     -n nope
expect "a file"                     1 "not a folder"           "$t"     -n file.txt
expect "one bad argument stops all" 1 "Nothing was changed"    "$t"     a/b nope
for barred in / /Users "$HOME" /Applications "$HOME/Library" /System /Library /usr; do
  expect "never exclude $barred"    1 "never excluded"         "$t"     -n "$barred"
done
expect "never, by relative path"    1 "never excluded"         "$HOME/Library/Caches" -n ..
ln -s /Applications "$t/apps"
expect "never, through a symlink"   1 "never excluded"         "$t"     -n apps
[[ -e /applications ]] && expect "never, in another case" 1 "never excluded" "$t" -n /applications
expect "never, with the data volume prefix" 1 "never excluded" "$t"     -n /System/Volumes/Data/Applications
mkdir -p "$t/nl"$'\n'"/Applications"
expect "a newline in the name"      1 "control characters"     "$t"     -n "$t/nl"$'\n'"/Applications"
expect "inside ~/Library is fine"   0 "would add $HOME/Library/Preferences" "$t" -n "$HOME/Library/Preferences"
expect "no arguments"              64 "usage"                  "$t"
expect "unknown option"            64 "usage"                  "$t"     --nope
other=
for v in /Volumes/*(N/); do
  [[ -L $v ]] && continue
  [[ $(stat -f %d "$v" 2>/dev/null) != $(stat -f %d /System/Volumes/Data) ]] && { other=$v; break }
done
[[ -n $other ]] && expect "folder on another volume" 1 "not on the startup disk" "$t" -n "$other"
same "-n and refusals leave the list alone" "$(md5 -q "$SPOTLIGHT_EXCLUDE_PLIST")" "$before"

# Adding for real, to the test list.
reset "$t/exact"
expect "adds"                       0 "excluded $t/a/b"        "$t/a/b" ./
expect "adds awkward names"         0 "excluded $t/q\"uote"    "$t"     "space dir" "q\"uote"
same "--list prints the list sorted" "$("$cmd" --list)" "$t/a/b
$t/exact
$t/q\"uote
$t/space dir"
expect "a second add changes nothing" 0 "already excluded"     "$t/a/b" ./
reset
expect "--list on an empty list"    0 ""                       "$t"     --list
plutil -remove Exclusions "$SPOTLIGHT_EXCLUDE_PLIST"
expect "adds when the list has no Exclusions key" 0 "excluded $t/a/c" "$t" a/c

# Merging with a list file.
reset "$t/exact" "$HOME/Library/Caches"
f="$t/shared.txt"
expect "merge -n onto a new file"   0 "would add to $f: ~/Library/Caches" "$t" -n --merge "$f"
same "-n creates no file" "$([[ -e $f ]] && print yes || print no)" "no"
expect "merge creates the file"     0 "$f gained ~/Library/Caches" "$t" --merge "$f"
same "the file holds both entries, home-relative" "$(grep -v '^#' "$f")" "$t/exact
~/Library/Caches"
expect "merge again is a no-op"     0 "already in step: 2 folders" "$t" --merge "$f"

print -r -- "  ~/from-another-mac  " >> "$f"
print -r -- "" >> "$f"
print -rn -- "$t/a/c/" >> "$f"
reset "$t/only-here"
expect "merge -n shows both directions" 0 "would add to this Mac: $HOME/from-another-mac" "$t" -n --merge "$f"
expect "merge both ways"            0 "this Mac gained $HOME/from-another-mac" "$t" --merge "$f"
same "the list holds the union, missing folders included" "$("$cmd" --list)" "$HOME/Library/Caches
$HOME/from-another-mac
$t/a/c
$t/exact
$t/only-here"
same "the file gained this Mac's entry on its own line" "$(tail -n 2 "$f")" "$t/a/c/
$t/only-here"
expect "merge after that is a no-op" 0 "already in step: 5 folders" "$t" --merge "$f"

print -r -- "/Volumes/SomeOtherDisk/models" > "$t/vol.txt"
reset "$t/exact"
expect "an entry for another volume is passed over" 0 "skipped /Volumes/SomeOtherDisk/models" "$t" --merge "$t/vol.txt"
same "and is not added to the list" "$("$cmd" --list)" "$t/exact"

print -r -- "~/Library" > "$t/bad.txt"
expect "a barred entry in the file stops the merge" 1 "should never be excluded" "$t" --merge "$t/bad.txt"
for alias in /Applications/ /Applications/. /Library/../Applications "~/Library/../Library" /System/Volumes/Data/Applications /usr/; do
  print -r -- "$alias" > "$t/bad.txt"
  expect "barred in the file as $alias" 1 "should never be excluded" "$t" --merge "$t/bad.txt"
done
if [[ -e /applications ]]; then
  print -r -- "/applications" > "$t/bad.txt"
  expect "barred in the file in another case" 1 "should never be excluded" "$t" --merge "$t/bad.txt"
fi
print -r -- "$t/apps" > "$t/bad.txt"
expect "barred in the file through a symlink" 1 "should never be excluded" "$t" --merge "$t/bad.txt"
print -r -- "$t/link" > "$t/aslink.txt"
expect "a linked folder in the file is kept as written" 0 "would add to this Mac: $t/link" "$t" -n --merge "$t/aslink.txt"
print -r -- "$t/a/./b/../c" > "$t/dots.txt"
expect "dots in a file entry are removed" 0 "would add to this Mac: $t/a/c" "$t" -n --merge "$t/dots.txt"
print -r -- "$t/a"$'\t'"b" > "$t/bad.txt"
expect "a control character in the file stops the merge" 1 "control characters" "$t" --merge "$t/bad.txt"
print -r -- "/System/Volumes/Datax/models" > "$t/near.txt"
expect "a path that only starts like the data volume is kept whole" 0 "would add to this Mac: /System/Volumes/Datax/models" "$t" -n --merge "$t/near.txt"
print -r -- "relative/path" > "$t/bad.txt"
expect "a relative entry in the file stops the merge" 1 "not an absolute or ~/ path" "$t" --merge "$t/bad.txt"
reset /Applications
expect "a barred entry on this Mac stops the merge" 1 "should never be excluded" "$t" --merge "$t/new.txt"
same "and no file is written" "$([[ -e $t/new.txt ]] && print yes || print no)" "no"
expect "--merge without a file"    64 "usage"                  "$t"     --merge
same "--never prints the barred folders" "$("$cmd" --never)" "/
/Users
$HOME
/Applications
$HOME/Applications
$HOME/Library
/System
/Library
/usr"

if (( ${#fail} )); then
  print -rl -- "FAIL ${^fail[@]}"
  exit 1
fi
print "PASS $tests checks"
