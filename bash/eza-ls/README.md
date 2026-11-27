# eza-ls for bash

The bash version of [eza-ls](../../zsh/eza-ls): `ls` runs [eza](https://github.com/eza-community/eza) in an interactive shell, keeping ls flag semantics. Behaviour, the flag table and the icon settings are the same as the zsh version, so its README covers both.

Requires bash 3.2 or later (macOS's `/bin/bash` works) and eza 0.18.2 or later.

## Install

Download the file and source it at the **end** of `~/.bashrc`:

```bash
mkdir -p ~/.local/share/eza-ls
curl -fsSL https://raw.githubusercontent.com/jcv/dotfiles/main/bash/eza-ls/eza-ls.bash -o ~/.local/share/eza-ls/eza-ls.bash
echo 'source ~/.local/share/eza-ls/eza-ls.bash' >> ~/.bashrc
```

It has to come after any `alias ls=...` in your `.bashrc`, including the `alias ls='ls --color=auto'` that Ubuntu's default one defines, because it removes that alias when it loads. `command ls` always reaches the real ls.

## Test

The zsh version's test runs it too:

```bash
EZA_LS_TEST_SHELL=/bin/bash python3 zsh/eza-ls/test.py bash/eza-ls/eza-ls.bash
```

CI runs that on macOS (bash 3.2) and Ubuntu (bash 5) on every push and weekly.
