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

    # Status clicks select in place instead of switch-client's full redraw.
    keys = run("list-keys", "-T", "root", "MouseDown1Status").stdout
    assert "select-window" in keys and "switch-client" not in keys, keys

    # The client-session hook must not carry a nested -t target: the window
    # context is gone by the time the nested command runs.
    generated = (ROOT / "tmux/tmux.conf").read_text()
    assert 'client-session-changed[60] "set -wu @moonline-exit"' in generated

    # A running command turns the light blue and reports its duration. The
    # idle label is used because the active index is also focus blue.
    send("sleep 2")
    wait_for(lambda: fmt("#{pane_command_running}") == "1")
    idle = fmt("#{E:window-status-format}")
    assert "fg=#82aaff" in idle, idle
    wait_for(lambda: fmt("#{pane_command_running}") == "0")
    assert int(fmt("#{pane_command_duration}")) >= 1

    # The light sits after the window name, uses the medium circle, and is
    # absent from the current window.
    source = run("show", "-gv", "window-status-format").stdout
    assert source.index("window_name") < source.index("\U000F09DE"), source
    assert "•" not in fmt("#{E:window-status-format}")
    assert "\U000F09DE" not in fmt("#{E:window-status-current-format}")

    # Interactive apps hide the light instead of showing a running dot.
    with tempfile.TemporaryDirectory(prefix="dotfiles-tools-") as directory:
        fake = Path(directory) / "opencode"
        fake.symlink_to(shutil.which("sleep"))
        send(f"{fake} 3")
        wait_for(lambda: fmt("#{pane_current_command}") == "opencode")
        idle = fmt("#{E:window-status-format}")
        assert "fg=#82aaff" not in idle and "fg=#c3e88d" not in idle, idle
        wait_for(lambda: fmt("#{pane_command_running}") == "0", timeout=10)

    # The active window never keeps a result marker.
    send("false")
    wait_for(lambda: fmt("#{pane_command_running}") == "0" and fmt("#{pane_command_status}") == "1")
    assert run("show", "-wv", "-t", "check", "@moonline-exit").returncode != 0

    # Results stay on inactive windows and are acknowledged by visiting them.
    pane2 = run("new-window", "-d", "-t", "check", "-P", "-F", "#{pane_id}", FISH).stdout.strip()
    window2 = fmt("#{window_id}", pane2)
    send("false", pane2)
    wait_for(lambda: run("show", "-wv", "-t", pane2, "@moonline-exit").stdout.strip() == "1")
    idle2 = fmt("#{E:window-status-format}", pane2)
    assert "fg=#ff757f" in idle2 and "\U000F09DE1" in idle2, idle2
    style = re.search(r"\[([^\]]*)\]\s*" + "\U000F09DE", idle2).group(1)
    assert "bold" not in style, style

    # Signal exits are yellow and keep their signal-derived code.
    send("sh -c 'kill -INT $$'", pane2)
    wait_for(lambda: run("show", "-wv", "-t", pane2, "@moonline-exit").stdout.strip() == "130")
    idle2 = fmt("#{E:window-status-format}", pane2)
    assert "fg=#ffc777" in idle2 and "\U000F09DE130" in idle2, idle2

    send("true", pane2)
    wait_for(lambda: run("show", "-wv", "-t", pane2, "@moonline-exit").stdout.strip() == "0")
    assert "fg=#c3e88d" in fmt("#{E:window-status-format}", pane2)
    run("select-window", "-t", window2)
    run("select-window", "-t", "check:1")
    assert run("show", "-wv", "-t", pane2, "@moonline-exit").returncode != 0
    assert "fg=#c3e88d" not in fmt("#{E:window-status-format}", pane2)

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

    extra = run("split-window", "-t", "check", "-P", "-F", "#{pane_id}", FISH).stdout.strip()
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

    print("tmux status and naming checks passed.")
finally:
    run("kill-server")
