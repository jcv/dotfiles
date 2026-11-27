#!/usr/bin/env python3
"""Checks eza-ls against the real ls in a pty, on a fixture directory.

Usage: test.py [path/to/eza-ls.plugin.zsh | path/to/eza-ls.bash]. The file's extension picks the
shell; EZA_LS_TEST_SHELL names a specific binary (e.g. /bin/bash, macOS's bash 3.2).
Exits 0 on pass, 1 on a mismatch, 2 if eza or the shell is absent.
"""
import fcntl, os, pty, re, select, shutil, struct, subprocess, sys, tempfile, termios, time

here = os.path.dirname(os.path.abspath(__file__))
fn = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "eza-ls.plugin.zsh"))
is_bash = fn.endswith(".bash")
sh = os.environ.get("EZA_LS_TEST_SHELL") or ("bash" if is_bash else "zsh")
if not (shutil.which("eza") and shutil.which(sh)):
    print(f"eza or {sh} not found")
    sys.exit(2)


def argv(cmd, alias=True):
    """The shell command line that sources the plugin and runs cmd, optionally after `alias ls=eza`."""
    pre = "alias ls=eza\n" if alias else ""
    if is_bash:
        # Non-interactive bash ignores aliases unless asked, which would hide a surviving alias.
        return [sh, "--norc", "--noprofile", "-c", f"shopt -s expand_aliases\n{pre}source {fn}\n{cmd}"]
    return [sh, "-f", "-c", f"{pre}source {fn}\n{cmd}"]

d = tempfile.mkdtemp()

now = time.time()
os.mkdir(f"{d}/sub")
for name, size, age in (("old", 2, 300), ("mid", 5000, 200), ("new", 40, 100), (".hid", 1, 250), ("sub/x", 1, 50)):
    with open(f"{d}/{name}", "w") as f:
        f.write("x" * size)
    os.utime(f"{d}/{name}", (now - age, now - age))
os.utime(f"{d}/sub", (now - 10, now - 10))
env = {k: v for k, v in os.environ.items() if not k.startswith(("EZA_", "LS"))}
env.update(TERM="xterm-256color", LANG="en_US.UTF-8")


def run(cmd, limit=5):
    # A pre-existing `alias ls=eza` must not survive sourcing the plugin.
    pid, fd = pty.fork()
    if pid == 0:
        os.chdir(d)
        os.execvpe(sh, argv(cmd), env)
    out, end = b"", time.time() + limit
    while time.time() < end:
        if select.select([fd], [], [], 0.1)[0]:
            try:
                x = os.read(fd, 65536)
            except OSError:
                break
            if not x:
                break
            out += x
    else:
        os.kill(pid, 9)
    rc = os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1])
    os.close(fd)
    t = re.sub(r"\x1b\]8;;.*?\x1b\\|\x1b\[[0-9;]*m", "", out.decode(errors="replace"))
    # Drop icon glyphs (Private Use Area) so eza and ls output compare as plain names.
    return rc, re.sub(r"[-\U000f0000-\U0010ffff]", "", t).split()


bad = []
for flags in ("", "-t", "-tr", "-S", "-Sr", "-r", "-A", "-aA", "-t -- old new"):
    want = run("command ls -1 " + flags.replace("-aA", "-A"))[1]
    got = run("ls " + flags)
    if got != (0, want):
        bad.append(f"ls {flags}: {got}, want {want}")
for cmd, want in (("ls sub", ["x"]), ("ls -F sub", ["x"]), ("ls -h sub", ["x"]), ("ls --sort size old new", ["old", "new"])):
    got = run(cmd)
    if got != (0, want):
        bad.append(f"{cmd}: {got}, want {want}")
for flags in ("-s", "-p", "-C", "-lT old", "-lL old", "-ls old"):
    if (got := run("ls " + flags)) != (want := run("command ls " + flags)):
        bad.append(f"ls {flags} is not the real ls: {got}, want {want}")
if "mid" not in run("ls --tree")[1] or run("ls --tree")[0]:
    bad.append("ls --tree did not reach eza")
if run("ls nope")[0] == 0:
    bad.append("a missing file reported success")
p = subprocess.run(argv("ls -t"), cwd=d, env=env,
                   stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=5)
if p.stdout.split() != ["sub", "new", "mid", "old"]:
    bad.append(f"non-terminal ls -t: {p.stdout!r} {p.stderr!r}")


def has_icons(cmd, **extra):
    """True if `cmd` drew any Private Use Area glyph (an eza icon) in a pty under the given env."""
    saved = dict(env)
    env.pop("TERM_PROGRAM", None)
    env.pop("EZA_LS_ICONS", None)
    env.update(extra)
    pid, fd = pty.fork()
    if pid == 0:
        # eza's --icons=auto draws nothing in a terminal that reports no size, as a bare pty does.
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
        os.chdir(d)
        os.execvpe(sh, argv(cmd, alias=False), env)
    out = b""
    while select.select([fd], [], [], 2)[0]:
        try:
            x = os.read(fd, 65536)
        except OSError:
            break
        if not x:
            break
        out += x
    os.waitpid(pid, 0)
    os.close(fd)
    env.clear()
    env.update(saved)
    return bool(re.search(r"[-\U000f0000-\U0010ffff]", out.decode(errors="replace")))


# Icons only where the terminal can draw them: Ghostty, or an explicit override.
for cmd in ("ls", "ls -l", 'eza "$(eza_ls_icons_flag)"'):
    for extra, want in (
        ({"TERM": "xterm-256color"}, False),
        ({"TERM": "xterm-ghostty"}, True),
        ({"TERM": "xterm-256color", "TERM_PROGRAM": "ghostty"}, True),
        ({"TERM": "xterm-256color", "EZA_LS_ICONS": "always"}, True),
        ({"TERM": "xterm-ghostty", "EZA_LS_ICONS": "never"}, False),
    ):
        if has_icons(cmd, **extra) != want:
            bad.append(f"{cmd} with {extra}: icons {'missing' if want else 'drawn'}")
shutil.rmtree(d)
if bad:
    print("\n".join(bad))
    sys.exit(1)
print(f"eza-ls ({os.path.basename(fn)} under {sh}): all checks pass")
