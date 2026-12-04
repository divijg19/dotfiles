function cat
    if isatty stdout; and command -sq bat
        bat -P $argv
    else
        command cat $argv
    end
end
