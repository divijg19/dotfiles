#!/bin/sh
# Exercises the gh resolver wrapper with fake gid and native gh binaries.
# No network, no real GitHub CLI, no real Git configuration.
set -u

here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
wrapper=$here/gh
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin" "$tmp/gh-config"
calls=$tmp/gh-calls
gid_calls=$tmp/gid-calls

cat >"$tmp/bin/gid" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$GID_CALLS"
if [ -n "${FAKE_CONFLICT:-}" ]; then
    printf 'gid account: conflicting GitHub profiles: a, b\n' >&2
    exit 3
fi
printf '%s\t%s\t%s\t%s\n' "work" "github-work" "$FAKE_GH_DIR" "test"
EOF
chmod +x "$tmp/bin/gid"

cat >"$tmp/bin/gh-native" <<'EOF'
#!/bin/sh
printf 'cfg=%s args=%s\n' "${GH_CONFIG_DIR:-}" "$*" >> "$CALLS"
EOF
chmod +x "$tmp/bin/gh-native"

failures=0
check() { # got want label
    if [ "$1" = "$2" ]; then
        printf 'ok   %s\n' "$3"
    else
        printf 'FAIL %s: got %s, want %s\n' "$3" "$1" "$2"
        failures=$((failures + 1))
    fi
}

run() {
    PATH=$tmp/bin:$PATH GID_GH_BIN=$tmp/bin/gh-native \
        FAKE_GH_DIR=${FAKE_GH_DIR:-$tmp/gh-config} FAKE_CONFLICT=${FAKE_CONFLICT:-} \
        CALLS=$calls GID_CALLS=$gid_calls "$wrapper" "$@"
}

# 1. The account applet selects the config directory.
: >"$calls"
run pr list >/dev/null 2>&1
check "$(cat "$calls")" "cfg=$tmp/gh-config args=pr list" "selects GH_CONFIG_DIR from gid account"

# 2. -R OWNER/REPO is passed to the account applet.
: >"$gid_calls"
run pr list -R work/repo >/dev/null 2>&1
check "$(cat "$gid_calls")" "account --porcelain --owner work" "-R owner hint reaches gid account"

# 3. An explicit GH_CONFIG_DIR wins without consulting gid.
: >"$calls"
GH_CONFIG_DIR=$tmp/explicit GID_GH_BIN=$tmp/bin/gh-native CALLS=$calls "$wrapper" auth status >/dev/null 2>&1
check "$(cat "$calls")" "cfg=$tmp/explicit args=auth status" "explicit GH_CONFIG_DIR passes through"

# 4. A caller GH_TOKEN wins without consulting gid.
: >"$calls"
GH_TOKEN=x GID_GH_BIN=$tmp/bin/gh-native CALLS=$calls "$wrapper" api user >/dev/null 2>&1
check "$(cat "$calls")" "cfg= args=api user" "GH_TOKEN passes through"

# 5. A profile conflict refuses and never calls gh.
: >"$calls"
FAKE_CONFLICT=1 run pr list >/dev/null 2>"$tmp/err"
check "$?" "1" "conflict exits 1"
check "$([ -s "$calls" ] && cat "$calls" || echo none)" "none" "no gh call on conflict"

# 6. A conflict during credential lookup tells Git to quit.
out=$(FAKE_CONFLICT=1 run auth git-credential get 2>/dev/null)
check "$?" "1" "credential conflict exits 1"
check "$out" "quit=true" "credential conflict returns quit=true"

# 7. Missing credential for a profile also tells Git to quit.
mkdir -p "$tmp/empty-config"
out=$(FAKE_GH_DIR=$tmp/empty-config run auth git-credential get 2>/dev/null)
check "$out" "quit=true" "missing credential returns quit=true"

if [ "$failures" -ne 0 ]; then
    printf '\n%d failure(s)\n' "$failures"
    exit 1
fi
printf '\nall wrapper tests passed\n'
