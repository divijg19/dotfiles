function zd
    if type -q z; and z divijg19
        return 0
    end
    set -l target ~/Desktop/divijg19
    if not test -d $target
        printf 'zd: %s is not a directory.\n' $target >&2
        return 1
    end
    cd -- $target
end
