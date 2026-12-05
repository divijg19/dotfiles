function se
    for tool in rg fzf
        if not command -q $tool
            printf 'se: %s is required.\n' "$tool" >&2
            return 127
        end
    end

    # rg terminates each filename with NUL. Escape it before placing it in a
    # tab-separated picker row so punctuation in paths cannot shift the fields.
    set -l match (
        command rg --null --with-filename --line-number --no-heading --color=never "" . |
            while read -lz file; and read -l row
                set -l fields (string split -m 1 : -- "$row")
                printf '%s\t%s\t%s\n' "$fields[1]" (string escape -- "$file") "$fields[2]"
            end | command fzf --no-multi
        set -l codes $pipestatus
        # No matches is a successful search for this purpose.
        if test $codes[1] -eq 1
            set codes[1] 0
        end
        __dotfiles_picker_status se $codes[3] rg $codes[1]
    )
    or return $status

    if test -n "$match"
        set -l parts (string split -m 2 \t -- "$match")
        if test (count $parts) -ne 3; or not string match -qr '^[0-9]+$' -- "$parts[1]"
            echo 'se: could not read the selected filename and line number.' >&2
            return 1
        end
        set -l file "$(string unescape -- "$parts[2]")"
        or return 1
        v "+$parts[1]" -- "$file"
    end
end
