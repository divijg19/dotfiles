function v --description 'Open the first available editor: nvim, vim, or vi'
    if set -l editor (__dotfiles_editor)
        command $editor $argv
        return $status
    end

    echo 'v: install nvim, vim, or vi to open files.' >&2
    return 127
end
