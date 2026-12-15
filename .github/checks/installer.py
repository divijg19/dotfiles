"""Run the Bash entry points against local fixtures in an isolated home."""

import errno
import json
import os
from pathlib import Path
import pty
import select
import subprocess
import sys
import tempfile
import time


ROOT = Path(__file__).resolve().parents[2]
REPO_URL = "https://github.com/divijg19/dotfiles.git"


def git_fixture(home, env):
    return dict(env, GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
                GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0=f"url.{home.as_uri()}.insteadOf",
                GIT_CONFIG_VALUE_0=REPO_URL)


def bootstrap(home, env):
    config = home / "config"
    env = dict(env, XDG_CONFIG_HOME=str(config))

    def run(dry_run="0"):
        return subprocess.check_output(
            ["bash", str(ROOT / "bootstrap.sh")], text=True,
            env=dict(env, DOTFILES_DRY_RUN=dry_run),
        )

    assert "Would link" in run("1") and not config.exists()
    run()
    assert not (config / "fish").is_symlink()
    assert (config / "fish/config.fish").resolve() == ROOT / "fish/config.fish"
    assert (config / "tmux/tmux.conf").resolve() == ROOT / "tmux/tmux.conf"
    assert (config / "sh/gn.sh").resolve() == ROOT / "sh/gn.sh"
    assert "Linked " not in run() and not list(config.glob("*.backup.*"))

    for app in ("atuin", "fish", "tmux", "yazi", "zed"):
        (config / app).rename(home / app)
        (config / app).symlink_to(ROOT / app, target_is_directory=True)
    preview = run("1")
    assert "Would back up" not in preview
    assert all(f"Would keep {config / app} -> {ROOT / app}" in preview
               for app in ("atuin", "fish", "tmux", "yazi", "zed"))
    run()
    for app in ("atuin", "fish", "tmux", "yazi", "zed"):
        assert (config / app).is_symlink() and (config / app).resolve() == ROOT / app
    assert not list(config.glob("*.backup.*"))

    remote = home / "bootstrap-source"
    subprocess.run(["git", "clone", "-q", "--depth", "1", ROOT.as_uri(), str(remote)], check=True, env=env)
    checkout = home / "checkout"
    fresh_config = home / "piped-config"
    piped_env = dict(git_fixture(remote, env), DOTFILES_DIR=str(checkout),
                     XDG_CONFIG_HOME=str(fresh_config), DOTFILES_DRY_RUN="0")
    script = (ROOT / "bootstrap.sh").read_bytes()

    def piped():
        return subprocess.run(["bash"], input=script, cwd=home, env=piped_env,
                              capture_output=True, timeout=25)

    result = piped()
    assert result.returncode == 0, result.stderr.decode()
    assert (fresh_config / "fish/config.fish").resolve(strict=True) == checkout / "fish/config.fish"
    remote.rename(home / "offline-source")
    result = piped()
    assert result.returncode == 0 and b"Linked " not in result.stdout, result.stderr.decode()
    piped_env["DOTFILES_DIR"] = str(home / "failed-checkout")
    assert piped().returncode != 0
    assert not list(home.glob("failed-checkout*"))


def publisher(home, env):
    remote = home / "publisher.git"
    subprocess.run(["git", "init", "-q", "--bare", str(remote)], check=True, env=env)
    tools = home / "publisher-tools"
    tools.mkdir()
    gh = tools / "gh"
    gh.write_text('#!/bin/sh\ncase "$1" in\n'
                  'auth) exit 0 ;;\napi) [ "${FAIL_API:-0}" = 0 ] && cat "$FIXTURE" ;;\n'
                  '*) exit 1 ;;\nesac\n')
    gh.chmod(0o755)
    fixture = home / "feed.json"
    summary = home / "summary"
    env = dict(git_fixture(remote, env), PATH=f"{tools}{os.pathsep}{env['PATH']}",
               FIXTURE=str(fixture), GITHUB_REPOSITORY="divijg19/dotfiles",
               GITHUB_REPOSITORY_OWNER="divijg19", GITHUB_WORKSPACE=str(ROOT),
               GITHUB_STEP_SUMMARY=str(summary))

    def publish(**overrides):
        return subprocess.run(["bash", str(ROOT / ".github/checks/publish-index.sh")],
                              env=dict(env, **overrides), capture_output=True, timeout=25)

    def ref():
        return subprocess.check_output(["git", "-C", str(remote), "rev-parse", "repository-index"])

    row = dict(name="Pulse", owner=dict(login="divijg19"), archived=False, fork=False, private=False)
    fixture.write_text(json.dumps([[row, dict(row, name="Private", private=True)],
                                   [row, dict(row, name="Foreign", owner=dict(login="other"))]]))
    result = publish()
    assert result.returncode == 0, result.stderr.decode()
    previous = ref()
    feed = subprocess.check_output(
        ["git", "-C", str(remote), "show", "repository-index:repositories.json"])
    assert json.loads(feed) == [dict(name="Pulse", archived=False, fork=False)]
    assert publish().returncode == 0 and ref() == previous
    assert publish(FAIL_API="1").returncode != 0 and ref() == previous
    fixture.write_text(json.dumps([[dict(row, name="..")]]))
    assert publish().returncode != 0 and ref() == previous
    assert summary.read_text().splitlines() == [
        "Repository index published (1 repositories).",
        "Repository index unchanged (1 repositories).",
        "Repository index refresh failed.",
        "Repository index refresh failed.",
    ]


def installer(home, env, *, source_build=False):
    tools = home / "tools"
    tools.mkdir(exist_ok=True)
    curl = tools / "curl"
    curl.write_text(
        f"#!{sys.executable}\n"
        """import os, pathlib, sys
args = sys.argv[1:]
url = next(arg for arg in args if arg.startswith('https://'))
if url.endswith('/repositories.json'):
    print('[{"name":"Pulse","archived":false,"fork":false}]')
elif url.endswith('/releases/latest'):
    pathlib.Path(args[args.index('-D') + 1]).write_text(
        'Location: https://github.com/divijg19/Pulse/releases/tag/v1\\n')
    print('404' if os.environ.get('BUILD_FIXTURE') else '302', end='')
elif '/releases/download/v1/pulse-v1-' in url:
    if '-sSIL' in args:
        print('200', end='')
    else:
        pathlib.Path(args[args.index('-o') + 1]).write_bytes(b'smoke test')
else:
    sys.exit('Unexpected URL: ' + url)
"""
    )
    picker = tools / "fzf"
    picker.write_text("#!/bin/sh\nexec cat\n")
    for tool in (curl, picker):
        tool.chmod(0o755)

    target = home / "install path"
    env = dict(env, PATH=f"{tools}{os.pathsep}{env['PATH']}")
    answers = f"{target}\n"
    payload = b"smoke test"
    if source_build:
        source = home / "source-fixture"
        subprocess.run(["git", "init", "-q", source], check=True, env=env)
        (source / "go.mod").touch()
        subprocess.run(["git", "-C", source, "add", "go.mod"], check=True, env=env)
        subprocess.run(["git", "-C", source, "-c", "user.name=Fixture",
                        "-c", "user.email=fixture@example.invalid", "-c", "commit.gpgsign=false",
                        "commit", "-qm", "Source fixture"], check=True, env=env)
        go = tools / "go"
        go.write_text('#!/bin/sh\ncase "$1" in\n'
                      'list) git rev-parse --is-shallow-repository | grep -qx true && echo main ;;\n'
                      'build) printf "source build" > "$3" ;;\nesac\n')
        go.chmod(0o755)
        env = dict(git_fixture(source, env), BUILD_FIXTURE="1",
                   GIT_CONFIG_VALUE_0="https://github.com/divijg19/Pulse.git")
        answers += "1\n\n\n"
        payload = b"source build"
    pid, fd = pty.fork()
    if pid == 0:
        os.execvpe("bash", ["bash", "-c", 'cat "$1" | bash', "bash", str(ROOT / "install.sh")], env)

    output = bytearray()
    try:
        os.write(fd, answers.encode())
        deadline = time.monotonic() + 25
        while True:
            remaining = deadline - time.monotonic()
            if remaining <= 0 or not select.select([fd], [], [], remaining)[0]:
                raise TimeoutError(output.decode(errors="replace"))
            try:
                chunk = os.read(fd, 4096)
            except OSError as error:
                if error.errno != errno.EIO:
                    raise
                break
            if not chunk:
                break
            output.extend(chunk)
    except BaseException:
        os.kill(pid, 9)
        raise
    finally:
        os.close(fd)
        _, status = os.waitpid(pid, 0)

    assert os.waitstatus_to_exitcode(status) == 0, output.decode(errors="replace")
    assert b"Installed: 1" in output, output.decode(errors="replace")
    assert (target / "pulse").read_bytes() == payload
    assert os.access(target / "pulse", os.X_OK)
    assert (target / "pulse").stat().st_mode & 0o777 == 0o755
    assert not list(target.glob(".dotfiles-install.*"))


with tempfile.TemporaryDirectory(prefix="dotfiles-check-") as directory:
    home = Path(directory)
    env = dict(os.environ, HOME=str(home), GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")
    if sys.platform == "linux":
        bootstrap(home, env)
        publisher(home, env)
    installer(home, env)
    installer(home, env, source_build=True)
    print("Bash smoke checks passed.")
