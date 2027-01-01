# spotlight-exclude

Adds a folder to Spotlight's privacy list from the terminal, so the indexer stops reading it.

The folders that make Spotlight's `mds` and `mdworker` processes burn CPU are usually ones you meet in a terminal: model weights, package caches, build output, virtual machine images. System Settings makes you leave the terminal, open a file picker and type a path to exclude one. With this you stay where you are:

```zsh
cd ~/models
spotlight-exclude ./
```

It also keeps the list in a plain text file, so every Mac you use can share one list through the dotfiles repo you already sync.

## Usage

```
spotlight-exclude [-n] FOLDER ...     exclude folders
spotlight-exclude --list              print the list, one folder per line
spotlight-exclude [-n] --merge FILE   make this Mac's list and FILE both hold the union
spotlight-exclude --never             print the folders it refuses to exclude
```

`-n` shows what would change and changes nothing. Exit status is 0 when done, 1 when something was refused or failed, 64 for a usage error.

### Excluding folders

Each argument is resolved to the real absolute path, so `./`, `..`, a child name and a symlink all name the folder you mean. Several folders can go in one command. Once it returns, files inside the folder no longer appear in `mdfind` results.

A folder that is already excluded, or sits inside an excluded one, is reported and not added a second time.

### What it refuses

| Argument | Why |
|---|---|
| `/Applications`, `~/Applications` | Spotlight is the app launcher; excluding these hides your apps from it |
| `~/Library` as a whole | excluding all of it can break search in Mail, Notes and other built-in apps |
| `/System`, `/Library`, `/usr` | system directories that macOS search features rely on |
| `/`, `/Users`, your home folder | that switches Spotlight off for nearly everything |
| a folder on another volume | each volume keeps its own list; see below |
| a file, or a path that does not exist | the privacy list holds folders |
| a name containing a newline or other control character | the list is handled one folder per line |

Only the folder itself is barred, under any spelling of it: a symlink, `..`, or different letter case. A folder inside one, such as `~/Library/Caches`, is fine. If any argument is refused, nothing is changed. `spotlight-exclude --never` prints the barred folders.

### One list for several Macs

`--merge FILE` compares this Mac's list with a text file and adds to each what the other has. Nothing is ever removed.

```zsh
spotlight-exclude --merge ~/dotfiles/spotlight-exclusions.txt
```

The first run creates the file from this Mac's list. Commit it, pull it on the next Mac and run the same command there: that Mac gains the first one's folders, and the file gains any that only the second Mac had. Run it again on the first Mac after the next pull and the two are level.

The file holds one folder per line. Folders under your home are written as `~/...`, so the file works on a Mac where your user name differs. Blank lines and lines starting with `#` are ignored.

```
# Spotlight privacy list
~/.cache
~/.ollama
~/Projects
/opt/homebrew
```

A folder that does not exist on one of your Macs is still added there. Spotlight keeps the entry and applies it once the folder is created. A line that names another volume (`/Volumes/...`) is skipped with a note. Entries from the file are kept as written, so a folder that is a symlink on one Mac has the same entry on all of them.

To stop excluding a folder, remove it in System Settings on each Mac and delete its line from the file. Otherwise the next merge puts it back.

## How it works

The privacy list for the startup disk is the `Exclusions` array in `/System/Volumes/Data/.Spotlight-V100/VolumeConfiguration.plist`, readable and writable only by root. The command:

1. reads the list with `sudo` and keeps a copy of the whole file in `~/Library/Application Support/spotlight-exclude/`, named by date and time,
2. writes the new list with `plutil`,
3. restarts `mds`, which reads the list only when it starts,
4. reads the list back and fails if a folder it added is missing.

`mds` is restarted with `sudo killall mds`. macOS refuses `launchctl kickstart` for that service under System Integrity Protection, and `launchd` starts a new `mds` within seconds of the old one exiting. Expect Spotlight search to be unavailable for those seconds. The existing index is kept.

`sudo` asks for your password in the usual way. Nothing is installed and nothing runs in the background.

External drives are out of scope. Each volume carries its own list in its own `.Spotlight-V100` folder, with paths relative to that volume, so an exclusion on an external drive lives on the drive.

## Install

Requires macOS and zsh, both of which ship with every Mac, an account that can use `sudo`, and Full Disk Access for the terminal app you run it in (System Settings > Privacy & Security > Full Disk Access). Without that access macOS refuses even root with "Operation not permitted", and the command says so. Over SSH the same goes for remote logins, which have their own full disk access switch in the Remote Login settings. It uses no other tools. Used for real on macOS 27.3; CI runs the test suite on GitHub's current macOS runner, macOS 26 at the time of writing.

By hand: copy the one script to a directory on your `PATH`, `~/bin` in this example.

```zsh
curl -fsSL -o ~/bin/spotlight-exclude https://raw.githubusercontent.com/jcv/dotfiles/main/zsh/spotlight-exclude/spotlight-exclude
chmod +x ~/bin/spotlight-exclude
```

antidote:

```zsh
antidote bundle jcv/dotfiles path:zsh/spotlight-exclude
```

From a clone, source the plugin file in `.zshrc`:

```zsh
source ~/path/to/dotfiles/zsh/spotlight-exclude/spotlight-exclude.plugin.zsh
```

## Test

```zsh
zsh zsh/spotlight-exclude/test.zsh
```

The test points the command at a list file of its own through `SPOTLIGHT_EXCLUDE_PLIST`, so it never touches the real Spotlight list, never calls `sudo` and never restarts `mds`. It covers path resolution, every refusal, writing names with spaces and quotes, and merging in both directions. CI runs it weekly on macOS.
