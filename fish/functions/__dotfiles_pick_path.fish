function __dotfiles_pick_path
    set -l caller $argv[1]
    set -e argv[1]

    set -l finder fd
    if not command -q fd
        set finder fdfind
    end
    if not command -q $finder
        printf '%s: fd or fdfind is required.\n' "$caller" >&2
        return 127
    end
    if not command -q fzf
        printf '%s: fzf is required.\n' "$caller" >&2
        return 127
    end

    command $finder $argv | command fzf --no-multi --query="$(string join ' ' -- $argv)"
    set -l picker_status $status
    switch $picker_status
        case 0 1 130
            return 0
        case '*'
            return $picker_status
    end
end
