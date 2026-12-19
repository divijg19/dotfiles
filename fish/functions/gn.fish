function gn --description 'Initialize a Git repository and enter it'
    if not command -q keen
        printf 'gn: keen is required.\n' >&2
        return 127
    end
    set -l target (command keen gn --print-path $argv)
    or return
    if test (count $target) -eq 1; and test -d $target
        cd -- $target
    end
end
