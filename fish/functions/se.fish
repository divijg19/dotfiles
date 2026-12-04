function se
    for tool in rg fzf
        if not command -q $tool
            printf 'se: %s is required.\n' "$tool" >&2
            return 127
        end
    end

    set -l match (command rg --line-number --no-heading --color=never "" |
        command fzf --no-multi)
    set -l picker_status $status
    switch $picker_status
        case 1 130
            return 0
        case 0
        case '*'
            return $picker_status
    end

    if test -n "$match"
        set -l parts (string match -rg '^(.+?):([0-9]+):' -- "$match")
        if test (count $parts) -ne 2
            echo 'se: could not read the selected filename and line number.' >&2
            return 1
        end
        v "+$parts[2]" -- "$parts[1]"
    end
end
