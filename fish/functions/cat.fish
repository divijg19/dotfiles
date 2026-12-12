function cat
    if isatty stdout; and command -sq bat; and not string match -qr '^-' -- $argv
        bat -P $argv
    else
        command cat $argv
    end
end
