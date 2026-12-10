"""Exercise the tmux status light and window naming with a scratch server."""

import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time


ROOT = Path(__file__).resolve().parents[2]
TMUX = shutil.which("tmux")
FISH = shutil.which("fish")
SOCKET = f"dotfiles-check-{os.getpid()}"


def shell_integration():
    """OSC 133 command status formats and hooks need tmux 3.8 or newer."""
    raw = subprocess.check_output([TMUX, "-V"], text=True)
    major, minor = map(int, re.search(r"(\d+)\.(\d+)", raw).groups())
    return (major, minor) >= (3, 8)


def run(*args):
    return subprocess.run([TMUX, "-L", SOCKET, *args], capture_output=True, text=True, encoding="utf-8")


def fmt(value, target="check"):
    return run("display-message", "-p", "-t", target, value).stdout.strip()


def wait_for(predicate, timeout=15):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if predicate():
            return
        time.sleep(0.1)
    raise TimeoutError("timed out waiting for tmux state")


def wait_ms(predicate, timeout=5, pause=0.01):
    """Return how long predicate took to become true, in milliseconds."""
    start = time.monotonic()
    while time.monotonic() - start < timeout:
        if predicate():
            return (time.monotonic() - start) * 1000
        time.sleep(pause)
    raise TimeoutError("timed out waiting for tmux state")


def send(line, target="check"):
    result = run("send-keys", "-t", target, line, "Enter")
    assert result.returncode == 0, result.stderr


def rendered(pane="check", current=False):
    """Expanded window label forced onto the live loop (cache invalidated)."""
    run("set", "-wqu", "-t", pane, "@moonline-badges-ready")
    return fmt("#{E:window-status-current-format}" if current else "#{E:window-status-format}", pane)


if not TMUX or not FISH:
    print("tmux or fish not installed; skipping.")
    sys.exit(0)

integration = shell_integration()
try:
    load = run("-f", str(ROOT / "tmux/tmux.conf"), "new-session", "-d", "-s", "check",
               "-x", "120", "-y", "40", FISH)
    assert load.returncode == 0, load.stderr
    assert not re.search(r"invalid|unknown|error", load.stderr, re.I), load.stderr

    if not integration:
        print(f"tmux {run('-V').stdout.strip()}: config loads; status light needs tmux 3.8+.")
        sys.exit(0)

    hooks = run("show-hooks", "-g", "pane-command-finished").stdout
    assert "refresh-client -S" in hooks, hooks

    # Status clicks select in place instead of switch-client's full redraw,
    # and both mouse paths acknowledge the last result.
    keys = run("list-keys", "-T", "root", "MouseDown1Status").stdout
    assert "select-window" in keys and "switch-client" not in keys, keys
    for target in ("MouseDown1Status", "MouseDown1Pane"):
        assert "@moonline-exit" in run("list-keys", "-T", "root", target).stdout
    assert "@moonline-exit" in run("list-keys", "-T", "root", "Enter").stdout
    menu = run("list-keys", "-T", "prefix", ",").stdout
    assert "display-menu" in menu and "Reset to automatic" in menu and "automatic-rename on" in menu, menu

    generated = (ROOT / "tmux/tmux.conf").read_text()
    assert 'pane-command-started[60] "set -pu @moonline-exit ; set -pu @moonline-exit-id"' in generated

    # A running command turns the light blue and reports its duration. The
    # idle label is used because the active index is also focus blue.
    send("sleep 2")
    wait_for(lambda: fmt("#{pane_command_running}") == "1")
    # The running dot is gated on one second to avoid startup flicker.
    wait_for(lambda: int(fmt("#{pane_command_duration}") or "0") >= 1, timeout=5)
    idle = fmt("#{E:window-status-format}")
    assert "fg=#82aaff" in idle, idle
    wait_for(lambda: fmt("#{pane_command_running}") == "0")
    assert int(fmt("#{pane_command_duration}")) >= 1

    # The light sits after the window name and uses the medium circle.
    source = run("show", "-gv", "window-status-format").stdout
    assert source.index("window_name") < source.index("\U000F09DE"), source
    assert "•" not in fmt("#{E:window-status-format}")

    # Interactive apps hide the light instead of showing a running dot.
    with tempfile.TemporaryDirectory(prefix="dotfiles-tools-") as directory:
        fake = Path(directory) / "opencode"
        fake.symlink_to(shutil.which("sleep"))
        send(f"{fake} 3")
        wait_for(lambda: fmt("#{pane_current_command}") == "opencode")
        idle = rendered()
        assert "fg=#82aaff" not in idle and "fg=#c3e88d" not in idle, idle
        wait_for(lambda: fmt("#{pane_command_running}") == "0", timeout=10)

    # The active window keeps failures until input acknowledges them.
    send("false")
    wait_for(lambda: fmt("#{pane_command_running}") == "0" and fmt("#{pane_command_status}") == "1")
    wait_for(lambda: run("show", "-pv", "-t", "check", "@moonline-exit").stdout.strip() == "1")
    assert "fg=#ff757f" in rendered(current=True)

    # A new command acknowledges at start.
    send("sleep 2")
    wait_for(lambda: fmt("#{pane_command_running}") == "1")
    assert run("show", "-pv", "-t", "check", "@moonline-exit").returncode != 0
    wait_for(lambda: fmt("#{pane_command_running}") == "0")

    # Success in the active window is skipped rather than shown later.
    assert run("show", "-pv", "-t", "check", "@moonline-exit").returncode != 0
    assert "fg=#c3e88d" not in rendered(current=True)
    assert "fg=#c3e88d" not in rendered()

    # Enter acknowledges a failure even when it runs no command.
    send("false")
    wait_for(lambda: run("show", "-pv", "-t", "check", "@moonline-exit").stdout.strip() == "1")
    run("send-keys", "-K", "-t", "check", "Enter")
    wait_for(lambda: run("show", "-pv", "-t", "check", "@moonline-exit").returncode != 0)
    assert run("show", "-pv", "-t", "check", "@moonline-exit-id").returncode != 0

    # Results also persist on inactive windows, across visits, until input.
    pane2 = run("new-window", "-d", "-t", "check", "-P", "-F", "#{pane_id}", FISH).stdout.strip()
    window2 = fmt("#{window_id}", pane2)
    send("false", pane2)
    wait_for(lambda: run("show", "-pv", "-t", pane2, "@moonline-exit").stdout.strip() == "1")
    idle2 = rendered(pane2)
    assert "fg=#ff757f" in idle2 and "\U000F09DE1" in idle2, idle2
    style = re.search(r"\[([^\]]*)\]\s*" + "\U000F09DE", idle2).group(1)
    assert "bold" not in style, style

    # Signal exits are yellow and keep their signal-derived code.
    send("sh -c 'kill -INT $$'", pane2)
    wait_for(lambda: run("show", "-pv", "-t", pane2, "@moonline-exit").stdout.strip() == "130")
    idle2 = rendered(pane2)
    assert "fg=#ffc777" in idle2 and "\U000F09DE130" in idle2, idle2

    # Visiting does not acknowledge a failure; starting a command does.
    run("select-window", "-t", window2)
    run("select-window", "-t", "check:1")
    assert run("show", "-pv", "-t", pane2, "@moonline-exit").stdout.strip() == "130"
    send("true", pane2)
    wait_for(lambda: run("show", "-pv", "-t", pane2, "@moonline-exit").stdout.strip() == "0")
    assert "fg=#c3e88d" in rendered(pane2)
    # Visiting does acknowledge a success.
    run("select-window", "-t", window2)
    run("select-window", "-t", "check:1")
    wait_for(lambda: run("show", "-pv", "-t", pane2, "@moonline-exit").returncode != 0)
    wait_for(lambda: run("show", "-wv", "-t", pane2, "@moonline-badges-ready").returncode != 0)
    send("sleep 2", pane2)
    wait_for(lambda: fmt("#{pane_command_running}", pane2) == "1")
    assert run("show", "-pv", "-t", pane2, "@moonline-exit").returncode != 0
    wait_for(lambda: fmt("#{pane_command_running}", pane2) == "0")

    # Prompt return refreshes the Git worktree name even without focus changes.
    with tempfile.TemporaryDirectory(prefix="dotfiles-repo-") as directory:
        repo = Path(directory) / "sample-repo"
        subprocess.run(["git", "init", "-q", str(repo)], check=True,
                       env=dict(os.environ, GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1"))
        # Warm the lookup, then measure a fresh directory change.
        send(f"cd {repo}")
        wait_for(lambda: fmt("#{@moonline-repo-name}") == "sample-repo")
        send("cd /tmp")
        wait_for(lambda: fmt("#{@moonline-repo-name}") == "")
        wait_for(lambda: fmt("#{window_name}") == "tmp")
        send(f"cd {repo}")
        elapsed = wait_ms(lambda: fmt("#{window_name}") == "sample-repo")
        assert elapsed < 400, f"window rename took {elapsed:.0f}ms"

        # Non-ignored processes rename the window while they run...
        send("sleep 2")
        wait_for(lambda: fmt("#{E:automatic-rename-format}") == "sleep")
        wait_for(lambda: fmt("#{window_name}") == "sleep")
        wait_for(lambda: fmt("#{window_name}") == "sample-repo")

        # ...while ignored ones never drive the name.
        with tempfile.TemporaryDirectory(prefix="dotfiles-tools-") as tools_dir:
            fake = Path(tools_dir) / "opencode"
            fake.symlink_to(shutil.which("sleep"))
            send(f"{fake} 2")
            wait_for(lambda: fmt("#{pane_current_command}") == "opencode")
            assert fmt("#{E:automatic-rename-format}") == "sample-repo"
            time.sleep(0.8)
            assert fmt("#{window_name}") == "sample-repo"
            wait_for(lambda: fmt("#{pane_command_running}") == "0", timeout=10)

        # Rapid directory changes settle on the newest request.
        rapid = []
        for name in ("rapid-a", "rapid-b"):
            target = repo.parent / name
            subprocess.run(["git", "init", "-q", str(target)], check=True,
                           env=dict(os.environ, GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1"))
            rapid.append(target)
        send(f"cd {rapid[0]}; cd {rapid[1]}; cd {rapid[0]}")
        wait_for(lambda: fmt("#{@moonline-repo-name}") == "rapid-a")

    # Background lookups must never report failure into the status line.
    config = (ROOT / "tmux/tmux.conf").read_text()
    assert not re.search(r"\|\| exit(?! 0)", config), "background lookup can fail noisily"
    assert "exit 0" in config

    # The workspace label mirrors modal state while the right side stays put.
    left = lambda: fmt("#{E:status-left}")
    assert "fg=#82aaff" in left(), left()
    assert run("show", "-gv", "status-interval").stdout.strip() == "1"

    pane1 = fmt("#{pane_id}")
    extra = run("split-window", "-t", "check", "-P", "-F", "#{pane_id}", FISH).stdout.strip()

    # Per-pane markers aggregate into the window label.
    for pane in (pane1, extra):
        run("set", "-pu", "-t", pane, "@moonline-exit")
    run("set", "-p", "-t", pane1, "@moonline-exit", "1")
    run("set", "-p", "-t", extra, "@moonline-exit", "0")
    run("set", "-wqu", "-t", pane1, "@moonline-badges-ready")
    label = fmt("#{E:window-status-format}")
    assert label.count("\U000F09DE") == 2, label
    assert "fg=#ff757f" in label and "fg=#c3e88d" in label, label
    for pane in (pane1, extra):
        run("set", "-pu", "-t", pane, "@moonline-exit")

    run("resize-pane", "-Z", "-t", "check")
    assert "fg=#86e1fc" in left(), left()
    run("resize-pane", "-Z", "-t", "check")
    run("kill-pane", "-t", extra)

    run("set", "-w", "-t", "check", "synchronize-panes", "on")
    assert "fg=#4fd6be" in left(), left()
    run("set", "-w", "-t", "check", "synchronize-panes", "off")

    run("copy-mode", "-t", "check")
    assert "fg=#c099ff" in left(), left()
    run("send-keys", "-t", "check", "-X", "cancel")

    # An idle nested shell is quiet; a shell with a running child is a task.
    send("sh")
    wait_for(lambda: fmt("#{pane_current_command}") == "sh")
    wait_for(lambda: fmt("#{@moonline-idle-shell}") == "1", timeout=10)
    assert "fg=#82aaff" not in fmt("#{E:window-status-format}")
    send("exit")
    wait_for(lambda: fmt("#{pane_current_command}") == "fish", timeout=10)

    # A launcher's child is resolved for context (yazi -> nvim), and the
    # resolved process still obeys the ignore rules (no running dot).
    with tempfile.TemporaryDirectory(prefix="dotfiles-handoff-") as directory:
        tree = Path(directory) / "tree.py"
        tree.write_text(
            """\
import subprocess, sys, time, threading
child = subprocess.Popen([
    sys.executable, "-c",
    "import ctypes,time; ctypes.CDLL('libc.so.6').prctl(15,b'nvim',0,0,0); time.sleep(30)",
])
def tick():
    for _ in range(20):
        print("tick", flush=True)
        time.sleep(0.3)
threading.Thread(target=tick, daemon=True).start()
try:
    time.sleep(30)
finally:
    child.terminate()
"""
        )
        fake = Path(directory) / "yazi"
        fake.symlink_to(shutil.which("python3"))
        send(f"{fake} {tree}")
        wait_for(lambda: fmt("#{pane_current_command}") == "yazi")
        wait_for(lambda: fmt("#{@moonline-fg}") == "nvim", timeout=10)
        assert "fg=#82aaff" not in rendered()
        run("send-keys", "-t", "check", "C-c")
        wait_for(lambda: fmt("#{pane_current_command}") == "fish", timeout=10)

    # The badge cache is ordered by pane index, not by the pane tree order.
    for _ in range(2):
        run("split-window", "-t", "check", FISH)
    rows = sorted(run("list-panes", "-t", "check", "-F", "#{pane_index} #{pane_id}").stdout.splitlines())
    ids = [row.split()[1] for row in rows]
    for pane in ids:
        run("set", "-pu", "-t", pane, "@moonline-exit")
    run("set", "-p", "-t", ids[0], "@moonline-exit", "7")
    run("set", "-p", "-t", ids[2], "@moonline-exit", "3")
    run("set", "-wqu", "-t", "check", "@moonline-badges-ready")
    send("true", ids[1])
    wait_for(lambda: run("show", "-wqv", "-t", "check", "@moonline-badges-ready").stdout.strip() == "1")
    cached = run("show", "-wqv", "-t", "check", "@moonline-badges").stdout
    codes = re.findall("\U000F09DE(\\d+)", cached)
    assert codes == ["7", "3"], (codes, cached)
    for pane in ids[1:]:
        run("kill-pane", "-t", pane)

    print("tmux status and naming checks passed.")
finally:
    run("kill-server")
