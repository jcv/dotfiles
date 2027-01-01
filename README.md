# dotfiles

Shell and tool configuration that is useful outside one machine. Each piece lives in its own directory and installs on its own.

| Module | What it does |
|---|---|
| [`zsh/eza-ls`](zsh/eza-ls) | `ls` runs eza while keeping ls flag semantics; flags that don't translate go to the real ls |
| [`bash/eza-ls`](bash/eza-ls) | The same, for bash 3.2 and later |
| [`zsh/spotlight-exclude`](zsh/spotlight-exclude) | Excludes a folder from Spotlight from the terminal and keeps one privacy list across several Macs (macOS only) |

Everything here is tested on macOS and, where it applies, Linux. Licensed under MIT.
