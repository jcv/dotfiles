# eza-ls

Makes `ls` run [eza](https://github.com/eza-community/eza) in an interactive shell without breaking your `ls` muscle memory.

The usual `alias ls=eza` breaks familiar commands, because eza gives several ls flags a different meaning: `-t` picks a time field, `-s` sorts, `-T` draws a tree, `-L` sets the tree depth. `ls -ltr` stops doing what you expect. eza-ls translates only the flags that mean the same thing in both tools and hands everything else to the real `ls`.

## Behaviour

| You type | What runs |
|---|---|
| `-l -a -d -1 -R -i -n` | the same eza flag |
| `-A` | `eza -a` |
| `-t` | `eza --sort=modified`, newest first, as in ls |
| `-S` | `eza --sort=size`, largest first, as in ls |
| `-r` | reverses whichever order applies |
| `-F` | `eza --classify=auto` |
| `-h`, `-G` | accepted and dropped (eza already shows human sizes and colour) |
| any other short flag (`-s`, `-p`, `-C`, `-T`, `-L`, ...) | the real `ls`, unchanged |
| any long option (`--tree`, `--git`, ...) | eza, unchanged, so eza's own options still work |
| output piped or stdin not a terminal | the real `ls`, so scripts and pipes are unaffected |

eza sorts time and size ascending where ls sorts them descending, so eza-ls flips the direction to match ls. Combined flags work (`-ltr`, `-laS`). `--` ends option parsing as usual.

## Icons

eza's icons are [Nerd Font](https://www.nerdfonts.com/) glyphs. A terminal whose font lacks them prints empty boxes, which is common over SSH from a phone or a second terminal app. eza-ls turns icons on only in [Ghostty](https://ghostty.org/), which bundles the glyphs (detected from `TERM_PROGRAM=ghostty`, or `TERM=xterm-ghostty` over SSH), and off everywhere else.

Override with `EZA_LS_ICONS`:

| Value | Effect |
|---|---|
| unset | icons in Ghostty only |
| `always` | icons in any terminal (use when your font is a Nerd Font) |
| `never` | no icons |

Icons stay off when output isn't a terminal, whatever the setting. A `--icons` option you pass yourself wins over the plugin's choice.

Your own eza aliases can follow the same decision:

```zsh
alias ll='eza -l "$(eza_ls_icons_flag)"'
```

Hyperlinks are on. eza 0.18 takes `--hyperlink` as a plain switch, while later releases need `--hyperlink=auto`, so the plugin checks once which form the installed eza accepts. The explicit `=auto` matters in current releases: eza 0.23.5 takes a following path as the value of a bare `--icons` or `--hyperlink`.

## Install

For bash, use [`bash/eza-ls`](../../bash/eza-ls) instead.

Requires zsh and eza 0.18.2 or later (the version Ubuntu 24.04 ships). Tested on macOS (BSD `ls`) and Linux (GNU `ls`).

antidote:

```zsh
antidote bundle jcv/dotfiles path:zsh/eza-ls
```

zinit:

```zsh
zinit snippet https://github.com/jcv/dotfiles/blob/main/zsh/eza-ls/eza-ls.plugin.zsh
```

By hand: clone the repo and source the file from `.zshrc`:

```zsh
source ~/path/to/dotfiles/zsh/eza-ls/eza-ls.plugin.zsh
```

The plugin removes any existing `ls` alias when it loads. `command ls` always reaches the real ls.

## Test

```zsh
python3 zsh/eza-ls/test.py
```

It creates a fixture directory, runs both the wrapper and the real `ls` in a pseudo-terminal, and compares the results: sort order, reversal, hidden files, `--`, fall-through flags, eza long options, non-terminal use, and when icons are drawn. CI runs it weekly on macOS with Homebrew's eza and on Ubuntu with both the latest eza release and Ubuntu's packaged 0.18.2, so a change in eza's flags shows up as a failing build.
