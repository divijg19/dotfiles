# shellcheck shell=sh
# gn: initialize a Git repository and enter it.
# Source from a POSIX shell profile; the binary cannot change the parent shell.
gn() {
    command keen gn "$@" || return
    if [ "$#" -eq 1 ]; then
        case $1 in
            -h|--help) ;;
            *) CDPATH='' cd -- "$1" || return ;;
        esac
    fi
}
