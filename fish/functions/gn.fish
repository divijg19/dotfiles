function gn --description 'Initialize a Git repository and enter it'
    if not command -q keen
        printf 'gn: keen is required.\n' >&2
        return 127
    end
    command keen gn $argv; or return
    if test (count $argv) -eq 1; and not contains -- $argv[1] -h --help
        cd -- $argv[1]
    end
end
