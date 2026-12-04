function v --description 'Open the first available editor: nvim, vim, or vi'
    for editor in nvim vim vi
        if command -q $editor
            command $editor $argv
            return $status
        end
    end

    echo 'v: install nvim, vim, or vi to open files.' >&2
    return 127
end
