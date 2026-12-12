"""Exercise Fish startup and pickers with a temporary home and stub tools."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
FISH = shutil.which("fish")


with tempfile.TemporaryDirectory(prefix="dotfiles-fish-check-") as directory:
    home = Path(directory)
    config = home / ".config"
    tools = home / ".local/bin"
    bun_tools = home / ".bun/bin"
    config.mkdir()
    tools.mkdir(parents=True)
    bun_tools.mkdir(parents=True)
    fish_config = config / "fish"
    fish_config.mkdir()
    (fish_config / "config.fish").symlink_to(ROOT / "fish/config.fish")
    for part in ("conf.d", "functions"):
        (fish_config / part).mkdir()
        for source in (ROOT / "fish" / part).glob("*.fish"):
            (fish_config / part / source.name).symlink_to(source)

    def stub(name, body, path=tools):
        program = path / name
        program.write_text("#!/bin/sh\n" + body + "\n")
        program.chmod(0o755)

    def run(code, *, status=0, interactive=False, **overrides):
        args = ["-i"] if interactive else []
        env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(config),
                   XDG_DATA_HOME=str(home / ".local/share"), PATH=str(home / "empty-path"), TERM="xterm")
        for key, value in overrides.items():
            if value is None:
                env.pop(key, None)
            else:
                env[key] = value
        result = subprocess.run([FISH, *args, "-c", code], cwd=home, env=env,
                                capture_output=True, text=True, timeout=10)
        assert result.returncode == status, (code, result.returncode, result.stdout, result.stderr)
        return result

    stub("eza", "exit 0")
    stub("dust", "exit 0", bun_tools)
    run('abbr --query ll; and abbr --query d1; and test "$BUN_INSTALL" = "$HOME/.bun";'
        ' and test (command -s eza) = "$HOME/.local/bin/eza";'
        ' and test (command -s dust) = "$HOME/.bun/bin/dust"')

    stub("fzf", '''if [ "$1" = --fish ]; then
    printf '%s\\n' 'set -g fixture_binding sourced'
    exit "${INTEGRATION_STATUS:-0}"
fi
if [ "${PICKER_STATUS:-0}" -ne 0 ]; then exit "$PICKER_STATUS"; fi
exec /bin/cat''')
    run('emit fish_prompt; test "$fixture_binding" = sourced', interactive=True)
    run('emit fish_prompt; not set -q fixture_binding', interactive=True, INTEGRATION_STATUS="2")

    stub("nvim", 'printf "%s\\n" "$@"')
    stub("vi", 'printf "Unexpected editor\\n"; exit 99')
    stub("fdfind", 'printf "%s\\n" "a file"; exit "${SEARCH_STATUS:-0}"')
    stub("rg", 'if [ "${SEARCH_STATUS:-0}" -ne 1 ]; then '
         'printf "%s\\00042:content\\n" "name:12:part with spaces"; fi; exit "${SEARCH_STATUS:-0}"')
    assert run("f").stdout == "--\na file\n"
    assert run("fe").stdout == "--\na file\n"
    assert run("se").stdout == "+42\n--\nname:12:part with spaces\n"
    for picker in ("f", "fe", "se"):
        result = run(picker, PICKER_STATUS="130")
        assert not result.stdout and not result.stderr
        result = run(picker, status=2, SEARCH_STATUS="2")
        assert not result.stdout and "failed (exit 2)" in result.stderr
    result = run("se", SEARCH_STATUS="1", PICKER_STATUS="1")
    assert not result.stdout and not result.stderr

    run('test "$EDITOR" = nvim; and test "$VISUAL" = nvim', EDITOR=None, VISUAL=None)
    run('test "$EDITOR" = custom; and not set -q VISUAL', EDITOR="custom", VISUAL=None)

    stub("nvim", 'printf "nvim:%s\\n" "$@"; exit 11')
    stub("vim", 'printf "vim:%s\\n" "$@"; exit 12')
    stub("vi", 'printf "vi:%s\\n" "$@"')
    for editor, status in (("nvim", 11), ("vim", 12), ("vi", 0)):
        assert run('v -- "a file"', status=status).stdout == (
            f"{editor}:--\n{editor}:a file\n")
        (tools / editor).unlink()
    run("not abbr --query v")
    assert "install nvim, vim, or vi" in run("v", status=127).stderr

    # mkcd takes exactly one directory.
    stub("mkdir", 'command -p mkdir "$@"')
    run("mkcd made")
    assert (home / "made").is_dir()
    result = run("mkcd one two", status=2)
    assert "usage: mkcd" in result.stderr
    assert not (home / "one").exists()

    # zd falls back to a guarded directory when z is unavailable.
    result = run("zd", status=1)
    assert "is not a directory" in result.stderr

print("Fish startup and picker checks passed.")
