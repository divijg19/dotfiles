# shellcheck shell=sh
# gn: initialize a Git repository and enter it.
# Source from a POSIX shell profile; the binary cannot change the parent shell.
gn() {
    gn_target=$(command keen gn --print-path "$@") || return
    if [ -n "$gn_target" ] && [ -d "$gn_target" ]; then
        CDPATH='' cd -- "$gn_target" || return
    fi
    unset gn_target
}
